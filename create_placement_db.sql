-- Enable enforcement of foreign-key relationships throughout this script.
PRAGMA foreign_keys = ON;

-- Keep all schema changes together so the database is created atomically.
BEGIN;

-- Defines the academic attachment periods and ensures each period has valid dates.
CREATE TABLE period (
    period_id INTEGER PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    start_date TEXT NOT NULL,
    end_date TEXT NOT NULL,
    CHECK (end_date >= start_date)
);

-- Stores the students who can submit applications and receive placements.
CREATE TABLE student (
    student_id INTEGER PRIMARY KEY,
    registration_no TEXT NOT NULL UNIQUE,
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE
);

-- Stores university lecturer supervisors assigned to placements.
CREATE TABLE lecturer (
    staff_id INTEGER PRIMARY KEY,
    staff_no TEXT NOT NULL UNIQUE,
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE
);

-- Stores host companies that advertise vacancies and employ supervisors.
CREATE TABLE company (
    company_id INTEGER PRIMARY KEY,
    company_name TEXT NOT NULL UNIQUE,
    address TEXT,
    phone TEXT,
    email TEXT
);

-- A company can have multiple contacts, with each contact assigned to one company.
CREATE TABLE company_contact (
    contact_id INTEGER PRIMARY KEY,
    company_id INTEGER NOT NULL,
    first_name TEXT NOT NULL,
    last_name TEXT NOT NULL,
    email TEXT NOT NULL,
    phone TEXT,
    FOREIGN KEY (company_id) REFERENCES company(company_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    UNIQUE (company_id, email)
);

-- Companies advertise vacancies for a specific attachment period.
CREATE TABLE vacancy (
    vacancy_id INTEGER PRIMARY KEY,
    company_id INTEGER NOT NULL,
    title TEXT NOT NULL,
    description TEXT,
    period_id INTEGER NOT NULL,
    slots INTEGER NOT NULL DEFAULT 1 CHECK (slots > 0),
    status TEXT NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'closed', 'filled')),
    FOREIGN KEY (company_id) REFERENCES company(company_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY (period_id) REFERENCES period(period_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

-- Records each student's application to a vacancy.
-- One application status changes to accepted before it can create a placement.
CREATE TABLE application (
    app_id INTEGER PRIMARY KEY,
    student_id INTEGER NOT NULL,
    vacancy_id INTEGER NOT NULL,
    application_date TEXT NOT NULL DEFAULT (date('now')),
    status TEXT NOT NULL DEFAULT 'submitted'
        CHECK (status IN ('submitted', 'accepted', 'rejected', 'withdrawn')),
    FOREIGN KEY (student_id) REFERENCES student(student_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY (vacancy_id) REFERENCES vacancy(vacancy_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    UNIQUE (student_id, vacancy_id)
);

-- The confirmed result of an accepted application.
-- Each student may have only one placement in a given period.
CREATE TABLE placement (
    placement_id INTEGER PRIMARY KEY,
    app_id INTEGER NOT NULL UNIQUE,
    student_id INTEGER NOT NULL,
    vacancy_id INTEGER NOT NULL,
    period_id INTEGER NOT NULL,
    lecturer_staff_id INTEGER NOT NULL,
    host_contact_id INTEGER NOT NULL,
    confirmed_date TEXT NOT NULL DEFAULT (date('now')),
    FOREIGN KEY (app_id) REFERENCES application(app_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY (student_id) REFERENCES student(student_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY (vacancy_id) REFERENCES vacancy(vacancy_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY (period_id) REFERENCES period(period_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY (lecturer_staff_id) REFERENCES lecturer(staff_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    FOREIGN KEY (host_contact_id) REFERENCES company_contact(contact_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    UNIQUE (student_id, period_id)
);

-- Stores supervision activity performed for a placement.
-- Deleting a placement also deletes its related visits.
CREATE TABLE supervision_visit (
    visit_id INTEGER PRIMARY KEY,
    placement_id INTEGER NOT NULL,
    visit_date TEXT NOT NULL,
    visit_type TEXT NOT NULL CHECK (visit_type IN ('physical', 'virtual', 'phone')),
    notes TEXT,
    FOREIGN KEY (placement_id) REFERENCES placement(placement_id)
        ON UPDATE CASCADE ON DELETE CASCADE
);

-- Stores one assessment from the lecturer and one from the host supervisor.
-- The unique constraint permits at most one assessment per assessor type per placement.
CREATE TABLE assessment (
    assess_id INTEGER PRIMARY KEY,
    placement_id INTEGER NOT NULL,
    assessor_type TEXT NOT NULL CHECK (assessor_type IN ('lecturer', 'host')),
    score REAL CHECK (score >= 0 AND score <= 100),
    comments TEXT,
    logbook_status TEXT NOT NULL
        CHECK (logbook_status IN ('not_submitted', 'submitted', 'marked', 'returned')),
    assessed_date TEXT NOT NULL DEFAULT (date('now')),
    FOREIGN KEY (placement_id) REFERENCES placement(placement_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    UNIQUE (placement_id, assessor_type)
);

-- Indexes speed up searches for applications, placements, visits, and assessments.
CREATE INDEX idx_application_student ON application(student_id);
CREATE INDEX idx_application_vacancy ON application(vacancy_id);
CREATE INDEX idx_vacancy_company ON vacancy(company_id);
CREATE INDEX idx_placement_period ON placement(period_id);
CREATE INDEX idx_placement_lecturer ON placement(lecturer_staff_id);
CREATE INDEX idx_visit_placement ON supervision_visit(placement_id);
CREATE INDEX idx_assessment_placement ON assessment(placement_id);

-- Prevent a placement unless it references an accepted application that
-- belongs to the same student and vacancy.
CREATE TRIGGER placement_application_must_be_accepted
BEFORE INSERT ON placement
FOR EACH ROW
WHEN NOT EXISTS (
    SELECT 1
    FROM application a
    WHERE a.app_id = NEW.app_id
      AND a.student_id = NEW.student_id
      AND a.vacancy_id = NEW.vacancy_id
      AND a.status = 'accepted'
)
BEGIN
    SELECT RAISE(ABORT, 'A placement requires an accepted matching application');
END;

-- Ensure the placement period is the same period advertised by the vacancy.
CREATE TRIGGER placement_period_must_match_application_vacancy
BEFORE INSERT ON placement
FOR EACH ROW
WHEN EXISTS (
    SELECT 1
    FROM vacancy v
    WHERE v.vacancy_id = NEW.vacancy_id
      AND v.period_id <> NEW.period_id
)
BEGIN
    SELECT RAISE(ABORT, 'Placement period must match vacancy period');
END;

-- Ensure the host supervisor is a contact employed by the vacancy's company.
CREATE TRIGGER placement_host_must_belong_to_company
BEFORE INSERT ON placement
FOR EACH ROW
WHEN NOT EXISTS (
    SELECT 1
    FROM vacancy v
    JOIN company_contact cc ON cc.company_id = v.company_id
    WHERE v.vacancy_id = NEW.vacancy_id
      AND cc.contact_id = NEW.host_contact_id
)
BEGIN
    SELECT RAISE(ABORT, 'Host supervisor must belong to the vacancy company');
END;

-- Business rule BR8: do not allow the placement's final required visit to be deleted.
CREATE TRIGGER prevent_delete_last_visit
BEFORE DELETE ON supervision_visit
FOR EACH ROW
WHEN (
    SELECT COUNT(*) FROM supervision_visit
    WHERE placement_id = OLD.placement_id
) = 1
BEGIN
    SELECT RAISE(ABORT, 'A placement must retain at least one supervision visit');
END;

-- An assessment must not be recorded until at least one visit exists.
CREATE TRIGGER assessment_requires_visit
BEFORE INSERT ON assessment
FOR EACH ROW
WHEN NOT EXISTS (
    SELECT 1
    FROM supervision_visit
    WHERE placement_id = NEW.placement_id
)
BEGIN
    SELECT RAISE(ABORT, 'A supervision visit is required before assessment');
END;

-- Target query: list students who do not have a confirmed placement.
CREATE VIEW unplaced_students AS
SELECT s.student_id, s.registration_no, s.first_name, s.last_name, s.email
FROM student s
WHERE NOT EXISTS (
    SELECT 1 FROM placement p
    WHERE p.student_id = s.student_id
);

-- Target query: list placements that have no supervision visits recorded.
CREATE VIEW placements_lacking_visits AS
SELECT p.placement_id, s.registration_no, s.first_name, s.last_name,
       c.company_name, p.period_id
FROM placement p
JOIN student s ON s.student_id = p.student_id
JOIN vacancy v ON v.vacancy_id = p.vacancy_id
JOIN company c ON c.company_id = v.company_id
WHERE NOT EXISTS (
    SELECT 1 FROM supervision_visit sv
    WHERE sv.placement_id = p.placement_id
);

-- Target query: rank companies by the number of confirmed student placements.
CREATE VIEW host_company_ranking AS
SELECT c.company_id, c.company_name,
       COUNT(p.placement_id) AS student_count
FROM company c
JOIN vacancy v ON v.company_id = c.company_id
JOIN placement p ON p.vacancy_id = v.vacancy_id
GROUP BY c.company_id, c.company_name
ORDER BY student_count DESC, c.company_name;

-- Commit the complete database creation only after every object is valid.
COMMIT;
