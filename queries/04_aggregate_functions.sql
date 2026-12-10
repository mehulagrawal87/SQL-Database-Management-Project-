-- ============================================================================
-- File:        queries/04_aggregate_functions.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Demonstrates SQL aggregate functions (COUNT, SUM, AVG, MIN, MAX)
--              combined with GROUP BY and HAVING for course, student,
--              assignment, instructor, and department metrics.
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- 1. Average Marks and Percentage Breakdown per Course
-- ----------------------------------------------------------------------------
SELECT
    c.course_code,
    c.course_title,
    COUNT(g.grade_id)                                        AS graded_submissions,
    ROUND(AVG(g.marks_obtained), 2)                          AS avg_raw_marks,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2)    AS avg_percentage,
    ROUND(MIN((g.marks_obtained / a.max_marks) * 100), 2)    AS min_percentage,
    ROUND(MAX((g.marks_obtained / a.max_marks) * 100), 2)    AS max_percentage
FROM courses AS c
INNER JOIN assignments AS a
    ON c.course_id = a.course_id
INNER JOIN submissions AS sub
    ON a.assignment_id = sub.assignment_id
INNER JOIN grades AS g
    ON sub.submission_id = g.submission_id
GROUP BY c.course_id, c.course_code, c.course_title
ORDER BY avg_percentage DESC;

-- ----------------------------------------------------------------------------
-- 2. Highest Scoring Students (Minimum 2 Graded Submissions, HAVING filter)
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name)                AS student_name,
    d.department_code,
    COUNT(g.grade_id)                                     AS graded_count,
    SUM(g.marks_obtained)                                 AS total_marks_earned,
    SUM(a.max_marks)                                      AS total_possible_marks,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS avg_percentage,
    MAX((g.marks_obtained / a.max_marks) * 100)           AS best_percentage
FROM students AS s
INNER JOIN departments AS d
    ON s.department_id = d.department_id
INNER JOIN submissions AS sub
    ON s.student_id = sub.student_id
INNER JOIN assignments AS a
    ON sub.assignment_id = a.assignment_id
INNER JOIN grades AS g
    ON sub.submission_id = g.submission_id
GROUP BY s.student_id, s.student_number, s.first_name, s.last_name, d.department_code
HAVING COUNT(g.grade_id) >= 2
ORDER BY avg_percentage DESC, graded_count DESC
LIMIT 10;

-- ----------------------------------------------------------------------------
-- 3. Number of Students Enrolled per Course (Conditional Aggregation)
-- ----------------------------------------------------------------------------
SELECT
    c.course_code,
    c.course_title,
    c.max_capacity,
    COUNT(e.enrollment_id)                                                   AS total_records,
    SUM(CASE WHEN e.enrollment_status = 'Enrolled'  THEN 1 ELSE 0 END)       AS active_enrolled,
    SUM(CASE WHEN e.enrollment_status = 'Completed' THEN 1 ELSE 0 END)       AS completed_count,
    SUM(CASE WHEN e.enrollment_status = 'Dropped'   THEN 1 ELSE 0 END)       AS dropped_count,
    ROUND(
        (SUM(CASE WHEN e.enrollment_status IN ('Enrolled', 'Completed') THEN 1 ELSE 0 END)
         / c.max_capacity) * 100,
        1
    )                                                                        AS capacity_utilization_pct
FROM courses AS c
LEFT JOIN enrollments AS e
    ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_code, c.course_title, c.max_capacity
ORDER BY active_enrolled DESC, c.course_code ASC;

-- ----------------------------------------------------------------------------
-- 4. Assignment Submission & Grading Statistics
-- ----------------------------------------------------------------------------
SELECT
    c.course_code,
    a.assignment_id,
    a.title                                                              AS assignment_title,
    a.assignment_type,
    a.max_marks,
    COUNT(sub.submission_id)                                             AS total_submissions,
    SUM(CASE WHEN sub.submitted_at <= a.due_date THEN 1 ELSE 0 END)      AS on_time_submissions,
    SUM(CASE WHEN sub.submitted_at >  a.due_date THEN 1 ELSE 0 END)      AS late_submissions,
    COUNT(g.grade_id)                                                    AS graded_count,
    ROUND(AVG(g.marks_obtained), 2)                                      AS avg_marks,
    MIN(g.marks_obtained)                                                AS lowest_marks,
    MAX(g.marks_obtained)                                                AS highest_marks
FROM assignments AS a
INNER JOIN courses AS c
    ON a.course_id = c.course_id
LEFT JOIN submissions AS sub
    ON a.assignment_id = sub.assignment_id
LEFT JOIN grades AS g
    ON sub.submission_id = g.submission_id
GROUP BY
    c.course_code,
    a.assignment_id,
    a.title,
    a.assignment_type,
    a.max_marks
ORDER BY c.course_code ASC, a.assignment_id ASC;

-- ----------------------------------------------------------------------------
-- 5. Instructor-Wise Course & Grading Statistics
-- ----------------------------------------------------------------------------
SELECT
    i.employee_code,
    CONCAT(i.first_name, ' ', i.last_name)                AS instructor_name,
    i.title,
    COUNT(DISTINCT c.course_id)                           AS courses_taught,
    COUNT(DISTINCT e.student_id)                          AS distinct_students_taught,
    COUNT(DISTINCT sub.submission_id)                     AS submissions_received,
    COUNT(DISTINCT g.grade_id)                            AS submissions_graded,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS avg_student_score_pct
FROM instructors AS i
LEFT JOIN courses AS c
    ON i.instructor_id = c.instructor_id
LEFT JOIN enrollments AS e
    ON c.course_id = e.course_id
   AND e.enrollment_status IN ('Enrolled', 'Completed')
LEFT JOIN assignments AS a
    ON c.course_id = a.course_id
LEFT JOIN submissions AS sub
    ON a.assignment_id = sub.assignment_id
LEFT JOIN grades AS g
    ON sub.submission_id = g.submission_id
GROUP BY i.instructor_id, i.employee_code, i.first_name, i.last_name, i.title
ORDER BY courses_taught DESC, avg_student_score_pct DESC;

-- ----------------------------------------------------------------------------
-- 6. Department-Wise Student Count and Academic Performance (with HAVING)
-- ----------------------------------------------------------------------------
SELECT
    d.department_code,
    d.department_name,
    COUNT(DISTINCT s.student_id)                          AS total_students,
    COUNT(DISTINCT c.course_id)                           AS courses_offered,
    COUNT(DISTINCT g.grade_id)                            AS graded_work_count,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS dept_avg_percentage,
    ROUND(MIN((g.marks_obtained / a.max_marks) * 100), 2) AS dept_min_percentage,
    ROUND(MAX((g.marks_obtained / a.max_marks) * 100), 2) AS dept_max_percentage
FROM departments AS d
LEFT JOIN students AS s
    ON d.department_id = s.department_id
LEFT JOIN courses AS c
    ON d.department_id = c.department_id
LEFT JOIN assignments AS a
    ON c.course_id = a.course_id
LEFT JOIN submissions AS sub
    ON a.assignment_id = sub.assignment_id
LEFT JOIN grades AS g
    ON sub.submission_id = g.submission_id
GROUP BY d.department_id, d.department_code, d.department_name
HAVING COUNT(DISTINCT g.grade_id) > 0
ORDER BY dept_avg_percentage DESC;
