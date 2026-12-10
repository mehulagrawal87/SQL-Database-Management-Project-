# Database Design & Architecture Guide

## 1. Architectural Overview

The **`student_grading_system`** database is designed in **MySQL 8.0+ (InnoDB)** using `utf8mb4` / `utf8mb4_unicode_ci` to support an academic assignment lifecycle from course catalog management and student enrollment through deliverable submission, grading, and executive analytics.

### Key Design Principles
1. **Surrogate Primary Keys + Natural Unique Keys**: Every table uses an `INT AUTO_INCREMENT` surrogate primary key for compact InnoDB clustered/secondary B+Tree indexes, paired with `UNIQUE` constraints on business identifiers (`student_number`, `employee_code`, `course_code`, `department_code`, `email`).
2. **Enforced Integrity at the Database Layer**: `NOT NULL`, `UNIQUE`, `FOREIGN KEY`, and MySQL 8.0.16+ `CHECK` constraints protect data quality even outside application code. Business rules that span tables (`marks_obtained <= max_marks`, active enrollment before submission) are enforced via triggers and ACID stored procedures.
3. **Zero Circular Foreign Keys**: Table definitions follow a strict dependency DAG (`departments` → `instructors` / `students` → `courses` → `enrollments` / `assignments` → `submissions` → `grades`) so schema creation and seed loading execute cleanly without circular dependency workarounds.

---

## 2. Data Dictionary

### 2.1 `departments`
Stores university academic departments.

| Column | Type | Constraints | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `department_id` | `INT` | `PK`, `AUTO_INCREMENT` | — | Surrogate primary key |
| `department_code` | `VARCHAR(10)` | `NOT NULL`, `UNIQUE` | — | Short code (`CS`, `DS`, `MATH`, `SE`, `BUS`) |
| `department_name` | `VARCHAR(100)` | `NOT NULL`, `UNIQUE` | — | Full official department name |
| `building` | `VARCHAR(100)` | `NOT NULL` | — | Primary campus building |
| `office_email` | `VARCHAR(150)` | `NOT NULL`, `UNIQUE` | — | Administrative contact email |
| `established_year` | `SMALLINT` | `NOT NULL`, `CHECK (1900..2100)` | — | Year department was founded |
| `created_at` / `updated_at` | `TIMESTAMP` | `NOT NULL` | `CURRENT_TIMESTAMP` | Row audit timestamps |

### 2.2 `instructors`
Stores faculty members and self-referencing mentorship links.

| Column | Type | Constraints | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `instructor_id` | `INT` | `PK`, `AUTO_INCREMENT` | — | Surrogate primary key |
| `employee_code` | `VARCHAR(20)` | `NOT NULL`, `UNIQUE` | — | Faculty HR identifier (`INS-1001`) |
| `first_name`, `last_name` | `VARCHAR(50)` | `NOT NULL` | — | Instructor legal name |
| `email` | `VARCHAR(150)` | `NOT NULL`, `UNIQUE` | — | University email |
| `phone` | `VARCHAR(20)` | `NULL` | `NULL` | Optional office phone |
| `department_id` | `INT` | `NOT NULL`, `FK -> departments` | — | Home department (`ON DELETE RESTRICT`) |
| `mentor_id` | `INT` | `NULL`, `FK -> instructors` | `NULL` | Optional senior mentor (`ON DELETE SET NULL`) |
| `title` | `ENUM(...)` | `NOT NULL` | `'Lecturer'` | Academic rank |
| `hire_date` | `DATE` | `NOT NULL` | — | Employment start date |
| `is_active` | `BOOLEAN` | `NOT NULL` | `TRUE` | Active teaching flag |

### 2.3 `students`
Stores enrolled, graduated, and on-leave student profiles.

| Column | Type | Constraints | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `student_id` | `INT` | `PK`, `AUTO_INCREMENT` | — | Surrogate primary key |
| `student_number` | `VARCHAR(20)` | `NOT NULL`, `UNIQUE` | — | Institutional ID (`STU-2024-001`) |
| `first_name`, `last_name` | `VARCHAR(50)` | `NOT NULL` | — | Student legal name |
| `email` | `VARCHAR(150)` | `NOT NULL`, `UNIQUE` | — | Student email |
| `date_of_birth` | `DATE` | `NOT NULL`, `CHECK >= '1950-01-01'` | — | Birth date |
| `gender` | `ENUM(...)` | `NOT NULL` | `'Prefer Not to Say'` | Demographic attribute |
| `department_id` | `INT` | `NOT NULL`, `FK -> departments` | — | Major academic department |
| `enrollment_year` | `YEAR` | `NOT NULL`, `CHECK (2000..2099)` | — | Cohort entry year |
| `academic_status` | `ENUM(...)` | `NOT NULL` | `'Active'` | `'Active'`, `'On Leave'`, `'Graduated'`, `'Suspended'` |

### 2.4 `courses`
Stores course offerings, faculty assignments, and prerequisite references.

| Column | Type | Constraints | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `course_id` | `INT` | `PK`, `AUTO_INCREMENT` | — | Surrogate primary key |
| `course_code` | `VARCHAR(15)` | `NOT NULL`, `UNIQUE` | — | Catalog identifier (`CS301`) |
| `course_title` | `VARCHAR(150)` | `NOT NULL` | — | Course title |
| `description` | `TEXT` | `NULL` | `NULL` | Syllabus overview |
| `credits` | `TINYINT UNSIGNED` | `NOT NULL`, `CHECK (1..6)` | — | Academic credit hours |
| `department_id` | `INT` | `NOT NULL`, `FK -> departments` | — | Offering department |
| `instructor_id` | `INT` | `NOT NULL`, `FK -> instructors` | — | Assigned instructor |
| `prerequisite_course_id` | `INT` | `NULL`, `FK -> courses` | `NULL` | Direct prerequisite course |
| `semester` | `ENUM(...)` | `NOT NULL` | — | `'Spring'`, `'Summer'`, `'Fall'` |
| `academic_year` | `YEAR` | `NOT NULL`, `CHECK (2000..2099)` | — | Offering year |
| `max_capacity` | `SMALLINT UNSIGNED` | `NOT NULL`, `CHECK (5..500)` | `60` | Maximum seat limit |
| `is_active` | `BOOLEAN` | `NOT NULL` | `TRUE` | Open for enrollment flag |

### 2.5 `enrollments`
Junction table resolving the `M:N` relationship between `students` and `courses`.

| Column | Type | Constraints | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `enrollment_id` | `INT` | `PK`, `AUTO_INCREMENT` | — | Surrogate primary key |
| `student_id` | `INT` | `NOT NULL`, `FK -> students`, `UQ(student_id, course_id)` | — | Enrolled student |
| `course_id` | `INT` | `NOT NULL`, `FK -> courses`, `UQ(student_id, course_id)` | — | Target course |
| `enrolled_at` | `DATETIME` | `NOT NULL` | `CURRENT_TIMESTAMP` | Registration timestamp |
| `enrollment_status` | `ENUM(...)` | `NOT NULL` | `'Enrolled'` | `'Enrolled'`, `'Completed'`, `'Dropped'`, `'Withdrawn'` |

### 2.6 `assignments`
Defines graded coursework items per course.

| Column | Type | Constraints | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `assignment_id` | `INT` | `PK`, `AUTO_INCREMENT` | — | Surrogate primary key |
| `course_id` | `INT` | `NOT NULL`, `FK -> courses`, `UQ(course_id, title)` | — | Parent course |
| `title` | `VARCHAR(150)` | `NOT NULL` | — | Assignment name |
| `description` | `TEXT` | `NULL` | `NULL` | Instructions/rubric |
| `assignment_type` | `ENUM(...)` | `NOT NULL` | `'Homework'` | `'Homework'`, `'Lab'`, `'Quiz'`, `'Project'`, `'Midterm'`, `'Final Exam'` |
| `max_marks` | `DECIMAL(6,2)` | `NOT NULL`, `CHECK (>0 and <=1000)` | `100.00` | Maximum achievable points |
| `weight_percentage` | `DECIMAL(5,2)` | `NOT NULL`, `CHECK (>0 and <=100)` | `10.00` | Weight in course score |
| `assigned_date` | `DATETIME` | `NOT NULL` | `CURRENT_TIMESTAMP` | Release timestamp |
| `due_date` | `DATETIME` | `NOT NULL`, `CHECK (>= assigned_date)` | — | Submission deadline |
| `allow_late_submission` | `BOOLEAN` | `NOT NULL` | `TRUE` | Late submission toggle |

### 2.7 `submissions`
Tracks student deliverables against course assignments.

| Column | Type | Constraints | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `submission_id` | `INT` | `PK`, `AUTO_INCREMENT` | — | Surrogate primary key |
| `assignment_id` | `INT` | `NOT NULL`, `FK -> assignments`, `UQ(assignment_id, student_id)` | — | Target assignment |
| `student_id` | `INT` | `NOT NULL`, `FK -> students`, `UQ(assignment_id, student_id)` | — | Submitting student |
| `submitted_at` | `DATETIME` | `NOT NULL` | `CURRENT_TIMESTAMP` | Delivery timestamp |
| `submission_url` | `VARCHAR(255)` | `NULL` | `NULL` | Repository/artifact URL |
| `submission_notes` | `TEXT` | `NULL` | `NULL` | Optional student notes |
| `submission_status` | `ENUM(...)` | `NOT NULL` | `'Submitted'` | `'Submitted'`, `'Late'`, `'Pending Review'`, `'Graded'` |
| `attempt_number` | `TINYINT UNSIGNED` | `NOT NULL`, `CHECK (>=1)` | `1` | Revision counter |

### 2.8 `grades`
Stores faculty evaluation scores linked `1:1` (optional) with `submissions`.

| Column | Type | Constraints | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `grade_id` | `INT` | `PK`, `AUTO_INCREMENT` | — | Surrogate primary key |
| `submission_id` | `INT` | `NOT NULL`, `UNIQUE`, `FK -> submissions` | — | Graded submission |
| `graded_by` | `INT` | `NOT NULL`, `FK -> instructors` | — | Evaluating instructor |
| `marks_obtained` | `DECIMAL(6,2)` | `NOT NULL`, `CHECK >= 0` | — | Points awarded |
| `letter_grade` | `CHAR(2)` | `NOT NULL`, `CHECK IN ('A+'..'F')` | — | Standardized grade tier |
| `feedback` | `TEXT` | `NULL` | `NULL` | Instructor comments |
| `graded_at` | `DATETIME` | `NOT NULL` | `CURRENT_TIMESTAMP` | Evaluation timestamp |

---

## 3. Normalization Through Third Normal Form (3NF)

1. **First Normal Form (1NF)**:
   - Every column holds atomic values (no comma-separated course lists in `students`, no multi-value assignment arrays in `courses`).
   - Every table has an explicit primary key and fixed column structure.
2. **Second Normal Form (2NF)**:
   - Every non-key attribute depends on the entire primary key. For composite natural keys such as `(student_id, course_id)` in `enrollments` or `(assignment_id, student_id)` in `submissions`, student metadata (`email`, `first_name`) remains in `students` and course metadata (`course_title`, `credits`) remains in `courses`, eliminating partial dependencies.
3. **Third Normal Form (3NF)**:
   - All transitive dependencies are eliminated:
     - `students` stores `department_id` rather than duplicating `department_name` or `building`.
     - `courses` stores `instructor_id` rather than duplicating `instructor_email` or `title`.
     - `enrollments` intentionally avoids storing derived `final_percentage`; instead, views and UDFs (`vw_student_academic_summary`, `fn_student_course_average`) compute live weighted averages directly from `grades` and `assignments`, preventing stale aggregate drift.
     - Note on `grades.letter_grade`: Stored alongside `marks_obtained` for rapid transcript lookup and historical auditability (in case grading scales change across semesters), and kept synchronized automatically by `BEFORE INSERT` / `BEFORE UPDATE` triggers using `fn_calculate_letter_grade`.

---

## 4. Indexing & Optimization Strategy

Because InnoDB automatically creates indexes for every `PRIMARY KEY`, `UNIQUE`, and `FOREIGN KEY`, secondary indexes in [07_views_and_indexes.sql](../queries/07_views_and_indexes.sql) focus strictly on multi-column query predicates and covering scans:

- `idx_enrollments_course_status_student (course_id, enrollment_status, student_id)`: Satisfies course roster counts and active enrollment checks entirely from the index leaf pages (`Extra: Using index`).
- `idx_assignments_course_due (course_id, due_date)`: Accelerates deadline range filters (`due_date >= ... AND due_date < ...`) per course.
- `idx_submissions_status_submitted (submission_status, submitted_at)`: Optimizes instructor ungraded queue lookups ordered chronologically.
- `idx_grades_grader_date (graded_by, graded_at)`: Supports faculty turnaround and audit reports.
- `idx_students_status_year (academic_status, enrollment_year)` & `idx_courses_term_dept (academic_year, semester, department_id)`: Speed up cohort and semester catalog filtering.

---

## 5. PostgreSQL 14+ Compatibility Notes (pgAdmin 4)

The executable `.sql` files in this repository target **MySQL 8.0+**. If porting this schema to **PostgreSQL 14+** (e.g., for execution in **pgAdmin 4**), apply the following syntactic mappings:

| Feature | MySQL 8.0+ (This Project) | PostgreSQL 14+ Equivalent |
| :--- | :--- | :--- |
| Database Selection | `USE student_grading_system;` | Connect directly (`\c student_grading_system` in `psql` or pgAdmin query tool) |
| Surrogate Auto-ID | `INT AUTO_INCREMENT PRIMARY KEY` | `INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY` (or `SERIAL`) |
| `YEAR` Data Type | `YEAR` | `SMALLINT CHECK (col BETWEEN 2000 AND 2099)` |
| `TINYINT UNSIGNED` | `TINYINT UNSIGNED` | `SMALLINT CHECK (col >= 0)` (PostgreSQL has no unsigned types) |
| Inline `ENUM` | `ENUM('Active', 'On Leave', ...)` | `CREATE TYPE ... AS ENUM (...)` or `VARCHAR(20) CHECK (col IN (...))` |
| Auto `updated_at` | `ON UPDATE CURRENT_TIMESTAMP` | `BEFORE UPDATE` trigger calling a PL/pgSQL timestamp function |
| Full Outer Join | Emulated via `LEFT JOIN ... UNION RIGHT JOIN` | Native `FULL OUTER JOIN` supported directly |
| Idempotent Index | `CREATE INDEX idx_name ON tbl(cols);` | `CREATE INDEX IF NOT EXISTS idx_name ON tbl(cols);` |
| Stored Procedures/UDFs | `DELIMITER $$ ... END$$` | `CREATE FUNCTION` / `CREATE PROCEDURE` with `LANGUAGE plpgsql AS $$ ... $$;` |
| Date Differences | `DATEDIFF(d1, d2)`, `TIMESTAMPDIFF(HOUR, ...)` | `(d1 - d2)` or `EXTRACT(EPOCH FROM (t1 - t2)) / 3600` |
| Character Concatenation | `CONCAT(a, ' ', b)` | `CONCAT(a, ' ', b)` or `a \|\| ' ' \|\| b` (note `\|\|` propagates `NULL`) |
