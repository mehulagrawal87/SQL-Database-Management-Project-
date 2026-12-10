-- ============================================================================
-- File:        reports/course_analytics.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Course and Department analytical reports:
--                1. Course-Wise Average Grades & Grade Band Distribution
--                2. Course Enrollment & Seat Capacity Utilization
--                3. Department-Wise Student Statistics & Performance Summary
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- REPORT 1: Course-Wise Average Grades and Pass Rate
-- ----------------------------------------------------------------------------
SELECT
    c.course_code,
    c.course_title,
    d.department_code,
    CONCAT(i.first_name, ' ', i.last_name)                       AS instructor_name,
    COUNT(g.grade_id)                                            AS graded_submissions,
    ROUND(AVG(g.marks_obtained), 2)                              AS avg_raw_marks,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2)        AS avg_percentage,
    ROUND(MIN((g.marks_obtained / a.max_marks) * 100), 2)        AS min_percentage,
    ROUND(MAX((g.marks_obtained / a.max_marks) * 100), 2)        AS max_percentage,
    SUM(CASE WHEN g.letter_grade IN ('A+','A','A-') THEN 1 ELSE 0 END) AS count_a_range,
    SUM(CASE WHEN g.letter_grade IN ('B+','B','B-') THEN 1 ELSE 0 END) AS count_b_range,
    SUM(CASE WHEN g.letter_grade IN ('C+','C','C-') THEN 1 ELSE 0 END) AS count_c_range,
    SUM(CASE WHEN g.letter_grade IN ('D','F')       THEN 1 ELSE 0 END) AS count_d_or_f,
    ROUND(
        (SUM(CASE WHEN g.letter_grade <> 'F' THEN 1 ELSE 0 END) / NULLIF(COUNT(g.grade_id), 0)) * 100,
        1
    )                                                            AS pass_rate_pct
FROM courses AS c
INNER JOIN departments AS d   ON c.department_id = d.department_id
INNER JOIN instructors AS i   ON c.instructor_id = i.instructor_id
LEFT JOIN assignments AS a    ON c.course_id = a.course_id
LEFT JOIN submissions AS sub  ON a.assignment_id = sub.assignment_id
LEFT JOIN grades AS g         ON sub.submission_id = g.submission_id
GROUP BY
    c.course_id,
    c.course_code,
    c.course_title,
    d.department_code,
    i.first_name,
    i.last_name
ORDER BY avg_percentage DESC, c.course_code ASC;

-- ----------------------------------------------------------------------------
-- REPORT 2: Course Enrollment & Capacity Utilization
-- ----------------------------------------------------------------------------
SELECT
    c.course_code,
    c.course_title,
    c.semester,
    c.academic_year,
    c.max_capacity,
    SUM(CASE WHEN e.enrollment_status = 'Enrolled'  THEN 1 ELSE 0 END) AS active_enrolled,
    SUM(CASE WHEN e.enrollment_status = 'Completed' THEN 1 ELSE 0 END) AS completed,
    SUM(CASE WHEN e.enrollment_status = 'Dropped'   THEN 1 ELSE 0 END) AS dropped,
    c.max_capacity - SUM(CASE WHEN e.enrollment_status IN ('Enrolled', 'Completed') THEN 1 ELSE 0 END)
                                                                       AS remaining_seats,
    ROUND(
        (SUM(CASE WHEN e.enrollment_status IN ('Enrolled', 'Completed') THEN 1 ELSE 0 END)
         / c.max_capacity) * 100,
        1
    )                                                                  AS fill_rate_pct
FROM courses AS c
LEFT JOIN enrollments AS e ON c.course_id = e.course_id
GROUP BY
    c.course_id,
    c.course_code,
    c.course_title,
    c.semester,
    c.academic_year,
    c.max_capacity
ORDER BY fill_rate_pct DESC, c.course_code ASC;

-- ----------------------------------------------------------------------------
-- REPORT 3: Department-Wise Student Statistics & Academic Performance
-- ----------------------------------------------------------------------------
WITH dept_student_counts AS (
    SELECT
        department_id,
        COUNT(*) AS total_students,
        SUM(CASE WHEN academic_status = 'Active'    THEN 1 ELSE 0 END) AS active_students,
        SUM(CASE WHEN academic_status = 'On Leave'  THEN 1 ELSE 0 END) AS on_leave_students,
        SUM(CASE WHEN academic_status = 'Graduated' THEN 1 ELSE 0 END) AS graduated_students
    FROM students
    GROUP BY department_id
),
dept_course_stats AS (
    SELECT
        c.department_id,
        COUNT(DISTINCT c.course_id)                           AS courses_offered,
        COUNT(DISTINCT sub.submission_id)                     AS total_submissions,
        COUNT(DISTINCT g.grade_id)                            AS graded_submissions,
        ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS dept_avg_score_pct
    FROM courses AS c
    LEFT JOIN assignments AS a   ON c.course_id = a.course_id
    LEFT JOIN submissions AS sub ON a.assignment_id = sub.assignment_id
    LEFT JOIN grades AS g        ON sub.submission_id = g.submission_id
    GROUP BY c.department_id
)
SELECT
    d.department_code,
    d.department_name,
    d.building,
    COALESCE(dsc.total_students, 0)     AS total_students,
    COALESCE(dsc.active_students, 0)    AS active_students,
    COALESCE(dsc.on_leave_students, 0)  AS on_leave_students,
    COALESCE(dsc.graduated_students, 0) AS graduated_students,
    COALESCE(dcs.courses_offered, 0)    AS courses_offered,
    COALESCE(dcs.total_submissions, 0)  AS total_submissions,
    COALESCE(dcs.graded_submissions, 0) AS graded_submissions,
    COALESCE(dcs.dept_avg_score_pct, 0) AS dept_avg_score_pct
FROM departments AS d
LEFT JOIN dept_student_counts AS dsc ON d.department_id = dsc.department_id
LEFT JOIN dept_course_stats AS dcs   ON d.department_id = dcs.department_id
ORDER BY dept_avg_score_pct DESC, total_students DESC;
