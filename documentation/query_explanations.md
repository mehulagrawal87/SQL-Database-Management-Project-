# Query Explanations & SQL Interview Guide

This document explains the business purpose, execution mechanics, and performance considerations behind every SQL script in `queries/` and `reports/`, followed by practical SQL interview questions grounded in this schema.

---

## 1. Script-by-Script Walkthrough

### [01_basic_queries.sql](../queries/01_basic_queries.sql)
Covers core SQL reading primitives:
- **`SELECT` & Aliases**: Formats user-facing identifiers (`CONCAT(first_name, ' ', last_name)`).
- **`DISTINCT`**: Deduplicates enrollment years and `(semester, academic_year)` pairs.
- **`WHERE`, `BETWEEN`, `IN`, `LIKE`, `IS NULL`**: Filters records by ranges (numeric grades, October 2026 due dates), membership lists (`Midterm`, `Final Exam`, `Project`), pattern searches (`STU-2025-%` prefix search can use an index, whereas `%Data%` forces a full scan), and missing nullable attributes (`phone IS NULL`, `prerequisite_course_id IS NULL`).
- **`ORDER BY` & `LIMIT ... OFFSET`**: Implements deterministic sorting and pagination.

### [02_crud_operations.sql](../queries/02_crud_operations.sql)
Demonstrates `INSERT`, `SELECT`, `UPDATE`, multi-table `UPDATE ... JOIN`, and `DELETE` safely using a temporary demo student (`STU-2026-999`) plus `LAST_INSERT_ID()`, leaving the baseline seeded records intact.

### [03_joins.sql](../queries/03_joins.sql)
- **`INNER JOIN`**: Connects 6 normalized tables (`grades` → `submissions` → `assignments` → `courses` → `students` / `instructors`) to build a complete graded transcript.
- **`LEFT JOIN`**: Identifies ungraded submissions (`g.grade_id IS NULL`) and students with zero enrollments.
- **`RIGHT JOIN`**: Ensures unassigned instructors (`INS-1007` Hannah Kim) and newly scheduled empty courses (`CS401`) appear in capacity and allocation reports.
- **`CROSS JOIN`**: Generates the Student × Assignment matrix for active enrollments to detect missing or upcoming deliverables.
- **`SELF JOIN`**: Joins `courses` to `courses` (prerequisites) and `instructors` to `instructors` (faculty mentors).
- **`FULL OUTER JOIN` Emulation**: Combines `LEFT JOIN` and `RIGHT JOIN` via `UNION` for MySQL compatibility.

### [04_aggregate_functions.sql](../queries/04_aggregate_functions.sql)
Demonstrates `COUNT()`, `SUM()`, `AVG()`, `MIN()`, `MAX()`, `GROUP BY`, and `HAVING`:
- Distinguishes `WHERE` (filters raw rows before grouping) from `HAVING` (filters grouped aggregates such as `HAVING COUNT(g.grade_id) >= 2`).
- Uses conditional aggregation (`SUM(CASE WHEN ... THEN 1 ELSE 0 END)`) to pivot status counts (`Enrolled`, `Completed`, `Dropped`; on-time vs. late) in a single table pass.

### [05_subqueries.sql](../queries/05_subqueries.sql)
- **Scalar & `ALL` Subqueries**: Benchmarks student scores against the global average or against every score in another assignment.
- **Correlated Subqueries**: Evaluates per-course averages dynamically and retrieves each student's most recent submission.
- **`EXISTS` / `NOT EXISTS`**: Semi-join and anti-join patterns that short-circuit cleanly and avoid `NOT IN` NULL-trap bugs.
- **`UNION` vs. `UNION ALL`**: Combines Students and Instructors into a single directory (`UNION ALL` skips deduplication overhead) and deduplicates overlapping academic-risk alerts (`UNION`).

### [06_ctes_and_window_functions.sql](../queries/06_ctes_and_window_functions.sql)
- **Chained CTEs**: Separates aggregation logic from ranking presentation for readability and maintainability.
- **Recursive CTEs (`WITH RECURSIVE`)**: Walks arbitrary-depth course prerequisite chains (`CS101 -> CS201 -> CS301 -> CS401`) and faculty mentorship trees.
- **Window Functions**:
  - `ROW_NUMBER()`, `RANK()`, and `DENSE_RANK()` compared side by side on tied student averages (`91.50%`, `86.25%`).
  - `PARTITION BY course_id` for Top-2-per-course rankings without self-joins.
  - `LAG()` and running `SUM() OVER (... ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)` to track student progression over time.

### [07_views_and_indexes.sql](../queries/07_views_and_indexes.sql)
Creates 4 reporting views (`vw_course_gradebook`, `vw_student_academic_summary`, `vw_pending_submissions`, `vw_instructor_workload`), 7 composite/filter indexes, and `EXPLAIN` examples comparing SARGable date ranges against non-SARGable `YEAR()`/`MONTH()` calls and covering index scans.

### [08_stored_procedures.sql](../queries/08_stored_procedures.sql)
Implements `sp_enroll_student`, `sp_submit_assignment`, `sp_grade_submission`, and `sp_get_student_transcript` with `EXIT HANDLER FOR SQLEXCEPTION`, prerequisite validation, and `SELECT ... FOR UPDATE` seat-capacity locking.

### [09_triggers_and_functions.sql](../queries/09_triggers_and_functions.sql)
Defines 3 deterministic UDFs (`fn_calculate_letter_grade`, `fn_get_grade_points`, `fn_student_course_average`), an audit table (`grade_audit_log`), and 9 triggers enforcing business invariants and synchronizing `submissions.submission_status`.

### [10_transactions.sql](../queries/10_transactions.sql)
Demonstrates `START TRANSACTION`, `COMMIT`, `ROLLBACK`, `SAVEPOINT`, `RELEASE SAVEPOINT`, `REPEATABLE READ`, and `FOR UPDATE` row locking.

### Analytical Reports (`reports/`)
- [student_performance.sql](../reports/student_performance.sql): Weighted student report, Top 10 leaderboard, pending work, and strict non-submission gaps.
- [course_analytics.sql](../reports/course_analytics.sql): Course grade distribution, seat fill rates, and department-level student/performance KPIs.
- [assignment_analytics.sql](../reports/assignment_analytics.sql): Completion percentages, assessment-type difficulty (`STDDEV_POP`), and prioritized ungraded queue.
- [instructor_analytics.sql](../reports/instructor_analytics.sql): Faculty grading coverage, student pass rates, mentorship counts, and turnaround days.

---

## 2. SQL Interview Questions & Answers (Based on This Project)

1. **What is the difference between `ROW_NUMBER()`, `RANK()`, and `DENSE_RANK()` when ranking students in this database?**
   - In our dataset, Sofia Martinez and Benjamin Hayes tie at `91.50%`, and Maya Lin and Nadia Petrova tie at `86.25%`.
   - `ROW_NUMBER()` assigns unique integers (`4, 5` and `6, 7`) using tie-breakers.
   - `RANK()` assigns ties the same rank and skips the next number (`4, 4, 6`).
   - `DENSE_RANK()` assigns ties the same rank with no gaps (`4, 4, 5`), which is ideal for Top-N merit tiers.

2. **Why did we use `NOT EXISTS` instead of `NOT IN` to find students who have not submitted assignments?**
   - If the subquery inside `NOT IN` can ever return a `NULL`, SQL three-valued logic causes `x NOT IN (1, 2, NULL)` to evaluate to `UNKNOWN`, returning zero rows silently. `NOT EXISTS` tests row existence as `TRUE`/`FALSE`, safely handles nullable columns, and allows the optimizer to use an anti-join that stops at the first match.

3. **Why is `final_percentage` NOT stored as a column on the `enrollments` table?**
   - Storing a derived summary on `enrollments` violates **3NF** because it depends transitively on `grades` and `assignments` rather than solely on `(student_id, course_id)`. Whenever an instructor re-grades or curves an assignment, the stored column risks becoming stale. Computing it via `vw_student_academic_summary` or `fn_student_course_average` ensures a single source of truth.

4. **Why did we implement self-prerequisite and max-marks checks as Triggers instead of `CHECK` constraints in MySQL 8.0?**
   - MySQL 8.0 enforces two strict `CHECK` limitations: (a) a `CHECK` constraint cannot reference an `AUTO_INCREMENT` column (`course_id`, `instructor_id`), and (b) a `CHECK` constraint cannot query another table (`assignments.max_marks` when inserting into `grades`). `BEFORE INSERT` and `BEFORE UPDATE` triggers with `SIGNAL SQLSTATE '45000'` enforce both invariants cleanly.

5. **How does `sp_enroll_student` prevent two concurrent requests from taking the last available seat in a course?**
   - Inside an explicit InnoDB transaction, it executes `SELECT ... FROM courses WHERE course_id = p_course_id FOR UPDATE` and locks the active enrollment count before inserting. Concurrent sessions trying to enroll into the same course wait until the first transaction commits or rolls back, eliminating over-capacity race conditions.

6. **What makes `WHERE due_date >= '2026-10-01' AND due_date < '2026-11-01'` faster than `WHERE YEAR(due_date) = 2026 AND MONTH(due_date) = 10`?**
   - Wrapping an indexed column in a function (`YEAR(due_date)`) makes the predicate **non-SARGable**, forcing MySQL to scan every row in `assignments`. Rewriting it as a half-open range lets the optimizer perform an index range scan on `idx_assignments_course_due` or a dedicated date index.

7. **How does a covering index improve `COUNT(student_id)` queries on `enrollments`?**
   - `idx_enrollments_course_status_student (course_id, enrollment_status, student_id)` contains every column referenced in `WHERE course_id = 1 AND enrollment_status = 'Enrolled'`. MySQL reads only the compact secondary index B+Tree (`Extra: Using index` in `EXPLAIN`) without performing random I/O lookups against the clustered table.

8. **When would you choose `UNION ALL` over `UNION`?**
   - Use `UNION ALL` (as in our unified Students + Instructors directory) when result sets are disjoint or duplicates are acceptable, because it avoids the extra sort/hash pass required by `UNION` to remove duplicates.

9. **What is the difference between `WHERE` and `HAVING`?**
   - `WHERE` filters individual rows before aggregation (e.g., `enrollment_status = 'Enrolled'`), reducing the working set early. `HAVING` filters grouped rows after `GROUP BY` (e.g., `HAVING COUNT(g.grade_id) >= 2` in the Top 10 leaderboard).

10. **How do `ROLLBACK` and `ROLLBACK TO SAVEPOINT` differ?**
    - `ROLLBACK` aborts and undoes the entire active transaction back to `START TRANSACTION`. `ROLLBACK TO SAVEPOINT sp_name` undoes only operations performed after the named savepoint while keeping earlier work intact so the transaction can still `COMMIT`.

11. **Why is `ON DELETE RESTRICT` used on `courses.instructor_id` while `ON DELETE CASCADE` is used on `submissions.assignment_id`?**
    - Deleting an instructor should never silently wipe out historical courses or graded academic records; `RESTRICT` forces administrators to reassign courses or deactivate `is_active = FALSE` instead. Conversely, if an assignment is deleted, its child submissions have no standalone meaning, so `CASCADE` keeps the database free of orphaned records.

12. **How do you emulate `FULL OUTER JOIN` in MySQL 8.0?**
    - MySQL does not support the `FULL OUTER JOIN` keyword natively. You combine a `LEFT JOIN` with a `RIGHT JOIN` using `UNION` (deduplicating the inner-matching rows), or use `LEFT JOIN ... UNION ALL ... RIGHT JOIN ... WHERE left_pk IS NULL` for better performance on large tables.
