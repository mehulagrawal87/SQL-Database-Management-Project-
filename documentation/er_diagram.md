# Entity-Relationship Diagram — Student Assignment & Grading Management Database

This document models the relational schema for **`student_grading_system`** (MySQL 8.0+ / InnoDB), including entity attributes, key designations, cardinalities, and hierarchical self-referencing relationships.

---

## 1. Core Relational ER Diagram (Mermaid)

```mermaid
erDiagram
    DEPARTMENTS ||--o{ INSTRUCTORS : "employs"
    DEPARTMENTS ||--o{ STUDENTS    : "enrolls"
    DEPARTMENTS ||--o{ COURSES     : "offers"
    INSTRUCTORS ||--o{ INSTRUCTORS : "mentors"
    INSTRUCTORS ||--o{ COURSES     : "teaches"
    INSTRUCTORS ||--o{ GRADES      : "evaluates"
    COURSES     ||--o{ COURSES     : "prerequisite_for"
    STUDENTS    ||--o{ ENROLLMENTS : "registers_in"
    COURSES     ||--o{ ENROLLMENTS : "contains"
    COURSES     ||--o{ ASSIGNMENTS : "defines"
    ASSIGNMENTS ||--o{ SUBMISSIONS : "receives"
    STUDENTS    ||--o{ SUBMISSIONS : "submits"
    SUBMISSIONS ||--o| GRADES      : "is_graded_as"

    DEPARTMENTS {
        int department_id PK
        varchar department_code UK
        varchar department_name UK
        varchar building
        varchar office_email UK
        smallint established_year
        timestamp created_at
        timestamp updated_at
    }

    INSTRUCTORS {
        int instructor_id PK
        varchar employee_code UK
        varchar first_name
        varchar last_name
        varchar email UK
        varchar phone
        int department_id FK
        int mentor_id FK
        enum title
        date hire_date
        boolean is_active
        timestamp created_at
        timestamp updated_at
    }

    STUDENTS {
        int student_id PK
        varchar student_number UK
        varchar first_name
        varchar last_name
        varchar email UK
        date date_of_birth
        enum gender
        int department_id FK
        year enrollment_year
        enum academic_status
        timestamp created_at
        timestamp updated_at
    }

    COURSES {
        int course_id PK
        varchar course_code UK
        varchar course_title
        text description
        tinyint credits
        int department_id FK
        int instructor_id FK
        int prerequisite_course_id FK
        enum semester
        year academic_year
        smallint max_capacity
        boolean is_active
        timestamp created_at
        timestamp updated_at
    }

    ENROLLMENTS {
        int enrollment_id PK
        int student_id FK
        int course_id FK
        datetime enrolled_at
        enum enrollment_status
        timestamp created_at
        timestamp updated_at
    }

    ASSIGNMENTS {
        int assignment_id PK
        int course_id FK
        varchar title
        text description
        enum assignment_type
        decimal max_marks
        decimal weight_percentage
        datetime assigned_date
        datetime due_date
        boolean allow_late_submission
        timestamp created_at
        timestamp updated_at
    }

    SUBMISSIONS {
        int submission_id PK
        int assignment_id FK
        int student_id FK
        datetime submitted_at
        varchar submission_url
        text submission_notes
        enum submission_status
        tinyint attempt_number
        timestamp created_at
        timestamp updated_at
    }

    GRADES {
        int grade_id PK
        int submission_id FK
        int graded_by FK
        decimal marks_obtained
        char letter_grade
        text feedback
        datetime graded_at
        timestamp updated_at
    }
```

> **Note:** When [09_triggers_and_functions.sql](../queries/09_triggers_and_functions.sql) is executed, an auxiliary `grade_audit_log` table is created to capture immutable `AFTER UPDATE` grade change history.

---

## 2. Entity Relationship & Cardinality Matrix

| Parent Entity | Child Entity | Cardinality | Foreign Key Column | Delete Rule | Update Rule | Business Rationale |
| :--- | :--- | :---: | :--- | :--- | :--- | :--- |
| `departments` | `instructors` | `1 : N` | `instructors.department_id` | `RESTRICT` | `CASCADE` | Prevents deleting a department with active faculty. |
| `departments` | `students` | `1 : N` | `students.department_id` | `RESTRICT` | `CASCADE` | Prevents deleting a department with enrolled students. |
| `departments` | `courses` | `1 : N` | `courses.department_id` | `RESTRICT` | `CASCADE` | Preserves curriculum ownership integrity. |
| `instructors` | `instructors` | `1 : N` (Self) | `instructors.mentor_id` | `SET NULL` | `CASCADE` | Models senior faculty mentoring junior staff. |
| `instructors` | `courses` | `1 : N` | `courses.instructor_id` | `RESTRICT` | `CASCADE` | Ensures every course retains a valid instructor. |
| `courses` | `courses` | `1 : N` (Self) | `courses.prerequisite_course_id` | `SET NULL` | `CASCADE` | Enables multi-level curriculum dependency chains. |
| `students` | `enrollments` | `1 : N` | `enrollments.student_id` | `CASCADE` | `CASCADE` | Resolves `M : N` student-to-course registration via `UNIQUE (student_id, course_id)`. |
| `courses` | `enrollments` | `1 : N` | `enrollments.course_id` | `CASCADE` | `CASCADE` | Resolves `M : N` course-to-student registration. |
| `courses` | `assignments` | `1 : N` | `assignments.course_id` | `CASCADE` | `CASCADE` | Scopes coursework items cleanly to their parent course. |
| `assignments` | `submissions` | `1 : N` | `submissions.assignment_id` | `CASCADE` | `CASCADE` | Tracks student deliverables per assignment (`UNIQUE (assignment_id, student_id)`). |
| `students` | `submissions` | `1 : N` | `submissions.student_id` | `CASCADE` | `CASCADE` | Links deliverables directly to the submitting student. |
| `submissions` | `grades` | `1 : 0..1` | `grades.submission_id` (`UNIQUE`) | `CASCADE` | `CASCADE` | Enforces at most one active grade record per submission. |
| `instructors` | `grades` | `1 : N` | `grades.graded_by` | `RESTRICT` | `CASCADE` | Maintains audit attribution for who issued each grade. |

---

## 3. Hierarchical Self-Referencing Paths

### Course Prerequisite Tree (`courses.prerequisite_course_id`)

```mermaid
flowchart LR
    CS101["CS101: Intro to Programming"] --> CS201["CS201: Data Structures & Algorithms"]
    CS101 --> DS201["DS201: Statistical Modeling & Python"]
    CS201 --> CS301["CS301: Database Management Systems"]
    CS201 --> SE210["SE210: Software Architecture & Design"]
    CS301 --> CS401["CS401: Distributed Systems"]
    DS201 --> DS301["DS301: Machine Learning Foundations"]
    SE210 --> SE310["SE310: Cloud & DevOps Engineering"]
    MATH101["MATH101: Calculus & Linear Algebra"] --> MATH201["MATH201: Probability & Stochastic Processes"]
    BUS205["BUS205: Business Intelligence & SQL"]
```
