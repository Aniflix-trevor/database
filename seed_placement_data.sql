-- Sample data for the student industrial attachment placement database.
-- Run with: sqlite3 placement.db < seed_placement_data.sql

PRAGMA foreign_keys = ON;

BEGIN;

-- Academic attachment periods.
INSERT OR IGNORE INTO period (period_id, name, start_date, end_date) VALUES
    (1, '2026 Semester 1', '2026-01-01', '2026-06-30'),
    (2, '2026 Semester 2', '2026-07-01', '2026-12-31');

-- Students, including one who is deliberately left unplaced.
INSERT OR IGNORE INTO student
    (student_id, registration_no, first_name, last_name, email)
VALUES
    (1, 'REG-001', 'Jane', 'Doe', 'jane.doe@example.com'),
    (2, 'REG-002', 'John', 'Smith', 'john.smith@example.com'),
    (3, 'REG-003', 'Alice', 'Kamau', 'alice.kamau@example.com'),
    (4, 'REG-004', 'David', 'Otieno', 'david.otieno@example.com');

-- University lecturer supervisors.
INSERT OR IGNORE INTO lecturer
    (staff_id, staff_no, first_name, last_name, email)
VALUES
    (1, 'LEC-001', 'Mary', 'Wanjiku', 'mary.wanjiku@university.ac.ke'),
    (2, 'LEC-002', 'Peter', 'Njoroge', 'peter.njoroge@university.ac.ke');

-- Host companies.
INSERT OR IGNORE INTO company
    (company_id, company_name, address, phone, email)
VALUES
    (1, 'Acme Technologies', 'Nairobi', '0700000001', 'hr@acme.example'),
    (2, 'Kenya Data Services', 'Nairobi', '0700000002', 'hr@kds.example');

-- Company contacts act as host supervisors.
INSERT OR IGNORE INTO company_contact
    (contact_id, company_id, first_name, last_name, email, phone)
VALUES
    (1, 1, 'Brian', 'Mwangi', 'brian.mwangi@acme.example', '0711111001'),
    (2, 1, 'Faith', 'Njeri', 'faith.njeri@acme.example', '0711111002'),
    (3, 2, 'Samuel', 'Kariuki', 'samuel.kariuki@kds.example', '0711111003');

-- Vacancies are offered for specific attachment periods.
INSERT OR IGNORE INTO vacancy
    (vacancy_id, company_id, title, description, period_id, slots, status)
VALUES
    (1, 1, 'Software Development Intern',
     'Assist in developing internal web applications', 1, 2, 'filled'),
    (2, 1, 'IT Support Intern',
     'Provide first-line technical support', 1, 1, 'filled'),
    (3, 2, 'Data Analyst Intern',
     'Support data collection and reporting', 1, 2, 'filled');

-- Student applications.
INSERT OR IGNORE INTO application
    (app_id, student_id, vacancy_id, application_date, status)
VALUES
    (1, 1, 1, '2026-01-10', 'accepted'),
    (2, 2, 1, '2026-01-11', 'accepted'),
    (3, 3, 3, '2026-01-12', 'accepted'),
    (4, 4, 2, '2026-01-13', 'rejected'),
    (5, 4, 3, '2026-01-14', 'withdrawn');

-- Confirmed placements, each linked to an accepted matching application.
INSERT OR IGNORE INTO placement
    (placement_id, app_id, student_id, vacancy_id, period_id,
     lecturer_staff_id, host_contact_id, confirmed_date)
VALUES
    (1, 1, 1, 1, 1, 1, 1, '2026-01-20'),
    (2, 2, 2, 1, 1, 1, 2, '2026-01-21'),
    (3, 3, 3, 3, 1, 2, 3, '2026-01-22');

-- Recorded supervision visits.
INSERT OR IGNORE INTO supervision_visit
    (visit_id, placement_id, visit_date, visit_type, notes)
VALUES
    (1, 1, '2026-02-15', 'physical', 'Initial progress review completed'),
    (2, 1, '2026-04-15', 'virtual', 'Mid-attachment progress review'),
    (3, 2, '2026-02-18', 'physical', 'Host supervisor introduced available tasks'),
    (4, 3, '2026-02-20', 'phone', 'Confirmed access to reporting tools');

-- Dual assessments and logbook states.
INSERT OR IGNORE INTO assessment
    (assess_id, placement_id, assessor_type, score, comments,
     logbook_status, assessed_date)
VALUES
    (1, 1, 'lecturer', 85.0, 'Good technical progress',
     'marked', '2026-05-10'),
    (2, 1, 'host', 88.0, 'Reliable and professional',
     'marked', '2026-05-11'),
    (3, 2, 'lecturer', 78.0, 'Steady progress',
     'submitted', '2026-05-12'),
    (4, 2, 'host', 82.0, 'Positive contribution to the team',
     'marked', '2026-05-13'),
    (5, 3, 'lecturer', 90.0, 'Excellent analytical work',
     'marked', '2026-05-14'),
    (6, 3, 'host', 87.0, 'Produces accurate reports',
     'returned', '2026-05-15');

COMMIT;
