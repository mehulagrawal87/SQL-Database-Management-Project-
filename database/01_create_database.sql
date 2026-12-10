-- ============================================================================
-- File:        database/01_create_database.sql
-- Project:     Student Assignment and Grading Management Database
-- Engine:      MySQL 8.0+ (InnoDB, utf8mb4)
-- Description: Initializes the `student_grading_system` schema with full
--              Unicode support and case-insensitive accent-aware collation.
-- ============================================================================

-- Drop existing database only if re-initializing from scratch during setup.
-- Comment out the DROP statement in shared or production-like environments.
DROP DATABASE IF EXISTS student_grading_system;

-- Create the database using utf8mb4 for full Unicode character support
-- (international student names, symbols in feedback, etc.)
CREATE DATABASE IF NOT EXISTS student_grading_system
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

-- Select the database as the active schema for subsequent scripts
USE student_grading_system;

-- Confirm database creation and character set configuration
SELECT
    SCHEMA_NAME              AS database_name,
    DEFAULT_CHARACTER_SET_NAME AS character_set,
    DEFAULT_COLLATION_NAME   AS collation_name
FROM information_schema.SCHEMATA
WHERE SCHEMA_NAME = 'student_grading_system';
