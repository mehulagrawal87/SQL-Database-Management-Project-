-- ============================================================================
-- File:        queries/03_joins.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Demonstrates practical SQL joins across normalized academic
--              entities: INNER JOIN, LEFT JOIN, RIGHT JOIN, CROSS JOIN,
--              SELF JOIN, and MySQL FULL OUTER JOIN emulation.
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- 1. INNER JOIN (Multi-Table): Full Graded Submission Transcript
-- Purpose: Retrieve only submissions that have been graded, along with student,
--          course, assignment, and grading instructor details.
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name)       AS student_name,
    c.course_code,
    a.title                                      AS assignment_title,
    a.max_marks,
    g.marks_obtained,
    ROUND((g.marks_obtained / a.max_marks) * 100, 2) AS score_percentage,
    g.letter_grade,
    CONCAT(i.first_name, ' ', i.last_name)       AS graded_by_instructor,
    g.graded_at
FROM grades AS g
INNER JOIN submissions AS sub
    ON g.submission_id = sub.submission_id
INNER JOIN assignments AS a
    ON sub.assignment_id = a.assignment_id
INNER JOIN courses AS c
    ON a.course_id = c.course_id
INNER JOIN students AS s
    ON sub.student_id = s.student_id
INNER JOIN instructors AS i
    ON g.graded_by = i.instructor_id
ORDER BY c.course_code ASC, score_percentage DESC;

-- ----------------------------------------------------------------------------
-- 2. LEFT JOIN: Find Submitted Assignments Not Yet Graded
-- Purpose: Retain all submissions—even when no matching row exists in `grades`
--          (`g.grade_id IS NULL`)—to surface instructor grading backlogs.
-- ----------------------------------------------------------------------------
SELECT
    sub.submission_id,
    c.course_code,
    a.title                                AS assignment_title,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    sub.submitted_at,
    sub.submission_status,
    g.grade_id
FROM submissions AS sub
INNER JOIN assignments AS a
    ON sub.assignment_id = a.assignment_id
INNER JOIN courses AS c
    ON a.course_id = c.course_id
INNER JOIN students AS s
    ON sub.student_id = s.student_id
LEFT JOIN grades AS g
    ON sub.submission_id = g.submission_id
WHERE g.grade_id IS NULL
ORDER BY sub.submitted_at ASC;

-- ----------------------------------------------------------------------------
-- 3. LEFT JOIN: Identify Students Without Any Active Enrollments
-- Purpose: Spot students who are currently not enrolled in any course (e.g.,
--          students on leave or needing advisor outreach).
-- ----------------------------------------------------------------------------
SELECT
    s.student_id,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    d.department_code,
    s.academic_status,
    COUNT(e.enrollment_id)                 AS total_enrollments
FROM students AS s
INNER JOIN departments AS d
    ON s.department_id = d.department_id
LEFT JOIN enrollments AS e
    ON s.student_id = e.student_id
GROUP BY
    s.student_id,
    s.student_number,
    s.first_name,
    s.last_name,
    d.department_code,
    s.academic_status
HAVING COUNT(e.enrollment_id) = 0;

-- ----------------------------------------------------------------------------
-- 4. RIGHT JOIN: Instructor Course Allocation (Including Unassigned Faculty)
-- Purpose: Ensure every instructor appears in the roster even if they have
--          not yet been assigned a course (e.g., Instructor 7 Hannah Kim).
-- ----------------------------------------------------------------------------
SELECT
    i.employee_code,
    CONCAT(i.first_name, ' ', i.last_name) AS instructor_name,
    i.title,
    c.course_code,
    c.course_title,
    c.semester,
    c.academic_year
FROM courses AS c
RIGHT JOIN instructors AS i
    ON c.instructor_id = i.instructor_id
ORDER BY i.employee_code ASC, c.course_code ASC;

-- ----------------------------------------------------------------------------
-- 5. RIGHT JOIN: Courses Without Any Enrolled Students
-- Purpose: Surface newly scheduled courses (such as Spring 2027 CS401) that
--          currently have zero enrollments.
-- ----------------------------------------------------------------------------
SELECT
    c.course_code,
    c.course_title,
    c.semester,
    c.academic_year,
    COUNT(e.enrollment_id) AS enrolled_students
FROM enrollments AS e
RIGHT JOIN courses AS c
    ON e.course_id = c.course_id
GROUP BY
    c.course_id,
    c.course_code,
    c.course_title,
    c.semester,
    c.academic_year
ORDER BY enrolled_students ASC, c.course_code ASC;

-- ----------------------------------------------------------------------------
-- 6. CROSS JOIN: Expected Course-Assignment Matrix vs Actual Submissions
-- Purpose: Generate the Cartesian product of active enrollments and their
--          course assignments to identify missing coursework deliverables.
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    c.course_code,
    a.assignment_id,
    a.title                                AS assignment_title,
    a.due_date,
    CASE
        WHEN sub.submission_id IS NOT NULL THEN sub.submission_status
        WHEN a.due_date < '2026-12-09 23:59:59' THEN 'Missing (Overdue)'
        ELSE 'Pending (Not Due Yet)'
    END AS delivery_state
FROM students AS s
CROSS JOIN assignments AS a
INNER JOIN courses AS c
    ON a.course_id = c.course_id
INNER JOIN enrollments AS e
    ON e.student_id = s.student_id
   AND e.course_id  = c.course_id
   AND e.enrollment_status IN ('Enrolled', 'Completed')
LEFT JOIN submissions AS sub
    ON sub.assignment_id = a.assignment_id
   AND sub.student_id    = s.student_id
WHERE sub.submission_id IS NULL
ORDER BY a.due_date ASC, c.course_code ASC, s.student_number ASC;

-- ----------------------------------------------------------------------------
-- 7. SELF JOIN (Curriculum Prerequisites): Map Courses to Prerequisite Courses
-- Purpose: Join `courses` to itself to display required prior coursework.
-- ----------------------------------------------------------------------------
SELECT
    c.course_code                        AS course_code,
    c.course_title                       AS course_title,
    COALESCE(p.course_code, 'None')      AS prerequisite_code,
    COALESCE(p.course_title, 'No Prerequisite') AS prerequisite_title
FROM courses AS c
LEFT JOIN courses AS p
    ON c.prerequisite_course_id = p.course_id
ORDER BY c.course_code ASC;

-- ----------------------------------------------------------------------------
-- 8. SELF JOIN (Faculty Mentorship): Map Junior Instructors to Faculty Mentors
-- Purpose: Join `instructors` to itself to inspect mentorship pairing.
-- ----------------------------------------------------------------------------
SELECT
    mentee.employee_code                                AS mentee_code,
    CONCAT(mentee.first_name, ' ', mentee.last_name)    AS mentee_name,
    mentee.title                                        AS mentee_title,
    COALESCE(mentor.employee_code, 'N/A')               AS mentor_code,
    COALESCE(CONCAT(mentor.first_name, ' ', mentor.last_name), 'Independent / Senior Faculty')
                                                        AS mentor_name
FROM instructors AS mentee
LEFT JOIN instructors AS mentor
    ON mentee.mentor_id = mentor.instructor_id
ORDER BY mentee.instructor_id ASC;

-- ----------------------------------------------------------------------------
-- 9. FULL OUTER JOIN Emulation in MySQL 8.0+
-- Note: MySQL does not support the FULL OUTER JOIN keyword directly (unlike
--       PostgreSQL). Emulate it using LEFT JOIN ... UNION ... RIGHT JOIN.
-- Purpose: Audit all departments and courses, ensuring both empty departments
--          and any hypothetical unlinked courses would appear.
-- ----------------------------------------------------------------------------
SELECT
    d.department_code,
    d.department_name,
    c.course_code,
    c.course_title
FROM departments AS d
LEFT JOIN courses AS c
    ON d.department_id = c.department_id

UNION

SELECT
    d.department_code,
    d.department_name,
    c.course_code,
    c.course_title
FROM departments AS d
RIGHT JOIN courses AS c
    ON d.department_id = c.department_id
ORDER BY department_code ASC, course_code ASC;
