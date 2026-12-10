-- ============================================================================
-- File:        reports/student_performance.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Executive & advising reports for student academic performance:
--                1. Comprehensive Student Performance Report
--                2. Top 10 Performing Students Leaderboard
--                3. Students with Pending Assignments (Unsubmitted or Ungraded)
--                4. Students Who Have Not Submitted Assignments (Gap Audit)
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- REPORT 1: Comprehensive Student Performance Report
-- ----------------------------------------------------------------------------
WITH student_expected AS (
    SELECT
        e.student_id,
        COUNT(DISTINCT e.course_id)     AS enrolled_courses,
        COUNT(DISTINCT a.assignment_id) AS expected_assignments
    FROM enrollments AS e
    INNER JOIN assignments AS a ON e.course_id = a.course_id
    WHERE e.enrollment_status IN ('Enrolled', 'Completed')
    GROUP BY e.student_id
),
student_grades AS (
    SELECT
        sub.student_id,
        COUNT(DISTINCT sub.submission_id)                     AS submitted_count,
        COUNT(DISTINCT g.grade_id)                            AS graded_count,
        ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS avg_percentage,
        ROUND(
            SUM((g.marks_obtained / a.max_marks) * a.weight_percentage)
            / NULLIF(SUM(CASE WHEN g.grade_id IS NOT NULL THEN a.weight_percentage ELSE 0 END), 0),
            2
        )                                                     AS weighted_avg_pct,
        SUM(CASE WHEN sub.submitted_at > a.due_date THEN 1 ELSE 0 END) AS late_count
    FROM submissions AS sub
    INNER JOIN assignments AS a ON sub.assignment_id = a.assignment_id
    LEFT JOIN grades AS g       ON sub.submission_id = g.submission_id
    GROUP BY sub.student_id
)
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name)                   AS student_name,
    d.department_code,
    s.academic_status,
    COALESCE(se.enrolled_courses, 0)                         AS enrolled_courses,
    COALESCE(se.expected_assignments, 0)                     AS expected_assignments,
    COALESCE(sg.submitted_count, 0)                          AS submitted_count,
    COALESCE(sg.graded_count, 0)                             AS graded_count,
    COALESCE(sg.late_count, 0)                               AS late_submissions,
    COALESCE(sg.avg_percentage, 0.00)                        AS avg_percentage,
    COALESCE(sg.weighted_avg_pct, 0.00)                      AS weighted_avg_pct,
    CASE
        WHEN sg.graded_count IS NULL OR sg.graded_count = 0 THEN 'No Grades Yet'
        WHEN sg.weighted_avg_pct >= 90.00                   THEN 'Distinction'
        WHEN sg.weighted_avg_pct >= 80.00                   THEN 'Merit'
        WHEN sg.weighted_avg_pct >= 70.00                   THEN 'Good Standing'
        WHEN sg.weighted_avg_pct >= 60.00                   THEN 'Pass'
        ELSE 'At Risk'
    END AS performance_tier
FROM students AS s
INNER JOIN departments AS d      ON s.department_id = d.department_id
LEFT JOIN student_expected AS se ON s.student_id = se.student_id
LEFT JOIN student_grades AS sg   ON s.student_id = sg.student_id
ORDER BY weighted_avg_pct DESC, s.student_number ASC;

-- ----------------------------------------------------------------------------
-- REPORT 2: Top 10 Performing Students (Minimum 2 Graded Submissions)
-- ----------------------------------------------------------------------------
WITH ranked_students AS (
    SELECT
        s.student_number,
        CONCAT(s.first_name, ' ', s.last_name)                AS student_name,
        d.department_name,
        COUNT(g.grade_id)                                     AS graded_assignments,
        ROUND(SUM(g.marks_obtained), 2)                       AS total_marks_earned,
        ROUND(SUM(a.max_marks), 2)                            AS total_possible_marks,
        ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS avg_percentage,
        DENSE_RANK() OVER (
            ORDER BY AVG((g.marks_obtained / a.max_marks) * 100) DESC
        ) AS merit_rank,
        ROW_NUMBER() OVER (
            ORDER BY AVG((g.marks_obtained / a.max_marks) * 100) DESC, COUNT(g.grade_id) DESC
        ) AS position_num
    FROM students AS s
    INNER JOIN departments AS d   ON s.department_id = d.department_id
    INNER JOIN submissions AS sub ON s.student_id = sub.student_id
    INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
    INNER JOIN grades AS g        ON sub.submission_id = g.submission_id
    GROUP BY s.student_id, s.student_number, s.first_name, s.last_name, d.department_name
    HAVING COUNT(g.grade_id) >= 2
)
SELECT
    position_num,
    merit_rank,
    student_number,
    student_name,
    department_name,
    graded_assignments,
    total_marks_earned,
    total_possible_marks,
    avg_percentage
FROM ranked_students
WHERE position_num <= 10
ORDER BY position_num ASC;

-- ----------------------------------------------------------------------------
-- REPORT 3: Students With Pending Assignments
-- (Includes both unsubmitted assignments and submitted work awaiting grading)
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    c.course_code,
    a.title                                AS assignment_title,
    a.assignment_type,
    a.due_date,
    CASE
        WHEN sub.submission_id IS NULL AND a.due_date < '2026-12-09 23:59:59'
            THEN 'Unsubmitted - Overdue'
        WHEN sub.submission_id IS NULL
            THEN 'Unsubmitted - Upcoming Deadline'
        ELSE CONCAT('Awaiting Grade (', sub.submission_status, ')')
    END AS pending_status
FROM enrollments AS e
INNER JOIN students AS s      ON e.student_id = s.student_id
INNER JOIN courses AS c       ON e.course_id = c.course_id
INNER JOIN assignments AS a   ON c.course_id = a.course_id
LEFT JOIN submissions AS sub  ON a.assignment_id = sub.assignment_id
                             AND s.student_id = sub.student_id
LEFT JOIN grades AS g         ON sub.submission_id = g.submission_id
WHERE e.enrollment_status = 'Enrolled'
  AND (sub.submission_id IS NULL OR g.grade_id IS NULL)
ORDER BY a.due_date ASC, c.course_code ASC, s.student_number ASC;

-- ----------------------------------------------------------------------------
-- REPORT 4: Students Who Have Not Submitted Assignments (Strict Non-Submission)
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    s.email,
    d.department_code,
    c.course_code,
    a.assignment_id,
    a.title                                AS missing_assignment,
    a.due_date,
    CASE
        WHEN a.due_date < '2026-12-09 23:59:59' THEN 'Overdue'
        ELSE 'Open / Upcoming'
    END AS deadline_window,
    a.allow_late_submission
FROM enrollments AS e
INNER JOIN students AS s      ON e.student_id = s.student_id
INNER JOIN departments AS d   ON s.department_id = d.department_id
INNER JOIN courses AS c       ON e.course_id = c.course_id
INNER JOIN assignments AS a   ON c.course_id = a.course_id
WHERE e.enrollment_status = 'Enrolled'
  AND NOT EXISTS (
      SELECT 1
      FROM submissions AS sub
      WHERE sub.assignment_id = a.assignment_id
        AND sub.student_id    = s.student_id
  )
ORDER BY deadline_window ASC, a.due_date ASC, s.student_number ASC;
