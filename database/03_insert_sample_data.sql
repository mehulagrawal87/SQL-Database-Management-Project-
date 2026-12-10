-- ============================================================================
-- File:        database/03_insert_sample_data.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+
-- Description: Populates realistic sample data across all 8 tables while
--              respecting foreign key order and referential integrity:
--                - 5 Departments
--                - 7 Instructors (including mentor hierarchy & 1 unassigned)
--                - 24 Students (across all departments & statuses)
--                - 11 Courses (10 active Fall 2026 + 1 upcoming Spring 2027)
--                - 46 Enrollments (Enrolled, Completed, Dropped)
--                - 20 Assignments (past-due & upcoming across 6 types)
--                - 47 Submissions (on-time, late, graded, pending review)
--                - 40 Grades (spanning A+ through F)
-- ============================================================================

USE student_grading_system;

-- ----------------------------------------------------------------------------
-- 1. DEPARTMENTS (5 rows)
-- ----------------------------------------------------------------------------
INSERT INTO departments (
    department_id, department_code, department_name, building, office_email, established_year
) VALUES
    (1, 'CS',   'Computer Science',            'Turing Hall',     'cs-office@university.edu',   1985),
    (2, 'DS',   'Data Science & AI',           'Lovelace Center', 'ds-office@university.edu',   2016),
    (3, 'MATH', 'Applied Mathematics',         'Euler Building',  'math-office@university.edu', 1968),
    (4, 'SE',   'Software Engineering',        'Hopper Wing',     'se-office@university.edu',   2004),
    (5, 'BUS',  'Business Analytics',          'Drucker Hall',    'bus-office@university.edu',  1992);

-- ----------------------------------------------------------------------------
-- 2. INSTRUCTORS (7 rows)
-- Senior faculty inserted first so mentor_id references existing rows.
-- Instructor 7 has no assigned courses yet (useful for OUTER JOIN reports).
-- ----------------------------------------------------------------------------
INSERT INTO instructors (
    instructor_id, employee_code, first_name, last_name, email, phone,
    department_id, mentor_id, title, hire_date, is_active
) VALUES
    (1, 'INS-1001', 'Eleanor', 'Vance',   'e.vance@university.edu',   '+1-555-0101', 1, NULL, 'Professor',           '2011-08-15', TRUE),
    (2, 'INS-1002', 'Marcus',  'Chen',    'm.chen@university.edu',    '+1-555-0102', 2, NULL, 'Professor',           '2015-01-10', TRUE),
    (3, 'INS-1003', 'Priya',   'Nair',    'p.nair@university.edu',    '+1-555-0103', 1, 1,    'Associate Professor', '2019-09-01', TRUE),
    (4, 'INS-1004', 'Julian',  'Brooks',  'j.brooks@university.edu',  NULL,          3, NULL, 'Associate Professor', '2017-08-20', TRUE),
    (5, 'INS-1005', 'Elena',   'Rostova', 'e.rostova@university.edu', '+1-555-0105', 4, 1,    'Assistant Professor', '2022-01-18', TRUE),
    (6, 'INS-1006', 'David',   'Okafor',  'd.okafor@university.edu',  NULL,          5, 2,    'Lecturer',            '2024-08-25', TRUE),
    (7, 'INS-1007', 'Hannah',  'Kim',     'h.kim@university.edu',     '+1-555-0107', 2, 2,    'Lecturer',            '2025-01-15', TRUE);

-- ----------------------------------------------------------------------------
-- 3. STUDENTS (24 rows)
-- Student 23 is 'On Leave' with zero course enrollments.
-- Student 24 is 'Graduated' with a completed CS101 record.
-- ----------------------------------------------------------------------------
INSERT INTO students (
    student_id, student_number, first_name, last_name, email,
    date_of_birth, gender, department_id, enrollment_year, academic_status
) VALUES
    (1,  'STU-2024-001', 'Aarav',    'Sharma',    'aarav.sharma@student.edu',    '2004-03-12', 'Male',              1, 2024, 'Active'),
    (2,  'STU-2024-002', 'Maya',     'Lin',       'maya.lin@student.edu',        '2004-07-24', 'Female',            1, 2024, 'Active'),
    (3,  'STU-2025-003', 'Liam',     'OConnor',   'liam.oconnor@student.edu',    '2005-01-19', 'Male',              1, 2025, 'Active'),
    (4,  'STU-2025-004', 'Sofia',    'Martinez',  'sofia.martinez@student.edu',  '2005-05-08', 'Female',            1, 2025, 'Active'),
    (5,  'STU-2024-005', 'Noah',     'Patel',     'noah.patel@student.edu',      '2004-11-03', 'Male',              1, 2024, 'Active'),
    (6,  'STU-2025-006', 'Chloe',    'Dubois',    'chloe.dubois@student.edu',    '2005-09-14', 'Female',            1, 2025, 'Active'),
    (7,  'STU-2024-007', 'Ethan',    'Kowalski',  'ethan.kowalski@student.edu',  '2004-06-29', 'Male',              1, 2024, 'Active'),
    (8,  'STU-2024-008', 'Zara',     'Al-Mansoor','zara.almansoor@student.edu',  '2004-02-17', 'Female',            2, 2024, 'Active'),
    (9,  'STU-2025-009', 'Lucas',    'Meyer',     'lucas.meyer@student.edu',     '2005-04-22', 'Male',              2, 2025, 'Active'),
    (10, 'STU-2025-010', 'Ananya',   'Rao',       'ananya.rao@student.edu',      '2005-08-30', 'Female',            2, 2025, 'Active'),
    (11, 'STU-2026-011', 'Oliver',   'Grant',     'oliver.grant@student.edu',    '2006-01-05', 'Male',              2, 2026, 'Active'),
    (12, 'STU-2024-012', 'Nadia',    'Petrova',   'nadia.petrova@student.edu',   '2004-10-11', 'Female',            3, 2024, 'Active'),
    (13, 'STU-2025-013', 'Mateo',    'Silva',     'mateo.silva@student.edu',     '2005-03-27', 'Male',              3, 2025, 'Active'),
    (14, 'STU-2025-014', 'Grace',    'Mensah',    'grace.mensah@student.edu',    '2005-12-09', 'Female',            3, 2025, 'Active'),
    (15, 'STU-2026-015', 'Daniel',   'Cho',       'daniel.cho@student.edu',      '2006-06-18', 'Male',              3, 2026, 'Active'),
    (16, 'STU-2025-016', 'Amara',    'Nwosu',     'amara.nwosu@student.edu',     '2005-02-14', 'Female',            4, 2025, 'Active'),
    (17, 'STU-2024-017', 'Benjamin', 'Hayes',     'benjamin.hayes@student.edu',  '2004-08-01', 'Male',              4, 2024, 'Active'),
    (18, 'STU-2024-018', 'Hana',     'Sato',      'hana.sato@student.edu',       '2004-04-26', 'Female',            4, 2024, 'Active'),
    (19, 'STU-2025-019', 'Sam',      'Rivera',    'sam.rivera@student.edu',      '2005-07-15', 'Non-Binary',        4, 2025, 'Active'),
    (20, 'STU-2024-020', 'Isabella', 'Rossi',     'isabella.rossi@student.edu',  '2004-09-07', 'Female',            5, 2024, 'Active'),
    (21, 'STU-2025-021', 'Tariq',    'Hassan',    'tariq.hassan@student.edu',    '2005-11-21', 'Male',              5, 2025, 'Active'),
    (22, 'STU-2026-022', 'Claire',   'Bennett',   'claire.bennett@student.edu',  '2006-05-02', 'Female',            5, 2026, 'Active'),
    (23, 'STU-2025-023', 'Victor',   'Novak',     'victor.novak@student.edu',    '2005-10-30', 'Prefer Not to Say', 2, 2025, 'On Leave'),
    (24, 'STU-2023-024', 'Riya',     'Kapoor',    'riya.kapoor@student.edu',     '2003-01-12', 'Female',            1, 2023, 'Graduated');

-- ----------------------------------------------------------------------------
-- 4. COURSES (11 rows)
-- Prerequisite courses inserted before dependent courses.
-- Course 11 (CS401) is scheduled for Spring 2027 with zero enrollments yet.
-- ----------------------------------------------------------------------------
INSERT INTO courses (
    course_id, course_code, course_title, description, credits,
    department_id, instructor_id, prerequisite_course_id,
    semester, academic_year, max_capacity, is_active
) VALUES
    (1,  'CS101',   'Introduction to Programming',        'Foundational problem solving, control flow, and modular coding.',          4, 1, 1, NULL, 'Fall',   2026, 60, TRUE),
    (2,  'CS201',   'Data Structures & Algorithms',       'Trees, graphs, hashing, sorting, and asymptotic complexity.',              4, 1, 3, 1,    'Fall',   2026, 50, TRUE),
    (3,  'CS301',   'Database Management Systems',        'Relational algebra, SQL, normalization, indexing, and transactions.',        4, 1, 1, 2,    'Fall',   2026, 45, TRUE),
    (4,  'DS201',   'Statistical Modeling & Python',      'Exploratory analysis, regression, and hypothesis testing in Python.',        3, 2, 2, 1,    'Fall',   2026, 40, TRUE),
    (5,  'DS301',   'Machine Learning Foundations',       'Supervised and unsupervised learning, validation, and model tuning.',      4, 2, 2, 4,    'Fall',   2026, 35, TRUE),
    (6,  'MATH101', 'Calculus & Linear Algebra',          'Differential calculus, matrices, eigenvalues, and vector spaces.',         4, 3, 4, NULL, 'Fall',   2026, 70, TRUE),
    (7,  'MATH201', 'Probability & Stochastic Processes', 'Random variables, distributions, Markov chains, and Bayesian inference.',    3, 3, 4, 6,    'Fall',   2026, 45, TRUE),
    (8,  'SE210',   'Software Architecture & Design',     'Design patterns, modularity, domain modeling, and testing strategies.',      3, 4, 5, 2,    'Fall',   2026, 40, TRUE),
    (9,  'SE310',   'Cloud & DevOps Engineering',         'Containers, CI/CD pipelines, observability, and cloud deployment.',        3, 4, 5, 8,    'Fall',   2026, 35, TRUE),
    (10, 'BUS205',  'Business Intelligence & SQL',        'KPI modeling, executive dashboards, and analytical SQL reporting.',        3, 5, 6, NULL, 'Fall',   2026, 50, TRUE),
    (11, 'CS401',   'Distributed Systems',                'Consensus protocols, replication, sharding, and fault-tolerant storage.',    4, 1, 3, 3,    'Spring', 2027, 30, TRUE);

-- ----------------------------------------------------------------------------
-- 5. ENROLLMENTS (46 rows)
-- ----------------------------------------------------------------------------
INSERT INTO enrollments (
    enrollment_id, student_id, course_id, enrolled_at, enrollment_status
) VALUES
    -- CS101 (course 1)
    (1,  1,  1, '2026-08-25 09:15:00', 'Completed'),
    (2,  2,  1, '2026-08-25 09:20:00', 'Enrolled'),
    (3,  3,  1, '2026-08-25 10:05:00', 'Enrolled'),
    (4,  4,  1, '2026-08-26 11:30:00', 'Enrolled'),
    (5,  11, 1, '2026-08-27 14:10:00', 'Enrolled'),
    (6,  24, 1, '2025-08-28 09:00:00', 'Completed'),

    -- CS201 (course 2)
    (7,  1,  2, '2026-08-25 09:25:00', 'Enrolled'),
    (8,  2,  2, '2026-08-25 09:40:00', 'Enrolled'),
    (9,  3,  2, '2026-08-26 10:15:00', 'Enrolled'),
    (10, 5,  2, '2026-08-26 13:00:00', 'Enrolled'),
    (11, 6,  2, '2026-08-27 09:50:00', 'Enrolled'),
    (12, 14, 2, '2026-08-28 16:00:00', 'Enrolled'),

    -- CS301 (course 3)
    (13, 1,  3, '2026-08-25 09:30:00', 'Enrolled'),
    (14, 2,  3, '2026-08-25 10:10:00', 'Enrolled'),
    (15, 5,  3, '2026-08-26 13:15:00', 'Enrolled'),
    (16, 7,  3, '2026-08-27 11:45:00', 'Enrolled'),
    (17, 15, 3, '2026-08-28 15:20:00', 'Dropped'),

    -- DS201 (course 4)
    (18, 4,  4, '2026-08-26 11:35:00', 'Enrolled'),
    (19, 8,  4, '2026-08-25 10:00:00', 'Enrolled'),
    (20, 9,  4, '2026-08-25 10:25:00', 'Enrolled'),
    (21, 10, 4, '2026-08-26 12:10:00', 'Enrolled'),
    (22, 11, 4, '2026-08-27 14:20:00', 'Enrolled'),

    -- DS301 (course 5)
    (23, 8,  5, '2026-08-25 10:05:00', 'Enrolled'),
    (24, 9,  5, '2026-08-25 10:30:00', 'Enrolled'),
    (25, 10, 5, '2026-08-26 12:20:00', 'Enrolled'),
    (26, 12, 5, '2026-08-27 09:10:00', 'Enrolled'),

    -- MATH101 (course 6)
    (27, 11, 6, '2026-08-27 14:30:00', 'Enrolled'),
    (28, 12, 6, '2026-08-25 08:45:00', 'Enrolled'),
    (29, 13, 6, '2026-08-25 09:55:00', 'Enrolled'),
    (30, 14, 6, '2026-08-26 11:00:00', 'Enrolled'),
    (31, 15, 6, '2026-08-27 10:40:00', 'Enrolled'),

    -- MATH201 (course 7)
    (32, 12, 7, '2026-08-25 08:50:00', 'Enrolled'),
    (33, 13, 7, '2026-08-25 10:00:00', 'Enrolled'),
    (34, 14, 7, '2026-08-26 11:05:00', 'Enrolled'),
    (35, 16, 7, '2026-08-28 14:00:00', 'Dropped'),

    -- SE210 (course 8)
    (36, 6,  8, '2026-08-27 09:55:00', 'Enrolled'),
    (37, 7,  8, '2026-08-27 11:50:00', 'Enrolled'),
    (38, 17, 8, '2026-08-25 13:20:00', 'Enrolled'),
    (39, 18, 8, '2026-08-25 14:15:00', 'Enrolled'),

    -- SE310 (course 9)
    (40, 17, 9, '2026-08-25 13:25:00', 'Enrolled'),
    (41, 18, 9, '2026-08-25 14:20:00', 'Enrolled'),
    (42, 19, 9, '2026-08-26 15:10:00', 'Enrolled'),

    -- BUS205 (course 10)
    (43, 16, 10, '2026-08-28 14:15:00', 'Enrolled'),
    (44, 20, 10, '2026-08-25 11:10:00', 'Enrolled'),
    (45, 21, 10, '2026-08-26 09:30:00', 'Enrolled'),
    (46, 22, 10, '2026-08-27 12:45:00', 'Enrolled');

-- ----------------------------------------------------------------------------
-- 6. ASSIGNMENTS (20 rows)
-- Includes past-due assignments (Oct-Dec 03 2026) and upcoming deadlines
-- (Dec 15-19 2026) relative to the Dec 09 2026 baseline.
-- ----------------------------------------------------------------------------
INSERT INTO assignments (
    assignment_id, course_id, title, description, assignment_type,
    max_marks, weight_percentage, assigned_date, due_date, allow_late_submission
) VALUES
    (1,  1,  'Python Control Flow Lab',          'Implement loops, branching, and CLI validation exercises.',           'Lab',        100.00, 15.00, '2026-09-10 09:00:00', '2026-10-05 23:59:59', TRUE),
    (2,  1,  'Modular Functions Project',        'Build a multi-module grade calculator with unit tests.',              'Project',    100.00, 25.00, '2026-10-15 09:00:00', '2026-11-15 23:59:59', TRUE),
    (3,  2,  'Linked Lists & Stacks Lab',        'Implement doubly linked lists and expression evaluators.',            'Lab',        100.00, 15.00, '2026-09-15 09:00:00', '2026-10-12 23:59:59', TRUE),
    (4,  2,  'Graph Algorithms Final Project',   'Shortest path and spanning tree benchmark suite.',                  'Final Exam', 150.00, 30.00, '2026-11-10 09:00:00', '2026-12-15 23:59:59', FALSE),
    (5,  3,  'ER Modeling & Normalization Quiz', 'Normalize an unnormalized schema through 3NF.',                     'Quiz',       100.00, 20.00, '2026-09-25 09:00:00', '2026-10-20 23:59:59', TRUE),
    (6,  3,  'Query Optimization Case Study',    'Analyze execution plans and add composite indexes.',                'Project',    100.00, 25.00, '2026-11-18 09:00:00', '2026-12-18 23:59:59', TRUE),
    (7,  4,  'Descriptive Statistics Homework',  'Compute summary metrics and confidence intervals.',                 'Homework',    50.00, 15.00, '2026-09-12 09:00:00', '2026-10-10 23:59:59', TRUE),
    (8,  4,  'Linear Regression Midterm',        'Ordinary least squares diagnostics and residual plots.',            'Midterm',    100.00, 25.00, '2026-10-25 09:00:00', '2026-11-22 23:59:59', TRUE),
    (9,  5,  'Gradient Descent Lab',             'Implement batch and stochastic gradient descent from scratch.',     'Lab',        100.00, 20.00, '2026-09-28 09:00:00', '2026-10-25 23:59:59', TRUE),
    (10, 5,  'ML Capstone Model Evaluation',     'Cross-validation, ROC-AUC analysis, and feature importance.',       'Final Exam', 150.00, 35.00, '2026-11-12 09:00:00', '2026-12-16 23:59:59', FALSE),
    (11, 6,  'Matrix Operations Homework',       'Gaussian elimination, determinants, and rank proofs.',              'Homework',    50.00, 15.00, '2026-09-10 09:00:00', '2026-10-08 23:59:59', TRUE),
    (12, 6,  'Multivariable Calculus Midterm',   'Partial derivatives, gradients, and Lagrange multipliers.',         'Midterm',    100.00, 30.00, '2026-10-20 09:00:00', '2026-11-18 23:59:59', FALSE),
    (13, 7,  'Bayesian Inference Homework',      'Posterior distributions and conjugate prior derivations.',          'Homework',   100.00, 20.00, '2026-10-01 09:00:00', '2026-10-28 23:59:59', TRUE),
    (14, 7,  'Markov Chain Simulation Lab',      'Steady-state convergence experiments using Monte Carlo runs.',      'Lab',        100.00, 25.00, '2026-11-05 09:00:00', '2026-12-01 23:59:59', TRUE),
    (15, 8,  'Design Patterns Refactoring',      'Refactor tightly coupled service modules into Strategy/Factory.',   'Homework',   100.00, 20.00, '2026-09-22 09:00:00', '2026-10-18 23:59:59', TRUE),
    (16, 8,  'Microservice Architecture RFC',    'Author an architecture specification and sequence diagrams.',       'Project',    120.00, 30.00, '2026-11-15 09:00:00', '2026-12-19 23:59:59', TRUE),
    (17, 9,  'Docker & Compose Pipeline Lab',    'Containerize a multi-tier web service with healthchecks.',          'Lab',        100.00, 25.00, '2026-10-05 09:00:00', '2026-11-05 23:59:59', TRUE),
    (18, 9,  'CI/CD Deployment Quiz',            'Automated testing gates, blue-green rollouts, and rollbacks.',      'Quiz',       100.00, 20.00, '2026-11-10 09:00:00', '2026-12-03 23:59:59', TRUE),
    (19, 10, 'Executive KPI Schema Homework',    'Design star-schema metrics for quarterly revenue tracking.',        'Homework',    50.00, 20.00, '2026-09-28 09:00:00', '2026-10-22 23:59:59', TRUE),
    (20, 10, 'SQL Cohort Retention Report',      'Write window-function queries for monthly customer retention.',     'Project',    100.00, 30.00, '2026-11-01 09:00:00', '2026-11-30 23:59:59', TRUE);

-- ----------------------------------------------------------------------------
-- 7. SUBMISSIONS (47 rows)
-- Rows 1..40 are graded; rows 41..47 are awaiting grading ('Submitted',
-- 'Late', or 'Pending Review'). Some notes/URLs are intentionally NULL.
-- ----------------------------------------------------------------------------
INSERT INTO submissions (
    submission_id, assignment_id, student_id, submitted_at,
    submission_url, submission_notes, submission_status, attempt_number
) VALUES
    -- Graded submissions (1..40)
    (1,  1,  1,  '2026-10-03 18:10:00', 'https://git.university.edu/stu1/cs101-lab1',   'All unit tests passing.',               'Graded', 1),
    (2,  1,  2,  '2026-10-04 21:05:00', 'https://git.university.edu/stu2/cs101-lab1',   'Included extra edge-case validation.',  'Graded', 1),
    (3,  1,  3,  '2026-10-06 11:20:00', 'https://git.university.edu/stu3/cs101-lab1',   'Submitted 11 hours past deadline.',     'Graded', 1),
    (4,  1,  4,  '2026-10-05 14:30:00', 'https://git.university.edu/stu4/cs101-lab1',   NULL,                                    'Graded', 1),
    (5,  1,  24, '2025-10-02 16:40:00', 'https://git.university.edu/stu24/cs101-lab1',  'Clean modular structure.',              'Graded', 1),
    (6,  2,  1,  '2026-11-14 20:15:00', 'https://git.university.edu/stu1/cs101-proj',   'Added CLI help menu and test suite.',   'Graded', 2),
    (7,  2,  2,  '2026-11-15 19:50:00', 'https://git.university.edu/stu2/cs101-proj',   NULL,                                    'Graded', 1),
    (8,  2,  3,  '2026-11-15 23:45:00', 'https://git.university.edu/stu3/cs101-proj',   'Minor issue in file parser.',           'Graded', 1),
    (9,  3,  1,  '2026-10-10 15:00:00', 'https://git.university.edu/stu1/cs201-lab1',   'Benchmarked stack vs queue runtime.',   'Graded', 1),
    (10, 3,  2,  '2026-10-11 22:10:00', 'https://git.university.edu/stu2/cs201-lab1',   'Zero memory leaks.',                    'Graded', 1),
    (11, 3,  5,  '2026-10-12 20:05:00', 'https://git.university.edu/stu5/cs201-lab1',   NULL,                                    'Graded', 1),
    (12, 3,  6,  '2026-10-14 09:30:00', 'https://git.university.edu/stu6/cs201-lab1',   'Late due to illness.',                  'Graded', 1),
    (13, 4,  1,  '2026-12-08 17:40:00', 'https://git.university.edu/stu1/cs201-final',  'Early submission with Dijkstra benchmarks.', 'Graded', 1),
    (14, 5,  1,  '2026-10-18 12:00:00', 'https://git.university.edu/stu1/cs301-quiz',   'Full 3NF decomposition included.',      'Graded', 1),
    (15, 5,  2,  '2026-10-19 18:45:00', 'https://git.university.edu/stu2/cs301-quiz',   'Included BCNF verification.',           'Graded', 1),
    (16, 5,  5,  '2026-10-20 22:30:00', 'https://git.university.edu/stu5/cs301-quiz',   NULL,                                    'Graded', 1),
    (17, 5,  7,  '2026-10-21 15:10:00', 'https://git.university.edu/stu7/cs301-quiz',   'Incomplete normalization proof.',       'Graded', 1),
    (18, 7,  4,  '2026-10-08 16:20:00', 'https://git.university.edu/stu4/ds201-hw1',    'Notebook exported to PDF.',             'Graded', 1),
    (19, 7,  8,  '2026-10-07 14:00:00', 'https://git.university.edu/stu8/ds201-hw1',    'Includes bootstrap intervals.',         'Graded', 1),
    (20, 7,  9,  '2026-10-09 19:15:00', 'https://git.university.edu/stu9/ds201-hw1',    NULL,                                    'Graded', 1),
    (21, 7,  10, '2026-10-10 23:10:00', 'https://git.university.edu/stu10/ds201-hw1',   'Struggled with QQ plots.',              'Graded', 1),
    (22, 8,  8,  '2026-11-20 11:30:00', 'https://git.university.edu/stu8/ds201-mid',    'Comprehensive residual diagnostics.',   'Graded', 2),
    (23, 8,  9,  '2026-11-21 21:40:00', 'https://git.university.edu/stu9/ds201-mid',    'Standard OLS report.',                  'Graded', 1),
    (24, 9,  8,  '2026-10-23 10:50:00', 'https://git.university.edu/stu8/ds301-lab1',   'Vectorized NumPy implementation.',      'Graded', 1),
    (25, 9,  9,  '2026-10-24 18:25:00', 'https://git.university.edu/stu9/ds301-lab1',   'Compared learning rate schedules.',     'Graded', 1),
    (26, 9,  12, '2026-10-25 19:00:00', 'https://git.university.edu/stu12/ds301-lab1',  NULL,                                    'Graded', 1),
    (27, 11, 12, '2026-10-06 13:45:00', 'https://git.university.edu/stu12/math101-hw1', 'All proofs verified.',                  'Graded', 1),
    (28, 11, 13, '2026-10-07 17:30:00', 'https://git.university.edu/stu13/math101-hw1', NULL,                                    'Graded', 1),
    (29, 11, 14, '2026-10-08 23:50:00', 'https://git.university.edu/stu14/math101-hw1', 'Missed Question 4.',                    'Graded', 1),
    (30, 12, 12, '2026-11-17 16:00:00', 'https://git.university.edu/stu12/math101-mid', 'Typed in LaTeX.',                       'Graded', 1),
    (31, 13, 12, '2026-10-26 15:20:00', 'https://git.university.edu/stu12/math201-hw1', 'Includes analytical & numeric checks.', 'Graded', 1),
    (32, 13, 13, '2026-10-27 20:10:00', 'https://git.university.edu/stu13/math201-hw1', 'Beta-binomial derivation.',             'Graded', 1),
    (33, 15, 6,  '2026-10-18 22:05:00', 'https://git.university.edu/stu6/se210-hw1',    'Refactored payment processor.',         'Graded', 1),
    (34, 15, 17, '2026-10-16 14:55:00', 'https://git.university.edu/stu17/se210-hw1',   'Added UML class diagrams.',             'Graded', 1),
    (35, 15, 18, '2026-10-17 19:30:00', 'https://git.university.edu/stu18/se210-hw1',   'Clean SOLID adherence.',                'Graded', 2),
    (36, 17, 17, '2026-11-03 18:00:00', 'https://git.university.edu/stu17/se310-lab1',   'Multi-stage Dockerfile < 45MB.',        'Graded', 1),
    (37, 19, 20, '2026-10-20 12:15:00', 'https://git.university.edu/stu20/bus205-hw1',  'Star schema + grain documentation.',    'Graded', 1),
    (38, 19, 21, '2026-10-21 16:40:00', 'https://git.university.edu/stu21/bus205-hw1',  'Included sample BI mockups.',           'Graded', 1),
    (39, 20, 20, '2026-11-29 14:00:00', 'https://git.university.edu/stu20/bus205-proj', 'Cohort retention SQL + visualization.', 'Graded', 1),
    (40, 18, 18, '2026-12-02 20:15:00', 'https://git.university.edu/stu18/se310-quiz',  'Completed rollback simulation.',        'Graded', 1),

    -- Ungraded submissions awaiting instructor evaluation (41..47)
    (41, 4,  2,  '2026-12-08 21:15:00', 'https://git.university.edu/stu2/cs201-final',  'Awaiting TA benchmark review.',         'Pending Review', 1),
    (42, 6,  1,  '2026-12-07 19:00:00', 'https://git.university.edu/stu1/cs301-proj',   'Includes EXPLAIN ANALYZE outputs.',     'Submitted',      1),
    (43, 8,  11, '2026-11-24 10:45:00', 'https://git.university.edu/stu11/ds201-mid',   'Late medical extension.',               'Late',           1),
    (44, 10, 8,  '2026-12-08 23:05:00', 'https://git.university.edu/stu8/ds301-final',  'Includes SHAP explainability plots.',   'Pending Review', 1),
    (45, 14, 14, '2026-12-03 08:50:00', NULL,                                            'Uploaded PDF via portal backup.',       'Late',           1),
    (46, 16, 17, '2026-12-09 09:30:00', 'https://git.university.edu/stu17/se210-rfc',   'Architecture RFC draft finalized.',     'Submitted',      1),
    (47, 19, 22, '2026-10-22 20:10:00', 'https://git.university.edu/stu22/bus205-hw1',  NULL,                                    'Pending Review', 1);

-- ----------------------------------------------------------------------------
-- 8. GRADES (40 rows)
-- 1:1 with submissions 1..40. `graded_by` matches the course's instructor.
-- ----------------------------------------------------------------------------
INSERT INTO grades (
    grade_id, submission_id, graded_by, marks_obtained, letter_grade, feedback, graded_at
) VALUES
    (1,  1,  1,  96.00, 'A+', 'Exceptional code clarity and edge-case coverage.',          '2026-10-08 10:00:00'),
    (2,  2,  1,  88.00, 'A-', 'Well structured; minor docstring gaps.',                    '2026-10-08 10:20:00'),
    (3,  3,  1,  72.00, 'B-', 'Good logic, 10% late penalty applied.',                     '2026-10-09 11:15:00'),
    (4,  4,  1,  91.00, 'A',  'Clean implementation and solid test cases.',                '2026-10-08 10:45:00'),
    (5,  5,  1,  94.00, 'A',  'Strong fundamentals and readable naming.',                  '2025-10-06 09:30:00'),
    (6,  6,  1,  98.00, 'A+', 'Outstanding modular architecture and test coverage.',       '2026-11-18 14:00:00'),
    (7,  7,  1,  85.00, 'A-', 'Solid design; consider refactoring CLI argument parser.',   '2026-11-18 14:30:00'),
    (8,  8,  1,  66.00, 'C+', 'Parser fails on malformed CSV rows; review error handling.','2026-11-19 09:40:00'),
    (9,  9,  3,  92.00, 'A',  'Excellent runtime analysis and clean pointer management.',  '2026-10-15 11:00:00'),
    (10, 10, 3,  83.00, 'B+', 'Accurate implementation; optimize doubly-linked removal.',  '2026-10-15 11:25:00'),
    (11, 11, 3,  78.00, 'B',  NULL,                                                        '2026-10-15 12:00:00'),
    (12, 12, 3,  58.00, 'C-', 'Late penalty + stack overflow on empty input.',             '2026-10-16 15:10:00'),
    (13, 13, 3, 144.00, 'A+', 'Top-tier benchmark methodology across sparse/dense graphs.','2026-12-09 10:15:00'),
    (14, 14, 1,  95.00, 'A+', 'Flawless dependency preservation through 3NF.',             '2026-10-23 09:30:00'),
    (15, 15, 1,  89.00, 'A-', 'Great functional dependency diagrams.',                     '2026-10-23 09:50:00'),
    (16, 16, 1,  74.00, 'B-', 'Missed one transitive dependency in step 2.',               '2026-10-23 10:20:00'),
    (17, 17, 1,  46.00, 'F',  'Partial keys confused with candidate keys; attend office hours.', '2026-10-24 11:00:00'),
    (18, 18, 2,  46.00, 'A',  'Accurate calculations and clear visual interpretation.',    '2026-10-13 13:00:00'),
    (19, 19, 2,  48.00, 'A+', 'Insightful bootstrap simulation beyond requirements.',      '2026-10-13 13:20:00'),
    (20, 20, 2,  41.00, 'B+', 'Good summary metrics; label plot axes clearly.',            '2026-10-13 13:45:00'),
    (21, 21, 2,  34.00, 'C+', 'Review normality assumptions and QQ-plot interpretation.',  '2026-10-14 09:15:00'),
    (22, 22, 2,  94.00, 'A',  'Thorough multicollinearity and VIF diagnostics.',           '2026-11-25 16:00:00'),
    (23, 23, 2,  79.00, 'B',  'Solid baseline regression; check heteroscedasticity.',      '2026-11-25 16:30:00'),
    (24, 24, 2,  97.00, 'A+', 'Clean vectorized math with rapid convergence.',             '2026-10-28 11:40:00'),
    (25, 25, 2,  84.00, 'B+', 'Good learning-rate comparison; tune stopping threshold.',   '2026-10-28 12:00:00'),
    (26, 26, 2,  76.00, 'B',  NULL,                                                        '2026-10-29 10:15:00'),
    (27, 27, 4,  45.00, 'A',  'Rigorous proofs and spotless notation.',                    '2026-10-11 10:00:00'),
    (28, 28, 4,  38.00, 'B',  'Correct row-reduction steps; minor arithmetic slip on Q3.', '2026-10-11 10:30:00'),
    (29, 29, 4,  27.00, 'D',  'Needs stronger grasp of null-space basis vectors.',         '2026-10-12 09:00:00'),
    (30, 30, 4,  88.00, 'A-', 'Strong multivariable chain-rule and Lagrange proofs.',      '2026-11-21 15:00:00'),
    (31, 31, 4,  91.00, 'A',  'Excellent analytical posterior derivations.',               '2026-10-31 11:30:00'),
    (32, 32, 4,  81.00, 'B+', 'Correct conjugate update; show normalizing constant steps.',  '2026-10-31 12:00:00'),
    (33, 33, 5,  69.00, 'C+', 'Pattern applied correctly; unit tests incomplete.',         '2026-10-21 14:15:00'),
    (34, 34, 5,  93.00, 'A',  'Clean interface segregation and comprehensive UML.',        '2026-10-21 14:40:00'),
    (35, 35, 5,  86.00, 'A-', 'Well-decoupled strategy classes.',                          '2026-10-21 15:05:00'),
    (36, 36, 5,  90.00, 'A',  'Compact multi-stage image and clean Compose healthchecks.', '2026-11-08 16:20:00'),
    (37, 37, 6,  47.00, 'A',  'Clear fact/dimension grain definition.',                    '2026-10-25 11:00:00'),
    (38, 38, 6,  40.00, 'B+', 'Good KPI layout; clarify slowly changing dimensions.',      '2026-10-25 11:30:00'),
    (39, 39, 6,  91.00, 'A',  'Insightful retention cohort query and clear takeaways.',    '2026-12-04 13:10:00'),
    (40, 40, 5,  82.00, 'B+', 'Good CI/CD pipeline design and rollback triggers.',         '2026-12-06 17:00:00');

-- Verification summary counts
SELECT 'departments' AS table_name, COUNT(*) AS row_count FROM departments
UNION ALL SELECT 'instructors', COUNT(*) FROM instructors
UNION ALL SELECT 'students',    COUNT(*) FROM students
UNION ALL SELECT 'courses',     COUNT(*) FROM courses
UNION ALL SELECT 'enrollments', COUNT(*) FROM enrollments
UNION ALL SELECT 'assignments', COUNT(*) FROM assignments
UNION ALL SELECT 'submissions', COUNT(*) FROM submissions
UNION ALL SELECT 'grades',      COUNT(*) FROM grades;
