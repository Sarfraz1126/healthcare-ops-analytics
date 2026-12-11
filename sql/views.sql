-- =====================================================================
-- views.sql : reporting layer for Python and Power BI
--
-- A VIEW is a saved query that behaves like a table. Power BI and the
-- Python notebook read these views instead of the raw tables, so every
-- cleaning rule from Q1-Q4 is applied once, here, and never forgotten.
--
-- Run the whole file once in pgAdmin (nothing highlighted, F5).
-- Re-running is safe: CREATE OR REPLACE overwrites the old view.
-- Then run the CHECKS at the bottom and compare with the expected numbers.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. v_patients : one row per patient (no names, no addresses)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_patients AS
SELECT id                AS patient_id,
       gender,
       county,
       birthdate::date   AS birthdate,
       deathdate::date   AS deathdate,
       CASE WHEN deathdate IS NULL THEN 0 ELSE 1 END AS is_deceased
FROM patients;


-- ---------------------------------------------------------------------
-- 2. v_encounters : one row per visit, with cost and age at the visit
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_encounters AS
WITH base AS (
    SELECT e.id                                   AS encounter_id,
           e.patient                              AS patient_id,
           e.start,
           e.stop,
           e.start::date                          AS visit_date,
           EXTRACT(YEAR FROM e.start)::int        AS visit_year,
           e.encounterclass,
           e.description,
           e.reasondescription,
           e.total_claim_cost,
           e.payer_coverage,
           DATE_PART('year', AGE(e.start, p.birthdate))::int AS age_at_visit
    FROM encounters e
    JOIN patients p ON e.patient = p.id
)
SELECT *,
       CASE
           WHEN age_at_visit < 18 THEN '0-17'
           WHEN age_at_visit < 40 THEN '18-39'
           WHEN age_at_visit < 65 THEN '40-64'
           ELSE '65+'
       END AS age_group
FROM base;


-- ---------------------------------------------------------------------
-- 3. v_inpatient_stays : one row per inpatient stay (Q2 + Q3)
--    is_readmission = 1 if the stay starts <= 30 days after the same
--    patient's previous discharge. First stays have no previous
--    discharge, so they get 0.
--    is_los_outlier = 1 for stays over 30 days (likely long-term care).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_inpatient_stays AS
WITH stays AS (
    SELECT id                                     AS encounter_id,
           patient                                AS patient_id,
           start,
           stop,
           stop::date - start::date               AS los_days,
           start::date - (LAG(stop) OVER (PARTITION BY patient ORDER BY start))::date
                                                  AS days_since_last_discharge,
           total_claim_cost
    FROM encounters
    WHERE encounterclass = 'inpatient'
)
SELECT *,
       CASE WHEN days_since_last_discharge <= 30 THEN 1 ELSE 0 END AS is_readmission,
       CASE WHEN los_days > 30 THEN 1 ELSE 0 END                  AS is_los_outlier
FROM stays;


-- ---------------------------------------------------------------------
-- 4. v_diagnoses : one row per (visit, diagnosis), clinical diagnoses only
--    Removed: social findings, situations and "History of..." terms.
--    Note: one visit can have several diagnoses, so summing visit cost
--    over this view counts that visit once per diagnosis.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_diagnoses AS
SELECT DISTINCT
       encounter    AS encounter_id,
       patient      AS patient_id,
       description  AS diagnosis
FROM conditions
WHERE description NOT LIKE '%(finding)%'
  AND description NOT LIKE '%(situation)%'
  AND description NOT LIKE 'History of%';


-- ---------------------------------------------------------------------
-- 5. v_imaging_studies : one row per SCAN, not per image (Q4)
--    The raw table has one row per image; a chest CT is ~335 rows.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_imaging_studies AS
SELECT id                      AS study_id,
       patient                 AS patient_id,
       encounter               AS encounter_id,
       MIN(date)::date         AS study_date,
       modality_description,
       bodysite_description
FROM imaging_studies
GROUP BY id, patient, encounter, modality_description, bodysite_description;


-- =====================================================================
-- CHECKS : run these one at a time (highlight each) after creating views
-- =====================================================================

-- Check 1: visits. Expected 61,459 (same as the raw encounters table)
SELECT COUNT(*) AS visits FROM v_encounters;

-- Check 2: inpatient stays and readmissions. Expected 1,728 and 613 (Q2)
SELECT COUNT(*) AS stays, SUM(is_readmission) AS readmissions FROM v_inpatient_stays;

-- Check 3: scans. Expected 920 rows (377 + 225 + 214 + 104 from Q4),
--          and rows must equal unique_studies (one row per scan)
SELECT COUNT(*) AS rows, COUNT(DISTINCT study_id) AS unique_studies FROM v_imaging_studies;

-- Check 4: patients. Must equal SELECT COUNT(*) FROM patients
SELECT COUNT(*) AS patients FROM v_patients;

-- Check 5: every visit has an age group (expect no NULL row)
SELECT age_group, COUNT(*) AS visits FROM v_encounters GROUP BY age_group ORDER BY age_group;
