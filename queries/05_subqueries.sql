-- ============================================================================
-- File:        queries/05_subqueries.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Demonstrates scalar subqueries, multi-row subqueries (IN/ANY/ALL),
--              derived tables, correlated subqueries, EXISTS / NOT EXISTS,
--              CASE expressions, and UNION / UNION ALL set operations.
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- 1. SCALAR SUBQUERY (in WHERE): Submissions Scoring Above the Global Average
-- Practical Purpose: Benchmark individual student performance against the
-- entire institution's mean percentage in a single query.
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name)                AS student_name,
    c.course_code,
    a.title                                               AS assignment_title,
    ROUND((g.marks_obtained / a.max_marks) * 100, 2)      AS score_pct,
    ROUND((
        SELECT AVG((g2.marks_obtained / a2.max_marks) * 100)
        FROM grades AS g2
        INNER JOIN submissions AS sub2 ON g2.submission_id = sub2.submission_id
        INNER JOIN assignments AS a2   ON sub2.assignment_id = a2.assignment_id
    ), 2)                                                 AS global_avg_pct
FROM grades AS g
INNER JOIN submissions AS sub ON g.submission_id = sub.submission_id
INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
INNER JOIN courses AS c       ON a.course_id = c.course_id
INNER JOIN students AS s      ON sub.student_id = s.student_id
WHERE (g.marks_obtained / a.max_marks) * 100 > (
    SELECT AVG((g3.marks_obtained / a3.max_marks) * 100)
    FROM grades AS g3
    INNER JOIN submissions AS sub3 ON g3.submission_id = sub3.submission_id
    INNER JOIN assignments AS a3   ON sub3.assignment_id = a3.assignment_id
)
ORDER BY score_pct DESC;

-- ----------------------------------------------------------------------------
-- 2. MULTI-ROW SUBQUERY (IN & ALL): Students Enrolled in CS301 Who Scored
--    Higher Than Every Student in BUS205 Assignment 19
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    c.course_code,
    ROUND((g.marks_obtained / a.max_marks) * 100, 2) AS score_pct
FROM students AS s
INNER JOIN submissions AS sub ON s.student_id = sub.student_id
INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
INNER JOIN courses AS c       ON a.course_id = c.course_id
INNER JOIN grades AS g        ON sub.submission_id = g.submission_id
WHERE c.course_code IN ('CS301', 'DS301')
  AND (g.marks_obtained / a.max_marks) * 100 > ALL (
      SELECT (g2.marks_obtained / a2.max_marks) * 100
      FROM grades AS g2
      INNER JOIN submissions AS sub2 ON g2.submission_id = sub2.submission_id
      INNER JOIN assignments AS a2   ON sub2.assignment_id = a2.assignment_id
      WHERE a2.assignment_id = 19
  );

-- ----------------------------------------------------------------------------
-- 3. CORRELATED SUBQUERY: Students Scoring Above Their Own Course's Average
-- Practical Purpose: Because the inner query references `c.course_id` from the
-- outer row, it computes a dynamic per-course baseline rather than one static mean.
-- ----------------------------------------------------------------------------
SELECT
    c.course_code,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name)           AS student_name,
    a.title                                          AS assignment_title,
    ROUND((g.marks_obtained / a.max_marks) * 100, 2) AS student_pct
FROM grades AS g
INNER JOIN submissions AS sub ON g.submission_id = sub.submission_id
INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
INNER JOIN courses AS c       ON a.course_id = c.course_id
INNER JOIN students AS s      ON sub.student_id = s.student_id
WHERE (g.marks_obtained / a.max_marks) * 100 > (
    SELECT AVG((g_inner.marks_obtained / a_inner.max_marks) * 100)
    FROM grades AS g_inner
    INNER JOIN submissions AS sub_inner ON g_inner.submission_id = sub_inner.submission_id
    INNER JOIN assignments AS a_inner   ON sub_inner.assignment_id = a_inner.assignment_id
    WHERE a_inner.course_id = c.course_id
)
ORDER BY c.course_code ASC, student_pct DESC;

-- ----------------------------------------------------------------------------
-- 4. CORRELATED SUBQUERY (Latest Event Pattern): Most Recent Submission per Student
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    a.title                                AS latest_assignment,
    sub.submitted_at,
    sub.submission_status
FROM submissions AS sub
INNER JOIN students AS s    ON sub.student_id = s.student_id
INNER JOIN assignments AS a ON sub.assignment_id = a.assignment_id
WHERE sub.submitted_at = (
    SELECT MAX(sub2.submitted_at)
    FROM submissions AS sub2
    WHERE sub2.student_id = sub.student_id
)
ORDER BY sub.submitted_at DESC;

-- ----------------------------------------------------------------------------
-- 5. EXISTS: Students Who Have Submitted at Least One Graded Assignment
-- Practical Purpose: Semi-join pattern that short-circuits on the first match,
-- avoiding duplicate rows from a 1:N join.
-- ----------------------------------------------------------------------------
SELECT
    s.student_id,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    d.department_code
FROM students AS s
INNER JOIN departments AS d ON s.department_id = d.department_id
WHERE EXISTS (
    SELECT 1
    FROM submissions AS sub
    INNER JOIN grades AS g ON sub.submission_id = g.submission_id
    WHERE sub.student_id = s.student_id
)
ORDER BY s.student_number ASC;

-- ----------------------------------------------------------------------------
-- 6. NOT EXISTS: Active Students Missing Past-Due Coursework Submissions
-- Practical Purpose: Safely handles anti-joins even when columns are nullable
-- (unlike NOT IN, which fails unexpectedly if a subquery returns NULL).
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    c.course_code,
    a.assignment_id,
    a.title                                AS missing_assignment,
    a.due_date
FROM enrollments AS e
INNER JOIN students AS s    ON e.student_id = s.student_id
INNER JOIN courses AS c     ON e.course_id = c.course_id
INNER JOIN assignments AS a ON c.course_id = a.course_id
WHERE e.enrollment_status = 'Enrolled'
  AND a.due_date < '2026-12-09 23:59:59'
  AND NOT EXISTS (
      SELECT 1
      FROM submissions AS sub
      WHERE sub.assignment_id = a.assignment_id
        AND sub.student_id    = s.student_id
  )
ORDER BY a.due_date ASC, c.course_code ASC, s.student_number ASC;

-- ----------------------------------------------------------------------------
-- 7. CASE STATEMENT + DERIVED TABLE: Classify Student Performance Tiers
-- Practical Purpose: Translate numeric averages into actionable academic bands.
-- ----------------------------------------------------------------------------
SELECT
    perf.student_number,
    perf.student_name,
    perf.department_code,
    perf.graded_items,
    perf.avg_percentage,
    CASE
        WHEN perf.avg_percentage >= 90.00 THEN 'Distinction (Dean''s List)'
        WHEN perf.avg_percentage >= 80.00 THEN 'Merit (High Standing)'
        WHEN perf.avg_percentage >= 70.00 THEN 'Satisfactory (Good Standing)'
        WHEN perf.avg_percentage >= 60.00 THEN 'Pass (Monitor Progress)'
        ELSE 'At Risk (Academic Advising Required)'
    END AS academic_standing
FROM (
    SELECT
        s.student_id,
        s.student_number,
        CONCAT(s.first_name, ' ', s.last_name)                AS student_name,
        d.department_code,
        COUNT(g.grade_id)                                     AS graded_items,
        ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS avg_percentage
    FROM students AS s
    INNER JOIN departments AS d   ON s.department_id = d.department_id
    INNER JOIN submissions AS sub ON s.student_id = sub.student_id
    INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
    INNER JOIN grades AS g        ON sub.submission_id = g.submission_id
    GROUP BY s.student_id, s.student_number, s.first_name, s.last_name, d.department_code
) AS perf
ORDER BY perf.avg_percentage DESC;

-- ----------------------------------------------------------------------------
-- 8. UNION ALL: Unified University Academic Directory (Students + Instructors)
-- Practical Purpose: Combine two distinct entity tables with a matching column
-- structure. UNION ALL preserves all rows without an expensive sort/dedupe pass.
-- ----------------------------------------------------------------------------
SELECT
    'Student'                              AS directory_role,
    s.student_number                       AS university_id,
    CONCAT(s.first_name, ' ', s.last_name) AS full_name,
    s.email,
    d.department_code,
    s.academic_status                      AS status_or_title
FROM students AS s
INNER JOIN departments AS d ON s.department_id = d.department_id

UNION ALL

SELECT
    'Instructor'                           AS directory_role,
    i.employee_code                        AS university_id,
    CONCAT(i.first_name, ' ', i.last_name) AS full_name,
    i.email,
    d.department_code,
    i.title                                AS status_or_title
FROM instructors AS i
INNER JOIN departments AS d ON i.department_id = d.department_id
ORDER BY directory_role ASC, department_code ASC, full_name ASC;

-- ----------------------------------------------------------------------------
-- 9. UNION (Deduplicated): Students Requiring Follow-Up
-- Practical Purpose: Combine students with low scores (<65%) OR late submissions,
-- automatically deduplicating students who appear in both risk categories.
-- ----------------------------------------------------------------------------
SELECT
    s.student_id,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    'Academic Alert (Score < 65% or Late Submission)' AS alert_category
FROM students AS s
INNER JOIN submissions AS sub ON s.student_id = sub.student_id
INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
INNER JOIN grades AS g        ON sub.submission_id = g.submission_id
WHERE (g.marks_obtained / a.max_marks) * 100 < 65.00

UNION

SELECT
    s.student_id,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    'Academic Alert (Score < 65% or Late Submission)' AS alert_category
FROM students AS s
INNER JOIN submissions AS sub ON s.student_id = sub.student_id
INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
WHERE sub.submitted_at > a.due_date
ORDER BY student_number ASC;
