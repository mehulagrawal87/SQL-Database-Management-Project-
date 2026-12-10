-- ============================================================================
-- File:        queries/01_basic_queries.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Demonstrates foundational SQL query clauses:
--              SELECT, WHERE, DISTINCT, ORDER BY, LIMIT, BETWEEN, IN, LIKE,
--              IS NULL, and IS NOT NULL.
-- ============================================================================

USE student_grading_system;

-- 1. SELECT & Column Aliases: List all active students with formatted full names
SELECT
    student_id,
    student_number,
    CONCAT(first_name, ' ', last_name) AS full_name,
    email,
    enrollment_year,
    academic_status
FROM students
WHERE academic_status = 'Active';

-- 2. DISTINCT: Retrieve unique enrollment years across the student body
SELECT DISTINCT
    enrollment_year
FROM students
ORDER BY enrollment_year ASC;

-- 3. DISTINCT across multiple columns: Unique (semester, academic_year) offerings
SELECT DISTINCT
    semester,
    academic_year
FROM courses
ORDER BY academic_year ASC, semester ASC;

-- 4. WHERE + AND/OR: Find 4-credit Fall 2026 courses with capacity >= 45
SELECT
    course_code,
    course_title,
    credits,
    max_capacity
FROM courses
WHERE semester = 'Fall'
  AND academic_year = 2026
  AND credits = 4
  AND max_capacity >= 45
ORDER BY max_capacity DESC;

-- 5. ORDER BY & LIMIT: Fetch the 5 most recently submitted assignment deliverables
SELECT
    submission_id,
    assignment_id,
    student_id,
    submitted_at,
    submission_status
FROM submissions
ORDER BY submitted_at DESC
LIMIT 5;

-- 6. LIMIT with OFFSET (Pagination): Page 2 of students (rows 6-10 alphabetically)
SELECT
    student_id,
    student_number,
    last_name,
    first_name
FROM students
ORDER BY last_name ASC, first_name ASC
LIMIT 5 OFFSET 5;

-- 7. BETWEEN (Numeric Range): Grades with marks obtained between 80.00 and 95.00
SELECT
    grade_id,
    submission_id,
    marks_obtained,
    letter_grade,
    graded_at
FROM grades
WHERE marks_obtained BETWEEN 80.00 AND 95.00
ORDER BY marks_obtained DESC;

-- 8. BETWEEN (Date Range): Assignments due during October 2026
SELECT
    assignment_id,
    course_id,
    title,
    assignment_type,
    due_date
FROM assignments
WHERE due_date BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'
ORDER BY due_date ASC;

-- 9. IN Operator: Filter assignments of specific high-stakes assessment types
SELECT
    assignment_id,
    course_id,
    title,
    assignment_type,
    max_marks,
    weight_percentage
FROM assignments
WHERE assignment_type IN ('Midterm', 'Final Exam', 'Project')
ORDER BY weight_percentage DESC, due_date ASC;

-- 10. NOT IN Operator: Students whose academic status is not Active
SELECT
    student_id,
    student_number,
    first_name,
    last_name,
    academic_status
FROM students
WHERE academic_status NOT IN ('Active');

-- 11. LIKE Pattern Matching: Search courses whose title mentions 'Data' or 'SQL'
SELECT
    course_id,
    course_code,
    course_title,
    credits
FROM courses
WHERE course_title LIKE '%Data%'
   OR course_title LIKE '%SQL%'
ORDER BY course_code ASC;

-- 12. LIKE Prefix Matching (Index-friendly): Find 2025 cohort student numbers
SELECT
    student_id,
    student_number,
    first_name,
    last_name,
    email
FROM students
WHERE student_number LIKE 'STU-2025-%'
ORDER BY student_number ASC;

-- 13. IS NULL: Find top-level courses without prerequisites and instructors without mentors
SELECT
    course_id,
    course_code,
    course_title
FROM courses
WHERE prerequisite_course_id IS NULL
ORDER BY course_code ASC;

SELECT
    instructor_id,
    employee_code,
    CONCAT(first_name, ' ', last_name) AS instructor_name,
    title,
    phone
FROM instructors
WHERE phone IS NULL
   OR mentor_id IS NULL
ORDER BY instructor_id ASC;

-- 14. IS NOT NULL: Submissions where students provided explanatory notes
SELECT
    submission_id,
    assignment_id,
    student_id,
    submission_status,
    submission_notes
FROM submissions
WHERE submission_notes IS NOT NULL
ORDER BY submitted_at DESC
LIMIT 10;
