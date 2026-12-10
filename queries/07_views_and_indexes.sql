-- ============================================================================
-- File:        queries/07_views_and_indexes.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Defines reusable reporting Views, purposeful single-column and
--              composite Indexes, and EXPLAIN execution plan comparisons for
--              query optimization.
-- Note:        In MySQL 8.0+, `CREATE INDEX` does not support `IF NOT EXISTS`.
--              Run index creation statements once on a fresh schema.
-- ============================================================================

USE student_grading_system;

-- ============================================================================
-- PART A: REUSABLE VIEWS
-- Practical Purpose: Encapsulate complex multi-table joins and weighted grade
-- calculations behind clean virtual tables for BI tools and application code.
-- ============================================================================

-- 1. View: Comprehensive Gradebook (Student x Course x Assignment x Grade)
CREATE OR REPLACE VIEW vw_course_gradebook AS
SELECT
    d.department_code,
    c.course_id,
    c.course_code,
    c.course_title,
    c.semester,
    c.academic_year,
    s.student_id,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name)            AS student_name,
    a.assignment_id,
    a.title                                           AS assignment_title,
    a.assignment_type,
    a.max_marks,
    a.weight_percentage,
    a.due_date,
    sub.submission_id,
    sub.submitted_at,
    sub.submission_status,
    CASE
        WHEN sub.submitted_at > a.due_date THEN 'Late'
        ELSE 'On Time'
    END                                               AS timeliness,
    g.grade_id,
    g.marks_obtained,
    ROUND((g.marks_obtained / a.max_marks) * 100, 2)  AS score_percentage,
    g.letter_grade,
    CONCAT(i.first_name, ' ', i.last_name)            AS instructor_name,
    g.graded_at
FROM grades AS g
INNER JOIN submissions AS sub ON g.submission_id = sub.submission_id
INNER JOIN assignments AS a   ON sub.assignment_id = a.assignment_id
INNER JOIN courses AS c       ON a.course_id = c.course_id
INNER JOIN departments AS d   ON c.department_id = d.department_id
INNER JOIN students AS s      ON sub.student_id = s.student_id
INNER JOIN instructors AS i   ON g.graded_by = i.instructor_id;

-- 2. View: Student Academic Summary (Aggregated KPIs per Student)
CREATE OR REPLACE VIEW vw_student_academic_summary AS
SELECT
    s.student_id,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name)                       AS student_name,
    d.department_code,
    d.department_name,
    s.enrollment_year,
    s.academic_status,
    COUNT(DISTINCT e.course_id)                                  AS active_or_completed_courses,
    COUNT(DISTINCT sub.submission_id)                            AS total_submissions,
    COUNT(DISTINCT g.grade_id)                                   AS graded_submissions,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2)        AS overall_avg_percentage,
    ROUND(
        SUM((g.marks_obtained / a.max_marks) * a.weight_percentage)
        / NULLIF(SUM(CASE WHEN g.grade_id IS NOT NULL THEN a.weight_percentage ELSE 0 END), 0),
        2
    )                                                            AS weighted_avg_percentage
FROM students AS s
INNER JOIN departments AS d   ON s.department_id = d.department_id
LEFT JOIN enrollments AS e    ON s.student_id = e.student_id
                             AND e.enrollment_status IN ('Enrolled', 'Completed')
LEFT JOIN submissions AS sub  ON s.student_id = sub.student_id
LEFT JOIN grades AS g         ON sub.submission_id = g.submission_id
LEFT JOIN assignments AS a    ON sub.assignment_id = a.assignment_id
GROUP BY
    s.student_id,
    s.student_number,
    s.first_name,
    s.last_name,
    d.department_code,
    d.department_name,
    s.enrollment_year,
    s.academic_status;

-- 3. View: Pending & Missing Assignment Submissions (Actionable Alert View)
CREATE OR REPLACE VIEW vw_pending_submissions AS
SELECT
    s.student_id,
    s.student_number,
    CONCAT(s.first_name, ' ', s.last_name) AS student_name,
    s.email                                AS student_email,
    c.course_id,
    c.course_code,
    c.course_title,
    a.assignment_id,
    a.title                                AS assignment_title,
    a.assignment_type,
    a.due_date,
    a.allow_late_submission,
    CASE
        WHEN sub.submission_id IS NULL AND a.due_date < CURRENT_TIMESTAMP
            THEN 'Not Submitted (Overdue)'
        WHEN sub.submission_id IS NULL
            THEN 'Not Submitted (Upcoming)'
        WHEN g.grade_id IS NULL
            THEN CONCAT('Submitted - ', sub.submission_status)
    END AS pending_reason
FROM enrollments AS e
INNER JOIN students AS s      ON e.student_id = s.student_id
INNER JOIN courses AS c       ON e.course_id = c.course_id
INNER JOIN assignments AS a   ON c.course_id = a.course_id
LEFT JOIN submissions AS sub  ON a.assignment_id = sub.assignment_id
                             AND s.student_id = sub.student_id
LEFT JOIN grades AS g         ON sub.submission_id = g.submission_id
WHERE e.enrollment_status = 'Enrolled'
  AND (sub.submission_id IS NULL OR g.grade_id IS NULL);

-- 4. View: Instructor Workload & Grading Summary
CREATE OR REPLACE VIEW vw_instructor_workload AS
SELECT
    i.instructor_id,
    i.employee_code,
    CONCAT(i.first_name, ' ', i.last_name)                AS instructor_name,
    i.title,
    d.department_code,
    COUNT(DISTINCT c.course_id)                           AS assigned_courses,
    COUNT(DISTINCT e.enrollment_id)                       AS enrolled_students,
    COUNT(DISTINCT a.assignment_id)                       AS total_assignments,
    COUNT(DISTINCT sub.submission_id)                     AS received_submissions,
    COUNT(DISTINCT g.grade_id)                            AS graded_submissions,
    (COUNT(DISTINCT sub.submission_id) - COUNT(DISTINCT g.grade_id)) AS ungraded_backlog,
    ROUND(AVG((g.marks_obtained / a.max_marks) * 100), 2) AS avg_course_score_pct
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
    d.department_code;

-- Verify views by querying a sample from vw_student_academic_summary
SELECT *
FROM vw_student_academic_summary
ORDER BY weighted_avg_percentage DESC
LIMIT 10;

-- ============================================================================
-- PART B: INDEX CREATION & COMPOSITE INDEXES
-- Note: MySQL automatically indexes PRIMARY KEY, UNIQUE, and FOREIGN KEY
-- columns. Below we add targeted composite and filter indexes for common
-- analytical predicates without duplicating single-column FK indexes.
-- ============================================================================

-- 1. Composite index for filtering students by academic status and cohort year
CREATE INDEX idx_students_status_year
    ON students (academic_status, enrollment_year);

-- 2. Composite index for active course listings by semester, year, and department
CREATE INDEX idx_courses_term_dept
    ON courses (academic_year, semester, department_id);

-- 3. Composite covering index for enrollment roster & capacity checks
-- (Enables index-only scans when checking enrolled students per course)
CREATE INDEX idx_enrollments_course_status_student
    ON enrollments (course_id, enrollment_status, student_id);

-- 4. Composite index for assignment deadline dashboards per course
CREATE INDEX idx_assignments_course_due
    ON assignments (course_id, due_date);

-- 5. Composite index for instructor grading queues by submission status and timestamp
CREATE INDEX idx_submissions_status_submitted
    ON submissions (submission_status, submitted_at);

-- 6. Composite index for instructor grading history and time-series audits
CREATE INDEX idx_grades_grader_date
    ON grades (graded_by, graded_at);

-- 7. Range index on marks_obtained for score distribution & threshold filters
CREATE INDEX idx_grades_marks_obtained
    ON grades (marks_obtained);

-- Inspect indexes created on key tables
SHOW INDEX FROM enrollments;
SHOW INDEX FROM assignments;
SHOW INDEX FROM submissions;

-- ============================================================================
-- PART C: EXPLAIN QUERY ANALYSIS & OPTIMIZATION TECHNIQUES
-- ============================================================================

-- Optimization 1: SARGable Date Range vs Non-SARGable Function Call
-- BAD (Non-SARGable): Wrapping `due_date` in YEAR()/MONTH() prevents index range scan.
EXPLAIN
SELECT assignment_id, course_id, title, due_date
FROM assignments
WHERE YEAR(due_date) = 2026 AND MONTH(due_date) = 10;

-- GOOD (SARGable): Half-open datetime range allows MySQL to use index range scan.
EXPLAIN
SELECT assignment_id, course_id, title, due_date
FROM assignments
WHERE due_date >= '2026-10-01 00:00:00'
  AND due_date <  '2026-11-01 00:00:00';

-- Optimization 2: Covering Index Scan on `enrollments`
-- Notice `Extra: Using index` because all referenced columns exist inside
-- `idx_enrollments_course_status_student`.
EXPLAIN
SELECT course_id, COUNT(student_id) AS active_count
FROM enrollments
WHERE course_id = 1
  AND enrollment_status = 'Enrolled'
GROUP BY course_id;

-- Optimization 3: Queue Lookup via Composite Index on `submissions`
EXPLAIN
SELECT submission_id, assignment_id, student_id, submitted_at
FROM submissions
WHERE submission_status IN ('Submitted', 'Pending Review', 'Late')
ORDER BY submitted_at ASC;

-- Note: On MySQL 8.0.18+, prepend `EXPLAIN ANALYZE` to inspect actual runtime
-- row counts and execution cost timings alongside estimated query plans.
