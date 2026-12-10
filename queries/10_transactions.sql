-- ============================================================================
-- File:        queries/10_transactions.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+ (InnoDB ACID engine)
-- Description: Demonstrates ACID transaction control using START TRANSACTION,
--              COMMIT, ROLLBACK, SAVEPOINT, RELEASE SAVEPOINT, isolation levels,
--              and pessimistic locking reads (SELECT ... FOR UPDATE).
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- 1. ATOMIC COMMIT DEMO (With Cleanup): Enrolling & Submitting Atomically
-- Practical Purpose: Guarantees related multi-table writes succeed together
-- or leave zero partial changes behind.
-- ----------------------------------------------------------------------------
START TRANSACTION;

INSERT INTO students (
    student_number, first_name, last_name, email,
    date_of_birth, gender, department_id, enrollment_year, academic_status
) VALUES (
    'STU-2026-998', 'Taylor', 'Reed', 'taylor.reed.tx@student.edu',
    '2006-03-10', 'Prefer Not to Say', 1, 2026, 'Active'
);

SET @tx_student_id = LAST_INSERT_ID();

-- Lock course row to safely verify capacity before inserting enrollment
SELECT course_id, max_capacity
FROM courses
WHERE course_id = 10
FOR UPDATE;

INSERT INTO enrollments (student_id, course_id, enrollment_status)
VALUES (@tx_student_id, 10, 'Enrolled');

COMMIT;

-- Verify committed state
SELECT student_number, academic_status
FROM students
WHERE student_number = 'STU-2026-998';

-- Clean up temporary demo student so baseline dataset remains unchanged
DELETE FROM students
WHERE student_number = 'STU-2026-998';

-- ----------------------------------------------------------------------------
-- 2. FULL ROLLBACK DEMO: Safely Reverting an Accidental Bulk Grade Change
-- Practical Purpose: Protects data integrity when an unintended update occurs.
-- ----------------------------------------------------------------------------
START TRANSACTION;

-- Inspect baseline grade_id = 17 (marks_obtained = 46.00)
SELECT grade_id, marks_obtained, letter_grade
FROM grades
WHERE grade_id = 17;

-- Simulate erroneous bulk update without a narrow WHERE clause
UPDATE grades
SET marks_obtained = 100.00
WHERE grade_id = 17;

-- Spot the mistake before committing
SELECT grade_id, marks_obtained, letter_grade
FROM grades
WHERE grade_id = 17;

-- Undo all changes made since START TRANSACTION
ROLLBACK;

-- Confirm exact original state is restored
SELECT grade_id, marks_obtained, letter_grade
FROM grades
WHERE grade_id = 17;

-- ----------------------------------------------------------------------------
-- 3. SAVEPOINT & PARTIAL ROLLBACK DEMO: Batch Grading with Disputed Record
-- Practical Purpose: Keep valid steps in a multi-step batch while rolling back
-- only a problematic sub-step using SAVEPOINT.
-- ----------------------------------------------------------------------------
-- Ensure clean baseline isolation level
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;

START TRANSACTION;

-- Step A: Apply +1.00 bonus point to submission 1 (valid adjustment)
UPDATE grades
SET marks_obtained = 97.00
WHERE grade_id = 1;

SAVEPOINT sp_after_valid_grade;

-- Step B: Tentatively adjust grade_id = 2, then discover dispute
UPDATE grades
SET marks_obtained = 99.00
WHERE grade_id = 2;

-- Roll back ONLY Step B while preserving Step A
ROLLBACK TO SAVEPOINT sp_after_valid_grade;

-- Release savepoint once no longer needed
RELEASE SAVEPOINT sp_after_valid_grade;

-- Verify Step A remains modified (97.00) and Step B reverted (88.00)
SELECT grade_id, marks_obtained, letter_grade
FROM grades
WHERE grade_id IN (1, 2);

-- Roll back the entire demonstration batch so sample data remains original
-- (In production batch runs, this would be `COMMIT;`)
ROLLBACK;

-- Final confirmation that sample data is untouched
SELECT grade_id, marks_obtained, letter_grade
FROM grades
WHERE grade_id IN (1, 2);
