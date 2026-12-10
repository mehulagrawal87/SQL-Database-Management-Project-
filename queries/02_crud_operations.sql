-- ============================================================================
-- File:        queries/02_crud_operations.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Demonstrates full Create, Read, Update, and Delete (CRUD)
--              operations using a dedicated test student record ('STU-2026-999')
--              so that the baseline sample dataset remains intact after running.
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- CREATE (INSERT): Add a temporary test student and enroll them in CS101
-- ----------------------------------------------------------------------------
INSERT INTO students (
    student_number,
    first_name,
    last_name,
    email,
    date_of_birth,
    gender,
    department_id,
    enrollment_year,
    academic_status
) VALUES (
    'STU-2026-999',
    'Jordan',
    'Blake',
    'jordan.blake.demo@student.edu',
    '2006-04-15',
    'Non-Binary',
    1,
    2026,
    'Active'
);

-- Retrieve the newly generated surrogate key for the test record
SET @demo_student_id = LAST_INSERT_ID();

-- Insert an enrollment for the newly created student into CS101 (course_id = 1)
INSERT INTO enrollments (
    student_id,
    course_id,
    enrollment_status
) VALUES (
    @demo_student_id,
    1,
    'Enrolled'
);

-- ----------------------------------------------------------------------------
-- READ (SELECT): Verify the created student and enrollment records
-- ----------------------------------------------------------------------------
SELECT
    s.student_id,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    s.email,
    s.academic_status,
    e.enrollment_id,
    e.course_id,
    e.enrollment_status
FROM students AS s
INNER JOIN enrollments AS e
    ON s.student_id = e.student_id
WHERE s.student_id = @demo_student_id;

-- ----------------------------------------------------------------------------
-- UPDATE: Modify student email/status and mark their enrollment Completed
-- ----------------------------------------------------------------------------
UPDATE students
SET
    email           = 'j.blake.updated@student.edu',
    academic_status = 'On Leave'
WHERE student_number = 'STU-2026-999';

-- Multi-table UPDATE using JOIN: Update enrollment status when student takes leave
UPDATE enrollments AS e
INNER JOIN students AS s
    ON e.student_id = s.student_id
SET e.enrollment_status = 'Withdrawn'
WHERE s.student_number = 'STU-2026-999'
  AND e.course_id = 1;

-- Confirm updates took effect
SELECT
    s.student_number,
    s.email,
    s.academic_status,
    e.enrollment_status
FROM students AS s
INNER JOIN enrollments AS e
    ON s.student_id = e.student_id
WHERE s.student_number = 'STU-2026-999';

-- ----------------------------------------------------------------------------
-- DELETE: Clean up the test student record.
-- Because enrollments.fk_enrollments_student specifies ON DELETE CASCADE,
-- deleting the parent student automatically removes the child enrollment.
-- ----------------------------------------------------------------------------
DELETE FROM students
WHERE student_number = 'STU-2026-999';

-- Verify zero leftover rows for the test student
SELECT COUNT(*) AS remaining_demo_students
FROM students
WHERE student_number = 'STU-2026-999';

-- ----------------------------------------------------------------------------
-- SAFE BULK UPDATE / DELETE PATTERN (Rolled Back Demo)
-- Always preview affected rows with SELECT before bulk DML, and wrap risky
-- adjustments in an explicit transaction during verification.
-- ----------------------------------------------------------------------------
START TRANSACTION;

-- Preview target rows
SELECT grade_id, submission_id, marks_obtained, letter_grade
FROM grades
WHERE marks_obtained < 60.00;

-- Apply temporary 2-point curve for demonstration
UPDATE grades
SET marks_obtained = marks_obtained + 2.00
WHERE marks_obtained < 60.00;

-- Inspect modified state before deciding
SELECT grade_id, submission_id, marks_obtained, letter_grade
FROM grades
WHERE marks_obtained < 62.00;

-- Revert demonstration change so seeded sample data stays unaltered
ROLLBACK;
