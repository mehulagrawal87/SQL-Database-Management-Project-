-- ============================================================================
-- File:        queries/09_triggers_and_functions.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Implements reusable User-Defined Functions (UDFs) and Triggers
--              for automated letter-grade calculation, GPA point conversion,
--              self-reference cycle prevention, enrollment enforcement on
--              submissions, and an immutable grade-change audit trail.
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- Audit table populated automatically by AFTER UPDATE trigger on `grades`
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS grade_audit_log (
    audit_id         INT          AUTO_INCREMENT PRIMARY KEY,
    grade_id         INT          NOT NULL,
    submission_id    INT          NOT NULL,
    old_marks        DECIMAL(6,2) NOT NULL,
    new_marks        DECIMAL(6,2) NOT NULL,
    old_letter_grade CHAR(2)      NOT NULL,
    new_letter_grade CHAR(2)      NOT NULL,
    changed_by       INT          NOT NULL,
    changed_at       TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Clean drop for idempotent re-execution
DROP FUNCTION IF EXISTS fn_calculate_letter_grade;
DROP FUNCTION IF EXISTS fn_get_grade_points;
DROP FUNCTION IF EXISTS fn_student_course_average;

DROP TRIGGER IF EXISTS trg_courses_prevent_self_prereq_ins;
DROP TRIGGER IF EXISTS trg_courses_prevent_self_prereq_upd;
DROP TRIGGER IF EXISTS trg_instructors_prevent_self_mentor_ins;
DROP TRIGGER IF EXISTS trg_instructors_prevent_self_mentor_upd;
DROP TRIGGER IF EXISTS trg_submissions_validate_before_insert;
DROP TRIGGER IF EXISTS trg_grades_validate_before_insert;
DROP TRIGGER IF EXISTS trg_grades_validate_before_update;
DROP TRIGGER IF EXISTS trg_grades_after_insert_sync_status;
DROP TRIGGER IF EXISTS trg_grades_after_update_audit;

DELIMITER $$

-- ============================================================================
-- PART A: USER-DEFINED FUNCTIONS (UDFs)
-- Note: Declared DETERMINISTIC with NO SQL / READS SQL DATA so creation
-- succeeds even when MySQL binary logging (`log_bin_trust_function_creators=0`)
-- is active.
-- ============================================================================

-- 1. Compute standardized letter grade from marks obtained and max marks
CREATE FUNCTION fn_calculate_letter_grade (
    p_marks     DECIMAL(6,2),
    p_max_marks DECIMAL(6,2)
)
RETURNS CHAR(2)
DETERMINISTIC
NO SQL
BEGIN
    DECLARE v_pct DECIMAL(6,2);

    IF p_max_marks IS NULL OR p_max_marks <= 0 THEN
        RETURN 'F';
    END IF;

    SET v_pct = (p_marks / p_max_marks) * 100.00;

    RETURN CASE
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
END$$

-- 2. Map letter grade to 4.0 GPA scale
CREATE FUNCTION fn_get_grade_points (
    p_letter_grade CHAR(2)
)
RETURNS DECIMAL(3,2)
DETERMINISTIC
NO SQL
BEGIN
    RETURN CASE p_letter_grade
        WHEN 'A+' THEN 4.00
        WHEN 'A'  THEN 4.00
        WHEN 'A-' THEN 3.70
        WHEN 'B+' THEN 3.30
        WHEN 'B'  THEN 3.00
        WHEN 'B-' THEN 2.70
        WHEN 'C+' THEN 2.30
        WHEN 'C'  THEN 2.00
        WHEN 'C-' THEN 1.70
        WHEN 'D'  THEN 1.00
        ELSE 0.00
    END;
END$$

-- 3. Calculate a student's weighted average percentage in a specific course
CREATE FUNCTION fn_student_course_average (
    p_student_id INT,
    p_course_id  INT
)
RETURNS DECIMAL(5,2)
DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_weighted_avg DECIMAL(5,2);

    SELECT ROUND(
        SUM((g.marks_obtained / a.max_marks) * a.weight_percentage)
        / NULLIF(SUM(a.weight_percentage), 0),
        2
    )
    INTO v_weighted_avg
    FROM grades AS g
    INNER JOIN submissions AS sub ON g.submission_id = sub.submission_id
    INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
    WHERE sub.student_id = p_student_id
      AND a.course_id    = p_course_id;

    RETURN COALESCE(v_weighted_avg, 0.00);
END$$

-- ============================================================================
-- PART B: TRIGGERS
-- ============================================================================

-- 1 & 2. Prevent self-referencing prerequisite cycles on `courses`
-- (Implemented as triggers because MySQL 8.0 forbids CHECK constraints from
-- referencing AUTO_INCREMENT columns.)
CREATE TRIGGER trg_courses_prevent_self_prereq_ins
BEFORE INSERT ON courses
FOR EACH ROW
BEGIN
    IF NEW.prerequisite_course_id IS NOT NULL
       AND NEW.course_id > 0
       AND NEW.prerequisite_course_id = NEW.course_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A course cannot be its own prerequisite.';
    END IF;
END$$

CREATE TRIGGER trg_courses_prevent_self_prereq_upd
BEFORE UPDATE ON courses
FOR EACH ROW
BEGIN
    IF NEW.prerequisite_course_id IS NOT NULL
       AND NEW.prerequisite_course_id = NEW.course_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A course cannot be its own prerequisite.';
    END IF;
END$$

-- 3 & 4. Prevent self-mentorship on `instructors`
CREATE TRIGGER trg_instructors_prevent_self_mentor_ins
BEFORE INSERT ON instructors
FOR EACH ROW
BEGIN
    IF NEW.mentor_id IS NOT NULL
       AND NEW.instructor_id > 0
       AND NEW.mentor_id = NEW.instructor_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'An instructor cannot be assigned as their own mentor.';
    END IF;
END$$

CREATE TRIGGER trg_instructors_prevent_self_mentor_upd
BEFORE UPDATE ON instructors
FOR EACH ROW
BEGIN
    IF NEW.mentor_id IS NOT NULL
       AND NEW.mentor_id = NEW.instructor_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'An instructor cannot be assigned as their own mentor.';
    END IF;
END$$

-- 5. Enforce active enrollment & deadline policy before accepting a submission
CREATE TRIGGER trg_submissions_validate_before_insert
BEFORE INSERT ON submissions
FOR EACH ROW
BEGIN
    DECLARE v_course_id  INT;
    DECLARE v_due_date   DATETIME;
    DECLARE v_allow_late BOOLEAN;
    DECLARE v_enrolled   INT DEFAULT 0;

    SELECT course_id, due_date, allow_late_submission
    INTO v_course_id, v_due_date, v_allow_late
    FROM assignments
    WHERE assignment_id = NEW.assignment_id;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE student_id = NEW.student_id
      AND course_id  = v_course_id
      AND enrollment_status IN ('Enrolled', 'Completed');

    IF v_enrolled = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Submission rejected: student is not enrolled in this course.';
    END IF;

    IF NEW.submitted_at > v_due_date THEN
        IF v_allow_late = FALSE THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Submission rejected: deadline passed and late submissions are disallowed.';
        END IF;
        SET NEW.submission_status = 'Late';
    END IF;
END$$

-- 6 & 7. Validate marks <= max_marks and auto-sync letter_grade on `grades`
CREATE TRIGGER trg_grades_validate_before_insert
BEFORE INSERT ON grades
FOR EACH ROW
BEGIN
    DECLARE v_max_marks DECIMAL(6,2);

    SELECT a.max_marks
    INTO v_max_marks
    FROM submissions AS sub
    INNER JOIN assignments AS a ON sub.assignment_id = a.assignment_id
    WHERE sub.submission_id = NEW.submission_id;

    IF NEW.marks_obtained < 0 OR NEW.marks_obtained > v_max_marks THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Grade rejected: marks_obtained exceeds assignment max_marks.';
    END IF;

    SET NEW.letter_grade = fn_calculate_letter_grade(NEW.marks_obtained, v_max_marks);
END$$

CREATE TRIGGER trg_grades_validate_before_update
BEFORE UPDATE ON grades
FOR EACH ROW
BEGIN
    DECLARE v_max_marks DECIMAL(6,2);

    SELECT a.max_marks
    INTO v_max_marks
    FROM submissions AS sub
    INNER JOIN assignments AS a ON sub.assignment_id = a.assignment_id
    WHERE sub.submission_id = NEW.submission_id;

    IF NEW.marks_obtained < 0 OR NEW.marks_obtained > v_max_marks THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Grade update rejected: marks_obtained exceeds assignment max_marks.';
    END IF;

    SET NEW.letter_grade = fn_calculate_letter_grade(NEW.marks_obtained, v_max_marks);
END$$

-- 8. Automatically mark submission as 'Graded' after a grade row is inserted
CREATE TRIGGER trg_grades_after_insert_sync_status
AFTER INSERT ON grades
FOR EACH ROW
BEGIN
    UPDATE submissions
    SET submission_status = 'Graded'
    WHERE submission_id = NEW.submission_id;
END$$

-- 9. Record immutable audit log whenever an existing grade is modified
CREATE TRIGGER trg_grades_after_update_audit
AFTER UPDATE ON grades
FOR EACH ROW
BEGIN
    IF OLD.marks_obtained <> NEW.marks_obtained
       OR OLD.letter_grade <> NEW.letter_grade THEN
        INSERT INTO grade_audit_log (
            grade_id,
            submission_id,
            old_marks,
            new_marks,
            old_letter_grade,
            new_letter_grade,
            changed_by
        ) VALUES (
            NEW.grade_id,
            NEW.submission_id,
            OLD.marks_obtained,
            NEW.marks_obtained,
            OLD.letter_grade,
            NEW.letter_grade,
            NEW.graded_by
        );
    END IF;
END$$

DELIMITER ;

-- ----------------------------------------------------------------------------
-- Test UDFs cleanly against seeded data (read-only SELECT)
-- ----------------------------------------------------------------------------
SELECT
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name)         AS student_name,
    c.course_code,
    fn_student_course_average(s.student_id, c.course_id) AS weighted_pct,
    fn_calculate_letter_grade(
        fn_student_course_average(s.student_id, c.course_id),
        100.00
    )                                              AS course_letter_grade,
    fn_get_grade_points(
        fn_calculate_letter_grade(
            fn_student_course_average(s.student_id, c.course_id),
            100.00
        )
    )                                              AS gpa_points
FROM enrollments AS e
INNER JOIN students AS s ON e.student_id = s.student_id
INNER JOIN courses AS c  ON e.course_id = c.course_id
WHERE s.student_id IN (1, 2, 8)
  AND e.enrollment_status IN ('Enrolled', 'Completed')
ORDER BY s.student_number ASC, c.course_code ASC;
