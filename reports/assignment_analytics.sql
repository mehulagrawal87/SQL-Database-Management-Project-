-- ============================================================================
-- File:        reports/assignment_analytics.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Assignment-level operational and academic reports:
--                1. Assignment Completion Percentage & Timeliness Report
--                2. Performance Breakdown by Assignment Type (Difficulty/Spread)
--                3. Instructor Ungraded Submission Backlog Queue
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- REPORT 1: Assignment Completion Percentage & Submission Timeliness
-- ----------------------------------------------------------------------------
WITH eligible_enrollments AS (
    SELECT
        course_id,
        COUNT(*) AS eligible_students
    FROM enrollments
    WHERE enrollment_status IN ('Enrolled', 'Completed')
    GROUP BY course_id
)
SELECT
    c.course_code,
    a.assignment_id,
    a.title                                                             AS assignment_title,
    a.assignment_type,
    a.due_date,
    COALESCE(ee.eligible_students, 0)                                   AS eligible_students,
    COUNT(sub.submission_id)                                            AS submitted_count,
    COALESCE(ee.eligible_students, 0) - COUNT(sub.submission_id)        AS not_submitted_count,
    ROUND(
        (COUNT(sub.submission_id) / NULLIF(ee.eligible_students, 0)) * 100,
        1
    )                                                                   AS completion_pct,
    SUM(CASE WHEN sub.submitted_at <= a.due_date THEN 1 ELSE 0 END)     AS on_time_count,
    SUM(CASE WHEN sub.submitted_at >  a.due_date THEN 1 ELSE 0 END)     AS late_count,
    COUNT(g.grade_id)                                                   AS graded_count,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2)               AS avg_score_pct
FROM assignments AS a
INNER JOIN courses AS c              ON a.course_id = c.course_id
LEFT JOIN eligible_enrollments AS ee ON c.course_id = ee.course_id
LEFT JOIN submissions AS sub         ON a.assignment_id = sub.assignment_id
LEFT JOIN grades AS g                ON sub.submission_id = g.submission_id
GROUP BY
    c.course_code,
    a.assignment_id,
    a.title,
    a.assignment_type,
    a.due_date,
    ee.eligible_students
ORDER BY completion_pct DESC, c.course_code ASC, a.assignment_id ASC;

-- ----------------------------------------------------------------------------
-- REPORT 2: Assessment Type Difficulty & Score Spread Analysis
-- ----------------------------------------------------------------------------
SELECT
    a.assignment_type,
    COUNT(DISTINCT a.assignment_id)                               AS total_assignments,
    COUNT(g.grade_id)                                             AS graded_submissions,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2)         AS avg_percentage,
    ROUND(STDDEV_POP((g.marks_obtained / a.max_marks) * 100), 2)  AS stddev_percentage,
    ROUND(MIN((g.marks_obtained / a.max_marks) * 100), 2)         AS min_percentage,
    ROUND(MAX((g.marks_obtained / a.max_marks) * 100), 2)         AS max_percentage
FROM assignments AS a
LEFT JOIN submissions AS sub ON a.assignment_id = sub.assignment_id
LEFT JOIN grades AS g        ON sub.submission_id = g.submission_id
GROUP BY a.assignment_type
ORDER BY avg_percentage DESC;

-- ----------------------------------------------------------------------------
-- REPORT 3: Ungraded Submission Backlog Queue (Prioritized Oldest First)
-- ----------------------------------------------------------------------------
SELECT
    sub.submission_id,
    c.course_code,
    CONCAT(i.first_name, ' ', i.last_name) AS responsible_instructor,
    a.title                                AS assignment_title,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    sub.submitted_at,
    sub.submission_status,
    DATEDIFF('2026-12-09', DATE(sub.submitted_at)) AS days_waiting_review
FROM submissions AS sub
INNER JOIN assignments AS a  ON sub.assignment_id = a.assignment_id
INNER JOIN courses AS c      ON a.course_id = c.course_id
INNER JOIN instructors AS i  ON c.instructor_id = i.instructor_id
INNER JOIN students AS s     ON sub.student_id = s.student_id
LEFT JOIN grades AS g        ON sub.submission_id = g.submission_id
WHERE g.grade_id IS NULL
ORDER BY days_waiting_review DESC, sub.submitted_at ASC;
