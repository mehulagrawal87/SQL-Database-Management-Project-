-- ============================================================================
-- File:        reports/instructor_analytics.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Faculty workload, grading throughput, and teaching outcomes:
--                1. Instructor Performance & Grading Summary
--                2. Faculty Mentorship & Department Coverage Summary
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- REPORT 1: Instructor Performance & Grading Summary
-- ----------------------------------------------------------------------------
SELECT
    i.employee_code,
    CONCAT(i.first_name, ' ', i.last_name)                     AS instructor_name,
    i.title                                                    AS academic_rank,
    d.department_code,
    COUNT(DISTINCT c.course_id)                                AS courses_taught,
    COUNT(DISTINCT e.enrollment_id)                            AS active_student_seats,
    COUNT(DISTINCT a.assignment_id)                            AS assignments_created,
    COUNT(DISTINCT sub.submission_id)                          AS submissions_received,
    COUNT(DISTINCT g.grade_id)                                 AS submissions_graded,
    COUNT(DISTINCT sub.submission_id) - COUNT(DISTINCT g.grade_id)
                                                               AS ungraded_queue,
    ROUND(
        (COUNT(DISTINCT g.grade_id) / NULLIF(COUNT(DISTINCT sub.submission_id), 0)) * 100,
        1
    )                                                          AS grading_completion_pct,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2)      AS avg_student_score_pct,
    ROUND(
        (SUM(CASE WHEN g.grade_id IS NOT NULL AND g.letter_grade <> 'F' THEN 1 ELSE 0 END)
         / NULLIF(COUNT(g.grade_id), 0)) * 100,
        1
    )                                                          AS student_pass_rate_pct
FROM instructors AS i
INNER JOIN departments AS d   ON i.department_id = d.department_id
LEFT JOIN courses AS c        ON i.instructor_id = c.instructor_id
LEFT JOIN enrollments AS e    ON c.course_id = e.course_id
                             AND e.enrollment_status IN ('Enrolled', 'Completed')
LEFT JOIN assignments AS a    ON c.course_id = a.course_id
LEFT JOIN submissions AS sub  ON a.assignment_id = sub.assignment_id
LEFT JOIN grades AS g         ON sub.submission_id = g.submission_id
GROUP BY
    i.instructor_id,
    i.employee_code,
    i.first_name,
    i.last_name,
    i.title,
    d.department_code
ORDER BY courses_taught DESC, submissions_graded DESC, i.employee_code ASC;

-- ----------------------------------------------------------------------------
-- REPORT 2: Mentorship Coverage & Average Grading Turnaround (Days)
-- ----------------------------------------------------------------------------
SELECT
    i.employee_code,
    CONCAT(i.first_name, ' ', i.last_name)         AS instructor_name,
    COALESCE(CONCAT(m.first_name, ' ', m.last_name), 'Senior / Independent') AS faculty_mentor,
    COUNT(DISTINCT mentee.instructor_id)           AS mentees_supervised,
    COUNT(g.grade_id)                              AS total_grades_issued,
    ROUND(AVG(TIMESTAMPDIFF(HOUR, sub.submitted_at, g.graded_at)) / 24.0, 2)
                                                   AS avg_turnaround_days
FROM instructors AS i
LEFT JOIN instructors AS m      ON i.mentor_id = m.instructor_id
LEFT JOIN instructors AS mentee ON mentee.mentor_id = i.instructor_id
LEFT JOIN grades AS g           ON g.graded_by = i.instructor_id
LEFT JOIN submissions AS sub    ON g.submission_id = sub.submission_id
GROUP BY
    i.instructor_id,
    i.employee_code,
    i.first_name,
    i.last_name,
    m.first_name,
    m.last_name
ORDER BY total_grades_issued DESC, i.employee_code ASC;
