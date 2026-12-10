-- ============================================================================
-- File:        database/02_create_tables.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+ (CHECK constraints enforced in MySQL 8.0.16+)
-- Description: Defines all 8 normalized (3NF) core relational tables with
--              primary keys, foreign keys, unique keys, NOT NULL, CHECK
--              constraints, default values, and InnoDB engine configuration.
-- ============================================================================

USE student_grading_system;

-- Drop tables in reverse dependency order for clean idempotent re-runs
SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS grades;
DROP TABLE IF EXISTS submissions;
DROP TABLE IF EXISTS assignments;
DROP TABLE IF EXISTS enrollments;
DROP TABLE IF EXISTS courses;
DROP TABLE IF EXISTS students;
DROP TABLE IF EXISTS instructors;
DROP TABLE IF EXISTS departments;
SET FOREIGN_KEY_CHECKS = 1;

-- ----------------------------------------------------------------------------
-- 1. DEPARTMENTS
-- Academic departments that house students, instructors, and courses.
-- ----------------------------------------------------------------------------
CREATE TABLE departments (
    department_id    INT           AUTO_INCREMENT PRIMARY KEY,
    department_code  VARCHAR(10)   NOT NULL,
    department_name  VARCHAR(100)  NOT NULL,
    building         VARCHAR(100)  NOT NULL,
    office_email     VARCHAR(150)  NOT NULL,
    established_year SMALLINT      NOT NULL,
    created_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT uq_departments_code  UNIQUE (department_code),
    CONSTRAINT uq_departments_name  UNIQUE (department_name),
    CONSTRAINT uq_departments_email UNIQUE (office_email),
    CONSTRAINT chk_departments_year CHECK (established_year BETWEEN 1900 AND 2100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 2. INSTRUCTORS
-- Faculty members who teach courses, mentor junior faculty, and grade work.
-- Includes self-referencing `mentor_id` for hierarchical faculty mentorship.
-- ----------------------------------------------------------------------------
CREATE TABLE instructors (
    instructor_id    INT           AUTO_INCREMENT PRIMARY KEY,
    employee_code    VARCHAR(20)   NOT NULL,
    first_name       VARCHAR(50)   NOT NULL,
    last_name        VARCHAR(50)   NOT NULL,
    email            VARCHAR(150)  NOT NULL,
    phone            VARCHAR(20)   NULL,
    department_id    INT           NOT NULL,
    mentor_id        INT           NULL,
    title            ENUM('Professor', 'Associate Professor', 'Assistant Professor', 'Lecturer')
                                   NOT NULL DEFAULT 'Lecturer',
    hire_date        DATE          NOT NULL,
    is_active        BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT uq_instructors_code  UNIQUE (employee_code),
    CONSTRAINT uq_instructors_email UNIQUE (email),
    CONSTRAINT fk_instructors_department
        FOREIGN KEY (department_id) REFERENCES departments (department_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_instructors_mentor
        FOREIGN KEY (mentor_id) REFERENCES instructors (instructor_id)
        ON DELETE SET NULL
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 3. STUDENTS
-- Enrolled learners assigned to a primary academic department.
-- ----------------------------------------------------------------------------
CREATE TABLE students (
    student_id       INT           AUTO_INCREMENT PRIMARY KEY,
    student_number   VARCHAR(20)   NOT NULL,
    first_name       VARCHAR(50)   NOT NULL,
    last_name        VARCHAR(50)   NOT NULL,
    email            VARCHAR(150)  NOT NULL,
    date_of_birth    DATE          NOT NULL,
    gender           ENUM('Female', 'Male', 'Non-Binary', 'Prefer Not to Say')
                                   NOT NULL DEFAULT 'Prefer Not to Say',
    department_id    INT           NOT NULL,
    enrollment_year  YEAR          NOT NULL,
    academic_status  ENUM('Active', 'On Leave', 'Graduated', 'Suspended')
                                   NOT NULL DEFAULT 'Active',
    created_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at       TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT uq_students_number UNIQUE (student_number),
    CONSTRAINT uq_students_email  UNIQUE (email),
    CONSTRAINT fk_students_department
        FOREIGN KEY (department_id) REFERENCES departments (department_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_students_dob
        CHECK (date_of_birth >= '1950-01-01'),
    CONSTRAINT chk_students_enrollment_year
        CHECK (enrollment_year BETWEEN 2000 AND 2099)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 4. COURSES
-- Academic courses offered by departments and taught by instructors.
-- Includes self-referencing `prerequisite_course_id` for curriculum trees.
-- ----------------------------------------------------------------------------
CREATE TABLE courses (
    course_id              INT               AUTO_INCREMENT PRIMARY KEY,
    course_code            VARCHAR(15)       NOT NULL,
    course_title           VARCHAR(150)      NOT NULL,
    description            TEXT              NULL,
    credits                TINYINT UNSIGNED  NOT NULL,
    department_id          INT               NOT NULL,
    instructor_id          INT               NOT NULL,
    prerequisite_course_id INT               NULL,
    semester               ENUM('Spring', 'Summer', 'Fall') NOT NULL,
    academic_year          YEAR              NOT NULL,
    max_capacity           SMALLINT UNSIGNED NOT NULL DEFAULT 60,
    is_active              BOOLEAN           NOT NULL DEFAULT TRUE,
    created_at             TIMESTAMP         NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at             TIMESTAMP         NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT uq_courses_code UNIQUE (course_code),
    CONSTRAINT fk_courses_department
        FOREIGN KEY (department_id) REFERENCES departments (department_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_courses_instructor
        FOREIGN KEY (instructor_id) REFERENCES instructors (instructor_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT fk_courses_prerequisite
        FOREIGN KEY (prerequisite_course_id) REFERENCES courses (course_id)
        ON DELETE SET NULL
        ON UPDATE CASCADE,
    CONSTRAINT chk_courses_credits
        CHECK (credits BETWEEN 1 AND 6),
    CONSTRAINT chk_courses_capacity
        CHECK (max_capacity BETWEEN 5 AND 500),
    CONSTRAINT chk_courses_year
        CHECK (academic_year BETWEEN 2000 AND 2099)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 5. ENROLLMENTS
-- Associative (junction) table resolving the M:N relationship between
-- Students and Courses, tracking enrollment lifecycle status.
-- ----------------------------------------------------------------------------
CREATE TABLE enrollments (
    enrollment_id     INT       AUTO_INCREMENT PRIMARY KEY,
    student_id        INT       NOT NULL,
    course_id         INT       NOT NULL,
    enrolled_at       DATETIME  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    enrollment_status ENUM('Enrolled', 'Completed', 'Dropped', 'Withdrawn')
                                NOT NULL DEFAULT 'Enrolled',
    created_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT uq_enrollments_student_course UNIQUE (student_id, course_id),
    CONSTRAINT fk_enrollments_student
        FOREIGN KEY (student_id) REFERENCES students (student_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_enrollments_course
        FOREIGN KEY (course_id) REFERENCES courses (course_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 6. ASSIGNMENTS
-- Graded coursework items belonging to a specific course.
-- ----------------------------------------------------------------------------
CREATE TABLE assignments (
    assignment_id         INT          AUTO_INCREMENT PRIMARY KEY,
    course_id             INT          NOT NULL,
    title                 VARCHAR(150) NOT NULL,
    description           TEXT         NULL,
    assignment_type       ENUM('Homework', 'Lab', 'Quiz', 'Project', 'Midterm', 'Final Exam')
                                       NOT NULL DEFAULT 'Homework',
    max_marks             DECIMAL(6,2) NOT NULL DEFAULT 100.00,
    weight_percentage     DECIMAL(5,2) NOT NULL DEFAULT 10.00,
    assigned_date         DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    due_date              DATETIME     NOT NULL,
    allow_late_submission BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at            TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at            TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT uq_assignments_course_title UNIQUE (course_id, title),
    CONSTRAINT fk_assignments_course
        FOREIGN KEY (course_id) REFERENCES courses (course_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT chk_assignments_max_marks
        CHECK (max_marks > 0 AND max_marks <= 1000.00),
    CONSTRAINT chk_assignments_weight
        CHECK (weight_percentage > 0 AND weight_percentage <= 100.00),
    CONSTRAINT chk_assignments_dates
        CHECK (due_date >= assigned_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 7. SUBMISSIONS
-- Student deliverables submitted against a course assignment.
-- Unique constraint (assignment_id, student_id) enforces one active submission
-- record per student per assignment while tracking revision attempts.
-- ----------------------------------------------------------------------------
CREATE TABLE submissions (
    submission_id     INT              AUTO_INCREMENT PRIMARY KEY,
    assignment_id     INT              NOT NULL,
    student_id        INT              NOT NULL,
    submitted_at      DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP,
    submission_url    VARCHAR(255)     NULL,
    submission_notes  TEXT             NULL,
    submission_status ENUM('Submitted', 'Late', 'Pending Review', 'Graded')
                                       NOT NULL DEFAULT 'Submitted',
    attempt_number    TINYINT UNSIGNED NOT NULL DEFAULT 1,
    created_at        TIMESTAMP        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMP        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT uq_submissions_assignment_student UNIQUE (assignment_id, student_id),
    CONSTRAINT fk_submissions_assignment
        FOREIGN KEY (assignment_id) REFERENCES assignments (assignment_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_submissions_student
        FOREIGN KEY (student_id) REFERENCES students (student_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT chk_submissions_attempt
        CHECK (attempt_number >= 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ----------------------------------------------------------------------------
-- 8. GRADES
-- Evaluation records linked 1:1 (via UNIQUE submission_id) to Submissions.
-- ----------------------------------------------------------------------------
CREATE TABLE grades (
    grade_id       INT          AUTO_INCREMENT PRIMARY KEY,
    submission_id  INT          NOT NULL,
    graded_by      INT          NOT NULL,
    marks_obtained DECIMAL(6,2) NOT NULL,
    letter_grade   CHAR(2)      NOT NULL,
    feedback       TEXT         NULL,
    graded_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT uq_grades_submission UNIQUE (submission_id),
    CONSTRAINT fk_grades_submission
        FOREIGN KEY (submission_id) REFERENCES submissions (submission_id)
        ON DELETE CASCADE
        ON UPDATE CASCADE,
    CONSTRAINT fk_grades_instructor
        FOREIGN KEY (graded_by) REFERENCES instructors (instructor_id)
        ON DELETE RESTRICT
        ON UPDATE CASCADE,
    CONSTRAINT chk_grades_marks_non_negative
        CHECK (marks_obtained >= 0.00),
    CONSTRAINT chk_grades_letter_valid
        CHECK (letter_grade IN ('A+', 'A', 'A-', 'B+', 'B', 'B-', 'C+', 'C', 'C-', 'D', 'F'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Verify all 8 tables exist
SHOW TABLES;
