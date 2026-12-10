# Student Assignment and Grading Management Database

A complete, production-structured relational SQL portfolio project built for **MySQL 8.0+** (with documented **PostgreSQL 14+ / pgAdmin 4** compatibility notes) to model academic departments, faculty mentorship, curriculum prerequisites, student enrollments, assignment submissions, grading workflows, and executive analytics.

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Business Problem & Objectives](#2-business-problem--objectives)
3. [Database Architecture & ER Diagram](#3-database-architecture--er-diagram)
4. [Table Descriptions & Relationships](#4-table-descriptions--relationships)
5. [Project Structure](#5-project-structure)
6. [SQL Concepts Demonstrated](#6-sql-concepts-demonstrated)
7. [Installation, Setup & Script Execution](#7-installation-setup--script-execution)
8. [Sample Query Outputs & Reporting Examples](#8-sample-query-outputs--reporting-examples)
9. [Database Optimization & Normalization](#9-database-optimization--normalization)
10. [SQL Interview Questions & Answers](#10-sql-interview-questions--answers)
11. [GitHub Setup Commands](#11-github-setup-commands)
12. [Future Improvements](#12-future-improvements)

---

## 1. Project Overview

| Attribute | Details |
| :--- | :--- |
| **Database Name** | `student_grading_system` |
| **Primary Engine** | MySQL 8.0+ (`InnoDB`, `utf8mb4_unicode_ci`) |
| **Compatibility Notes** | PostgreSQL 14+ / pgAdmin 4 migration table included in [database_design.md](documentation/database_design.md) |
| **Core Tables** | 8 normalized (3NF) tables + 1 trigger-managed audit log table |
| **Seeded Dataset** | 5 departments, 7 instructors, 24 students, 11 courses, 46 enrollments, 20 assignments, 47 submissions, 40 grades |

---

## 2. Business Problem & Objectives

### Business Problem
Academic institutions often track enrollments, assignment submissions, deadlines, and faculty grades across disconnected spreadsheets or siloed tools. Without relational integrity and transactional controls, institutions experience:
- Students submitting work for dropped or unenrolled courses.
- Over-enrolled courses due to concurrent registration race conditions.
- Inconsistent letter-grade mappings and missing audit trails when grades change.
- Slow manual reporting for identifying at-risk students, missing deliverables, and instructor grading bottlenecks.

### Project Objectives
1. Design a **3NF relational schema** enforcing entity, domain, and referential integrity.
2. Populate realistic multi-semester academic data supporting edge cases (ties, late submissions, ungraded backlogs, dropped enrollments, unassigned faculty, and upcoming empty courses).
3. Demonstrate practical SQL proficiency across **CRUD, multi-table joins, aggregations, subqueries, recursive CTEs, window functions, views, indexes, stored procedures, triggers, UDFs, and ACID transactions**.
4. Provide recruiter-ready analytical reports, optimization walkthroughs (`EXPLAIN`), and clear documentation.

---

## 3. Database Architecture & ER Diagram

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
```

Full attribute-level ER diagrams and prerequisite dependency graphs are available in [er_diagram.md](documentation/er_diagram.md).

---

## 4. Table Descriptions & Relationships

| Table | Role | Key Relationships & Constraints |
| :--- | :--- | :--- |
| `departments` | Academic departments (`CS`, `DS`, `MATH`, `SE`, `BUS`) | `UNIQUE (department_code, department_name, office_email)`, `CHECK` on founding year |
| `instructors` | Faculty profiles and mentorship tree | `FK department_id -> departments`, self-`FK mentor_id -> instructors` (`ON DELETE SET NULL`) |
| `students` | Student directory and academic status | `FK department_id -> departments`, `UNIQUE (student_number, email)`, `CHECK` on DOB/year |
| `courses` | Course catalog, capacity, and prerequisites | `FK department_id`, `FK instructor_id`, self-`FK prerequisite_course_id -> courses` |
| `enrollments` | `M:N` junction linking Students and Courses | `UNIQUE (student_id, course_id)`, `ON DELETE CASCADE` from both parents |
| `assignments` | Coursework definitions, weights, and deadlines | `FK course_id -> courses`, `UNIQUE (course_id, title)`, `CHECK (due_date >= assigned_date)` |
| `submissions` | Student deliverables and revision counts | `FK assignment_id`, `FK student_id`, `UNIQUE (assignment_id, student_id)` |
| `grades` | Evaluation scores and instructor feedback | `UNIQUE FK submission_id -> submissions` (`1:0..1`), `FK graded_by -> instructors` |

See the complete data dictionary in [database_design.md](documentation/database_design.md).

---

## 5. Project Structure

```text
SQL-Database-Management-Project/
  database/
    01_create_database.sql
    02_create_tables.sql
    03_insert_sample_data.sql
  queries/
    01_basic_queries.sql
    02_crud_operations.sql
    03_joins.sql
    04_aggregate_functions.sql
    05_subqueries.sql
    06_ctes_and_window_functions.sql
    07_views_and_indexes.sql
    08_stored_procedures.sql
    09_triggers_and_functions.sql
    10_transactions.sql
  reports/
    student_performance.sql
    course_analytics.sql
    assignment_analytics.sql
    instructor_analytics.sql
  documentation/
    database_design.md
    query_explanations.md
    er_diagram.md
  README.md
  .gitignore
```

---

## 6. SQL Concepts Demonstrated

| Category | Script | Highlights |
| :--- | :--- | :--- |
| **DDL & Seeding** | [01_create_database.sql](database/01_create_database.sql), [02_create_tables.sql](database/02_create_tables.sql), [03_insert_sample_data.sql](database/03_insert_sample_data.sql) | `utf8mb4`, `PK`, `FK`, `UNIQUE`, `CHECK`, `ENUM`, `DEFAULT`, `ON DELETE RESTRICT/CASCADE/SET NULL` |
| **Basic & CRUD** | [01_basic_queries.sql](queries/01_basic_queries.sql), [02_crud_operations.sql](queries/02_crud_operations.sql) | `DISTINCT`, `BETWEEN`, `IN`, `LIKE`, `IS NULL`, `LIMIT/OFFSET`, multi-table `UPDATE ... JOIN`, safe rollback CRUD |
| **Joins** | [03_joins.sql](queries/03_joins.sql) | `INNER`, `LEFT`, `RIGHT`, `CROSS`, `SELF JOIN` (prerequisites & mentors), `FULL OUTER JOIN` emulation |
| **Aggregations** | [04_aggregate_functions.sql](queries/04_aggregate_functions.sql) | `COUNT`, `SUM`, `AVG`, `MIN`, `MAX`, `GROUP BY`, `HAVING`, conditional `SUM(CASE ...)` pivots |
| **Subqueries & Sets** | [05_subqueries.sql](queries/05_subqueries.sql) | Scalar, `ALL`, derived tables, correlated subqueries, `EXISTS`/`NOT EXISTS`, `CASE`, `UNION`/`UNION ALL` |
| **CTEs & Windows** | [06_ctes_and_window_functions.sql](queries/06_ctes_and_window_functions.sql) | Chained CTEs, `WITH RECURSIVE`, `ROW_NUMBER()`, `RANK()`, `DENSE_RANK()`, `LAG()`, running `SUM() OVER` |
| **Views & Indexes** | [07_views_and_indexes.sql](queries/07_views_and_indexes.sql) | 4 reporting views, composite & covering indexes, `EXPLAIN` SARGability analysis |
| **Procedures & Triggers** | [08_stored_procedures.sql](queries/08_stored_procedures.sql), [09_triggers_and_functions.sql](queries/09_triggers_and_functions.sql) | `sp_enroll_student`, `sp_grade_submission`, 3 deterministic UDFs, 9 triggers, `grade_audit_log` |
| **Transactions** | [10_transactions.sql](queries/10_transactions.sql) | `START TRANSACTION`, `COMMIT`, `ROLLBACK`, `SAVEPOINT`, `REPEATABLE READ`, `SELECT ... FOR UPDATE` |
| **Analytics Reports** | `reports/*.sql` | Student leaderboard, missing deliverables, course pass rates, assignment completion %, faculty workload |

---

## 7. Installation, Setup & Script Execution

### Prerequisites
- **MySQL Server 8.0+** (8.0.16+ recommended so all `CHECK` constraints are actively enforced)
- **MySQL CLI** or **MySQL Workbench**
- *(Optional for cross-dialect comparison)* **PostgreSQL 14+** and **pgAdmin 4** using the compatibility notes in [database_design.md](documentation/database_design.md)

### Step-by-Step Execution (MySQL CLI)

Navigate to the project root directory and run the scripts in exact dependency order:

```bash
# 1. Create database, tables, and load sample data
mysql -u root -p < database/01_create_database.sql
mysql -u root -p student_grading_system < database/02_create_tables.sql
mysql -u root -p student_grading_system < database/03_insert_sample_data.sql

# 2. Run query scripts (01 through 10)
mysql -u root -p student_grading_system < queries/01_basic_queries.sql
mysql -u root -p student_grading_system < queries/02_crud_operations.sql
mysql -u root -p student_grading_system < queries/03_joins.sql
mysql -u root -p student_grading_system < queries/04_aggregate_functions.sql
mysql -u root -p student_grading_system < queries/05_subqueries.sql
mysql -u root -p student_grading_system < queries/06_ctes_and_window_functions.sql
mysql -u root -p student_grading_system < queries/07_views_and_indexes.sql
mysql -u root -p student_grading_system < queries/08_stored_procedures.sql
mysql -u root -p student_grading_system < queries/09_triggers_and_functions.sql
mysql -u root -p student_grading_system < queries/10_transactions.sql

# 3. Run executive analytical reports
mysql -u root -p student_grading_system < reports/student_performance.sql
mysql -u root -p student_grading_system < reports/course_analytics.sql
mysql -u root -p student_grading_system < reports/assignment_analytics.sql
mysql -u root -p student_grading_system < reports/instructor_analytics.sql
```

### MySQL Workbench
1. Open MySQL Workbench and connect to your local MySQL 8.0+ instance.
2. Use **File → Open SQL Script...** to open and execute `database/01_create_database.sql`, `02_create_tables.sql`, and `03_insert_sample_data.sql` in order (click the lightning bolt icon).
3. Open any script from `queries/` or `reports/` to inspect result grids and execution plans (`Query → Explain Current Statement`).

---

## 8. Sample Query Outputs & Reporting Examples

The tables below show the expected outputs computed directly from the seeded dataset in [03_insert_sample_data.sql](database/03_insert_sample_data.sql):

### Top 10 Performing Students (`reports/student_performance.sql` — Minimum 2 Graded Items)

| Pos | Merit Rank | Student Number | Student Name | Department | Graded Items | Avg % |
| :---: | :---: | :--- | :--- | :--- | :---: | :---: |
| 1 | 1 | `STU-2024-008` | Zara Al-Mansoor | Data Science & AI | 3 | 95.67% |
| 2 | 2 | `STU-2024-001` | Aarav Sharma | Computer Science | 5 | 95.40% |
| 3 | 3 | `STU-2024-020` | Isabella Rossi | Business Analytics | 2 | 92.50% |
| 4 | 4 | `STU-2025-004` | Sofia Martinez | Computer Science | 2 | 91.50% |
| 5 | 4 | `STU-2024-017` | Benjamin Hayes | Software Engineering | 2 | 91.50% |
| 6 | 5 | `STU-2024-002` | Maya Lin | Computer Science | 4 | 86.25% |
| 7 | 5 | `STU-2024-012` | Nadia Petrova | Applied Mathematics | 4 | 86.25% |
| 8 | 6 | `STU-2024-018` | Hana Sato | Software Engineering | 2 | 84.00% |
| 9 | 7 | `STU-2025-009` | Lucas Meyer | Data Science & AI | 3 | 81.67% |
| 10 | 8 | `STU-2025-013` | Mateo Silva | Applied Mathematics | 2 | 78.50% |

*Notice how ties at `91.50%` and `86.25%` visibly distinguish `ROW_NUMBER()` (`Pos`) from `DENSE_RANK()` (`Merit Rank`).*

### Course-Wise Average Percentages (`reports/course_analytics.sql`)

| Course Code | Course Title | Graded Submissions | Avg % |
| :--- | :--- | :---: | :---: |
| `BUS205` | Business Intelligence & SQL | 3 | 88.33% |
| `CS101` | Introduction to Programming | 8 | 86.25% |
| `MATH201` | Probability & Stochastic Processes | 2 | 86.00% |
| `SE310` | Cloud & DevOps Engineering | 2 | 86.00% |
| `DS301` | Machine Learning Foundations | 3 | 85.67% |
| `DS201` | Statistical Modeling & Python | 6 | 85.17% |
| `SE210` | Software Architecture & Design | 3 | 82.67% |
| `CS201` | Data Structures & Algorithms | 5 | 81.40% |
| `MATH101` | Calculus & Linear Algebra | 4 | 77.00% |
| `CS301` | Database Management Systems | 4 | 76.00% |
| `CS401` | Distributed Systems *(Spring 2027)* | 0 | `NULL` |

### Reporting Example: Assignment Completion Percentage (`reports/assignment_analytics.sql`)

| Course | Assignment ID | Title | Eligible | Submitted | Completion % | Graded |
| :--- | :---: | :--- | :---: | :---: | :---: | :---: |
| `CS301` | 5 | ER Modeling & Normalization Quiz | 4 | 4 | 100.0% | 4 |
| `CS101` | 1 | Python Control Flow Lab | 6 | 5 | 83.3% | 5 |
| `DS201` | 7 | Descriptive Statistics Homework | 5 | 4 | 80.0% | 4 |
| `DS301` | 9 | Gradient Descent Lab | 4 | 3 | 75.0% | 3 |
| `SE210` | 15 | Design Patterns Refactoring | 4 | 3 | 75.0% | 3 |
| `BUS205` | 19 | Executive KPI Schema Homework | 4 | 3 | 75.0% | 2 |

### Reporting Example: Instructor Workload Summary (`reports/instructor_analytics.sql`)

| Employee Code | Instructor | Courses Taught | Submissions Received | Graded | Avg Student Score % |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `INS-1001` | Eleanor Vance | 2 | 13 | 12 | 82.83% |
| `INS-1002` | Marcus Chen | 2 | 11 | 9 | 85.33% |
| `INS-1004` | Julian Brooks | 2 | 7 | 6 | 80.00% |
| `INS-1003` | Priya Nair | 2 | 6 | 5 | 81.40% |
| `INS-1005` | Elena Rostova | 2 | 6 | 5 | 84.00% |
| `INS-1006` | David Okafor | 1 | 4 | 3 | 88.33% |
| `INS-1007` | Hannah Kim | 0 | 0 | 0 | `NULL` |

---

## 9. Database Optimization & Normalization

- **3NF Compliance**: Transitive and partial dependencies are eliminated across all 8 tables; course averages are computed dynamically rather than stored redundantly on `enrollments`.
- **Composite & Covering Indexes**: `idx_enrollments_course_status_student (course_id, enrollment_status, student_id)` enables `Using index` scans without clustered-table lookups.
- **SARGable Predicates**: Date filters in [07_views_and_indexes.sql](queries/07_views_and_indexes.sql) avoid wrapping indexed columns in functions (`YEAR(due_date)`), preserving B+Tree index range scans verified via `EXPLAIN`.

---

## 10. SQL Interview Questions & Answers

A curated set of 12 interview questions and answers grounded directly in this schema (covering window-function tie behavior, `NOT EXISTS` vs. `NOT IN` NULL safety, `FOR UPDATE` locking, MySQL 8.0 `CHECK` vs. triggers, covering indexes, SARGability, and `SAVEPOINT`) is documented in [query_explanations.md](documentation/query_explanations.md).

---

## 11. GitHub Setup Commands

```bash
cd SQL-Database-Management-Project
git init
git add .
git commit -m "feat: build Student Assignment and Grading Management SQL portfolio project"
git branch -M main
git remote add origin https://github.com/<your-username>/SQL-Database-Management-Project.git
git push -u origin main
```

---

## 12. Future Improvements

- Add **assignment rubric criteria** (`rubrics` and `submission_rubric_scores` tables) for granular criterion-level grading.
- Add **academic terms lookup table** (`terms`) to normalize `(semester, academic_year)` across multi-year course catalogs.
- Implement **MySQL Event Scheduler** jobs for automated overdue-assignment alerts and semester archival.
- Add automated **CI verification** using GitHub Actions with a containerized `mysql:8.0` service executing all DDL, DML, query, and report scripts on every pull request.
