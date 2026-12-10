-- ============================================================================
-- File:        queries/08_stored_procedures.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Implements production-style stored procedures with input
--              validation, transaction error handlers (SQLEXCEPTION), capacity
--              checks, atomic grading, and transcript generation.
-- ============================================================================

USE student_grading_system;

DROP PROCEDURE IF EXISTS sp_enroll_student;
DROP PROCEDURE IF EXISTS sp_submit_assignment;
DROP PROCEDURE IF EXISTS sp_grade_submission;
DROP PROCEDURE IF EXISTS sp_get_student_transcript;

DELIMITER $$

-- ----------------------------------------------------------------------------
-- 1. sp_enroll_student
-- Purpose: Safely enrolls an active student in an active course while checking
--          capacity limits, duplicate enrollments, and course prerequisites
--          inside an atomic transaction.
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_enroll_student (
    IN  p_student_id  INT,
    IN  p_course_id   INT,
    OUT p_status_msg  VARCHAR(255)
)
proc_main: BEGIN
    DECLARE v_student_status VARCHAR(30);
    DECLARE v_course_active  BOOLEAN;
    DECLARE v_max_capacity   SMALLINT UNSIGNED;
    DECLARE v_prereq_id      INT;
    DECLARE v_current_count  INT DEFAULT 0;
    DECLARE v_already_exists INT DEFAULT 0;
    DECLARE v_prereq_met     INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_status_msg = 'ERROR: Enrollment failed due to a database exception.';
    END;

    START TRANSACTION;

    -- Validate student exists and is Active
    SELECT academic_status
    INTO v_student_status
    FROM students
    WHERE student_id = p_student_id;

    IF v_student_status IS NULL THEN
        ROLLBACK;
        SET p_status_msg = 'REJECTED: Student ID not found.';
        LEAVE proc_main;
    END IF;

    IF v_student_status <> 'Active' THEN
        ROLLBACK;
        SET p_status_msg = CONCAT('REJECTED: Student status is ', v_student_status, '; must be Active.');
        LEAVE proc_main;
    END IF;

    -- Lock course row to prevent concurrent over-enrollment race conditions
    SELECT is_active, max_capacity, prerequisite_course_id
    INTO v_course_active, v_max_capacity, v_prereq_id
    FROM courses
    WHERE course_id = p_course_id
    FOR UPDATE;

    IF v_course_active IS NULL THEN
        ROLLBACK;
        SET p_status_msg = 'REJECTED: Course ID not found.';
        LEAVE proc_main;
    END IF;

    IF v_course_active = FALSE THEN
        ROLLBACK;
        SET p_status_msg = 'REJECTED: Course is not active.';
        LEAVE proc_main;
    END IF;

    -- Check duplicate enrollment
    SELECT COUNT(*)
    INTO v_already_exists
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id  = p_course_id
      AND enrollment_status IN ('Enrolled', 'Completed');

    IF v_already_exists > 0 THEN
        ROLLBACK;
        SET p_status_msg = 'REJECTED: Student is already enrolled in or has completed this course.';
        LEAVE proc_main;
    END IF;

    -- Verify prerequisite completion if course defines a prerequisite
    IF v_prereq_id IS NOT NULL THEN
        SELECT COUNT(*)
        INTO v_prereq_met
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id  = v_prereq_id
          AND enrollment_status IN ('Completed', 'Enrolled');

        IF v_prereq_met = 0 THEN
            ROLLBACK;
            SET p_status_msg = CONCAT('REJECTED: Missing prerequisite course_id = ', v_prereq_id, '.');
            LEAVE proc_main;
        END IF;
    END IF;

    -- Check available seats
    SELECT COUNT(*)
    INTO v_current_count
    FROM enrollments
    WHERE course_id = p_course_id
      AND enrollment_status IN ('Enrolled', 'Completed')
    FOR UPDATE;

    IF v_current_count >= v_max_capacity THEN
        ROLLBACK;
        SET p_status_msg = 'REJECTED: Course has reached maximum capacity.';
        LEAVE proc_main;
    END IF;

    -- Insert enrollment (or re-activate if previously Dropped/Withdrawn)
    INSERT INTO enrollments (student_id, course_id, enrolled_at, enrollment_status)
    VALUES (p_student_id, p_course_id, CURRENT_TIMESTAMP, 'Enrolled')
    ON DUPLICATE KEY UPDATE
        enrolled_at       = CURRENT_TIMESTAMP,
        enrollment_status = 'Enrolled';

    COMMIT;
    SET p_status_msg = 'SUCCESS: Student enrolled successfully.';
END$$

-- ----------------------------------------------------------------------------
-- 2. sp_submit_assignment
-- Purpose: Records a student assignment submission or increments attempt_number
--          on resubmission, automatically enforcing late-submission policy.
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_submit_assignment (
    IN  p_assignment_id  INT,
    IN  p_student_id     INT,
    IN  p_submission_url VARCHAR(255),
    IN  p_notes          TEXT,
    OUT p_status_msg     VARCHAR(255)
)
proc_submit: BEGIN
    DECLARE v_course_id   INT;
    DECLARE v_due_date    DATETIME;
    DECLARE v_allow_late  BOOLEAN;
    DECLARE v_enrolled    INT DEFAULT 0;
    DECLARE v_sub_status  VARCHAR(20);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_status_msg = 'ERROR: Submission failed due to a database exception.';
    END;

    SELECT course_id, due_date, allow_late_submission
    INTO v_course_id, v_due_date, v_allow_late
    FROM assignments
    WHERE assignment_id = p_assignment_id;

    IF v_course_id IS NULL THEN
        SET p_status_msg = 'REJECTED: Assignment ID not found.';
        LEAVE proc_submit;
    END IF;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE student_id = p_student_id
      AND course_id  = v_course_id
      AND enrollment_status IN ('Enrolled', 'Completed');

    IF v_enrolled = 0 THEN
        SET p_status_msg = 'REJECTED: Student is not actively enrolled in this course.';
        LEAVE proc_submit;
    END IF;

    IF CURRENT_TIMESTAMP > v_due_date THEN
        IF v_allow_late = FALSE THEN
            SET p_status_msg = 'REJECTED: Deadline passed and late submissions are disabled.';
            LEAVE proc_submit;
        END IF;
        SET v_sub_status = 'Late';
    ELSE
        SET v_sub_status = 'Submitted';
    END IF;

    START TRANSACTION;

    INSERT INTO submissions (
        assignment_id, student_id, submitted_at,
        submission_url, submission_notes, submission_status, attempt_number
    ) VALUES (
        p_assignment_id, p_student_id, CURRENT_TIMESTAMP,
        p_submission_url, p_notes, v_sub_status, 1
    )
    ON DUPLICATE KEY UPDATE
        submitted_at      = CURRENT_TIMESTAMP,
        submission_url    = VALUES(submission_url),
        submission_notes  = VALUES(submission_notes),
        submission_status = VALUES(submission_status),
        attempt_number    = attempt_number + 1;

    COMMIT;
    SET p_status_msg = CONCAT('SUCCESS: Deliverable recorded with status ', v_sub_status, '.');
END$$

-- ----------------------------------------------------------------------------
-- 3. sp_grade_submission
-- Purpose: Atomically validates marks against assignment max_marks, computes
--          the letter grade, inserts/updates `grades`, and marks the parent
--          submission row as 'Graded'.
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_grade_submission (
    IN  p_submission_id INT,
    IN  p_instructor_id INT,
    IN  p_marks         DECIMAL(6,2),
    IN  p_feedback      TEXT,
    OUT p_status_msg    VARCHAR(255)
)
proc_grade: BEGIN
    DECLARE v_max_marks DECIMAL(6,2);
    DECLARE v_pct       DECIMAL(6,2);
    DECLARE v_letter    CHAR(2);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_status_msg = 'ERROR: Grading failed due to a database exception.';
    END;

    SELECT a.max_marks
    INTO v_max_marks
    FROM submissions AS sub
    INNER JOIN assignments AS a ON sub.assignment_id = a.assignment_id
    WHERE sub.submission_id = p_submission_id;

    IF v_max_marks IS NULL THEN
        SET p_status_msg = 'REJECTED: Submission ID not found.';
        LEAVE proc_grade;
    END IF;

    IF p_marks < 0 OR p_marks > v_max_marks THEN
        SET p_status_msg = CONCAT('REJECTED: Marks must be between 0 and ', v_max_marks, '.');
        LEAVE proc_grade;
    END IF;

    SET v_pct = (p_marks / v_max_marks) * 100.00;
    SET v_letter = CASE
        WHEN v_pct >= 95.00 THEN 'A+'
        WHEN v_pct >= 90.00 THEN 'A'
        WHEN v_pct >= 85.00 THEN 'A-'
        WHEN v_pct >= 80.00 THEN 'B+'
        WHEN v_pct >= 75.00 THEN 'B'
        WHEN v_pct >= 70.00 THEN 'B-'
        WHEN v_pct >= 65.00 THEN 'C+'
        WHEN v_pct >= 60.00 THEN 'C'
        WHEN v_pct >= 55.00 THEN 'C-'
        WHEN v_pct >= 50.00 THEN 'D'
        ELSE 'F'
    END;

    START TRANSACTION;

    INSERT INTO grades (
        submission_id, graded_by, marks_obtained, letter_grade, feedback, graded_at
    ) VALUES (
        p_submission_id, p_instructor_id, p_marks, v_letter, p_feedback, CURRENT_TIMESTAMP
    )
    ON DUPLICATE KEY UPDATE
        graded_by      = VALUES(graded_by),
        marks_obtained = VALUES(marks_obtained),
        letter_grade   = VALUES(letter_grade),
        feedback       = VALUES(feedback),
        graded_at      = CURRENT_TIMESTAMP;

    UPDATE submissions
    SET submission_status = 'Graded'
    WHERE submission_id = p_submission_id;

    COMMIT;
    SET p_status_msg = CONCAT('SUCCESS: Graded submission ', p_submission_id, ' as ', v_letter, '.');
END$$

-- ----------------------------------------------------------------------------
-- 4. sp_get_student_transcript
-- Purpose: Returns a course-by-course academic transcript summary for a student.
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_get_student_transcript (
    IN p_student_id INT
)
BEGIN
    SELECT
        s.student_number,
        CONCAT(s.first_name, ' ', s.last_name)                AS student_name,
        c.course_code,
        c.course_title,
        c.credits,
        e.enrollment_status,
        COUNT(g.grade_id)                                     AS graded_assignments,
        ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS avg_percentage
    FROM enrollments AS e
    INNER JOIN students AS s      ON e.student_id = s.student_id
    INNER JOIN courses AS c       ON e.course_id = c.course_id
    LEFT JOIN assignments AS a    ON c.course_id = a.course_id
    LEFT JOIN submissions AS sub  ON a.assignment_id = sub.assignment_id
                                 AND sub.student_id = s.student_id
    LEFT JOIN grades AS g         ON sub.submission_id = g.submission_id
    WHERE e.student_id = p_student_id
    GROUP BY
        s.student_number,
        s.first_name,
        s.last_name,
        c.course_code,
        c.course_title,
        c.credits,
        e.enrollment_status
    ORDER BY c.course_code ASC;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- Verification Calls (Non-destructive)
-- ----------------------------------------------------------------------------
-- Read-only transcript lookup for student 1 (Aarav Sharma)
CALL sp_get_student_transcript(1);

-- Test validation guard: trying to enroll student 1 in CS101 again (rejected)
CALL sp_enroll_student(1, 1, @enroll_msg);
SELECT @enroll_msg AS duplicate_guard_test;

-- Test validation guard: trying to enroll student 22 in CS301 without prereq
CALL sp_enroll_student(22, 3, @prereq_msg);
SELECT @prereq_msg AS prerequisite_guard_test;
