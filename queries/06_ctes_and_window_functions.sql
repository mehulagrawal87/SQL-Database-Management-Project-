-- ============================================================================
-- File:        queries/06_ctes_and_window_functions.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Demonstrates non-recursive CTEs, recursive CTEs (prerequisite
--              and mentorship hierarchies), CASE logic, and window functions
--              (ROW_NUMBER, RANK, DENSE_RANK, AVG OVER, SUM OVER, LAG).
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- 1. CHAINED CTEs + WINDOW RANKING: Compare ROW_NUMBER, RANK, and DENSE_RANK
-- Practical Purpose:
--   - ROW_NUMBER(): Strictly unique sequential ID (1, 2, 3, 4...)
--   - RANK():       Ties share the same rank, leaving gaps (1, 2, 2, 4...)
--   - DENSE_RANK(): Ties share the same rank, with no gaps (1, 2, 2, 3...)
-- ----------------------------------------------------------------------------
WITH student_metrics AS (
    SELECT
        s.student_id,
        s.student_number,
        CONCAT(s.first_name, ' ', s.last_name)                AS student_name,
        d.department_code,
        COUNT(g.grade_id)                                     AS graded_assignments,
        ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS avg_percentage
    FROM students AS s
    INNER JOIN departments AS d   ON s.department_id = d.department_id
    INNER JOIN submissions AS sub ON s.student_id = sub.student_id
    INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
    INNER JOIN grades AS g        ON sub.submission_id = g.submission_id
    GROUP BY s.student_id, s.student_number, s.first_name, s.last_name, d.department_code
)
SELECT
    student_number,
    student_name,
    department_code,
    graded_assignments,
    avg_percentage,
    ROW_NUMBER() OVER (ORDER BY avg_percentage DESC, graded_assignments DESC) AS row_num,
    RANK()       OVER (ORDER BY avg_percentage DESC)                          AS competition_rank,
    DENSE_RANK() OVER (ORDER BY avg_percentage DESC)                          AS dense_rank_pos,
    CASE
        WHEN DENSE_RANK() OVER (ORDER BY avg_percentage DESC) <= 3 THEN 'Top 3 Medalists'
        WHEN DENSE_RANK() OVER (ORDER BY avg_percentage DESC) <= 10 THEN 'Top 10 Honors'
        ELSE 'Standard Cohort'
    END AS recognition_tier
FROM student_metrics
ORDER BY avg_percentage DESC, student_number ASC;

-- ----------------------------------------------------------------------------
-- 2. PARTITIONED WINDOW FUNCTION (Top-N per Group): Top 2 Students per Course
-- Practical Purpose: Avoids complex correlated subqueries by partitioning
-- rankings within each course.
-- ----------------------------------------------------------------------------
WITH course_student_scores AS (
    SELECT
        c.course_id,
        c.course_code,
        c.course_title,
        s.student_number,
        CONCAT(s.first_name, ' ', s.last_name)                AS student_name,
        ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS course_avg_pct
    FROM courses AS c
    INNER JOIN assignments AS a   ON c.course_id = a.course_id
    INNER JOIN submissions AS sub ON a.assignment_id = sub.assignment_id
    INNER JOIN grades AS g        ON sub.submission_id = g.submission_id
    INNER JOIN students AS s      ON sub.student_id = s.student_id
    GROUP BY c.course_id, c.course_code, c.course_title, s.student_id, s.student_number, s.first_name, s.last_name
),
ranked_per_course AS (
    SELECT
        course_code,
        course_title,
        student_number,
        student_name,
        course_avg_pct,
        DENSE_RANK() OVER (
            PARTITION BY course_id
            ORDER BY course_avg_pct DESC
        ) AS course_rank,
        ROUND(
            AVG(course_avg_pct) OVER (PARTITION BY course_id),
            2
        ) AS course_mean_pct
    FROM course_student_scores
)
SELECT
    course_code,
    course_title,
    course_rank,
    student_number,
    student_name,
    course_avg_pct,
    course_mean_pct,
    ROUND(course_avg_pct - course_mean_pct, 2) AS variance_from_course_mean
FROM ranked_per_course
WHERE course_rank <= 2
ORDER BY course_code ASC, course_rank ASC;

-- ----------------------------------------------------------------------------
-- 3. WINDOW VALUE FUNCTIONS (LAG) & RUNNING TOTALS: Student Score Progression
-- Practical Purpose: Track whether a student's performance is improving or
-- declining across chronological graded assignments.
-- ----------------------------------------------------------------------------
WITH chronological_scores AS (
    SELECT
        s.student_id,
        s.student_number,
        CONCAT(s.first_name, ' ', s.last_name)                AS student_name,
        c.course_code,
        a.title                                               AS assignment_title,
        g.graded_at,
        ROUND((g.marks_obtained / a.max_marks) * 100, 2)      AS score_pct,
        g.marks_obtained
    FROM grades AS g
    INNER JOIN submissions AS sub ON g.submission_id = sub.submission_id
    INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
    INNER JOIN courses AS c       ON a.course_id = c.course_id
    INNER JOIN students AS s      ON sub.student_id = s.student_id
)
SELECT
    student_number,
    student_name,
    course_code,
    assignment_title,
    graded_at,
    score_pct,
    LAG(score_pct) OVER (
        PARTITION BY student_id
        ORDER BY graded_at ASC
    ) AS previous_score_pct,
    ROUND(
        score_pct - LAG(score_pct) OVER (
            PARTITION BY student_id
            ORDER BY graded_at ASC
        ),
        2
    ) AS score_delta_pct,
    SUM(marks_obtained) OVER (
        PARTITION BY student_id
        ORDER BY graded_at ASC
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_marks_earned
FROM chronological_scores
WHERE student_number IN ('STU-2024-001', 'STU-2024-002', 'STU-2024-008', 'STU-2024-012')
ORDER BY student_number ASC, graded_at ASC;

-- ----------------------------------------------------------------------------
-- 4. RECURSIVE CTE (Curriculum Prerequisite Tree): Multi-Level Course Paths
-- Practical Purpose: Traverse self-referencing `courses.prerequisite_course_id`
-- of arbitrary depth (e.g., CS101 -> CS201 -> CS301 -> CS401).
-- ----------------------------------------------------------------------------
WITH RECURSIVE prerequisite_chain AS (
    -- Anchor member: foundational courses with no prerequisites
    SELECT
        c.course_id,
        c.course_code,
        c.course_title,
        c.prerequisite_course_id,
        1 AS curriculum_level,
        CAST(c.course_code AS CHAR(255)) AS learning_path
    FROM courses AS c
    WHERE c.prerequisite_course_id IS NULL

    UNION ALL

    -- Recursive member: courses unlocked by completing the previous level
    SELECT
        child.course_id,
        child.course_code,
        child.course_title,
        child.prerequisite_course_id,
        parent.curriculum_level + 1 AS curriculum_level,
        CAST(CONCAT(parent.learning_path, ' -> ', child.course_code) AS CHAR(255)) AS learning_path
    FROM courses AS child
    INNER JOIN prerequisite_chain AS parent
        ON child.prerequisite_course_id = parent.course_id
)
SELECT
    curriculum_level,
    course_code,
    course_title,
    learning_path
FROM prerequisite_chain
ORDER BY learning_path ASC;

-- ----------------------------------------------------------------------------
-- 5. RECURSIVE CTE (Faculty Mentorship Hierarchy): Reporting Tree
-- Practical Purpose: Traverse self-referencing `instructors.mentor_id`.
-- ----------------------------------------------------------------------------
WITH RECURSIVE mentorship_tree AS (
    SELECT
        instructor_id,
        employee_code,
        CONCAT(first_name, ' ', last_name) AS instructor_name,
        title,
        mentor_id,
        0 AS hierarchy_depth,
        CAST(CONCAT(first_name, ' ', last_name) AS CHAR(255)) AS mentorship_chain
    FROM instructors
    WHERE mentor_id IS NULL

    UNION ALL

    SELECT
        i.instructor_id,
        i.employee_code,
        CONCAT(i.first_name, ' ', i.last_name),
        i.title,
        i.mentor_id,
        mt.hierarchy_depth + 1,
        CAST(CONCAT(mt.mentorship_chain, ' -> ', i.first_name, ' ', i.last_name) AS CHAR(255))
    FROM instructors AS i
    INNER JOIN mentorship_tree AS mt
        ON i.mentor_id = mt.instructor_id
)
SELECT
    hierarchy_depth,
    employee_code,
    instructor_name,
    title,
    mentorship_chain
FROM mentorship_tree
ORDER BY mentorship_chain ASC;
