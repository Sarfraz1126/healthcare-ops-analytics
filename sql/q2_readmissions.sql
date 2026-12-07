-- =====================================================================
-- Q2: 30-day all-cause readmission rate
-- Definition: an inpatient stay is a readmission if it starts 30 days
--             or fewer after the same patient's previous discharge.
-- Headline:   35.5% overall, roughly double typical real-world benchmarks.
--             Readmissions are highly concentrated: 10 patients
--             (3.5% of inpatients) account for 60% of all readmissions.
-- =====================================================================


-- Part 1: overall readmission rate
-- Result: 1,728 stays, 613 readmissions, 35.5%
-- Check:  613 readmissions + 830 non-readmissions + 285 first stays = 1,728
WITH stays AS (
    SELECT patient, start,
           start::date - (LAG(stop) OVER (PARTITION BY patient ORDER BY start))::date
               AS days_since_last_discharge
    FROM encounters
    WHERE encounterclass = 'inpatient'
)
SELECT COUNT(*) AS total_stays,
       SUM(CASE WHEN days_since_last_discharge <= 30 THEN 1 ELSE 0 END) AS readmissions,
       ROUND(100.0 * SUM(CASE WHEN days_since_last_discharge <= 30 THEN 1 ELSE 0 END) / COUNT(*), 1)
           AS readmission_rate_pct
FROM stays;


-- Part 2: stay-level detail (gaps between each patient's stays)
-- Used to inspect individual patients, e.g. 03e502b6: monthly 1-day stays
SELECT patient, start, stop,
       LEAD(start) OVER (PARTITION BY patient ORDER BY start) AS next_start,
       LAG(stop)   OVER (PARTITION BY patient ORDER BY start) AS previous_stop,
       stop::date - start::date AS length_of_stay_days,
       start::date - (LAG(stop) OVER (PARTITION BY patient ORDER BY start))::date
           AS days_since_last_discharge
FROM encounters
WHERE encounterclass = 'inpatient'
ORDER BY patient, start;


-- Part 3: readmission rate EXCLUDING the 8 lung cancer patients
-- Why: these patients have scheduled ~monthly 1-day admissions
--      (likely chemotherapy cycles), not failures of care.
-- Result: 1,341 stays, 424 readmissions, 31.6% (vs 35.5% overall)
-- The 8 patients (2.8% of inpatients) = 387 stays (22%) and 189 readmissions (31%)
WITH stays AS (
    SELECT patient, start,
           start::date - (LAG(stop) OVER (PARTITION BY patient ORDER BY start))::date
               AS days_since_last_discharge
    FROM encounters
    WHERE encounterclass = 'inpatient'
      AND patient NOT IN (
          SELECT DISTINCT patient
          FROM imaging_studies
          WHERE modality_description = 'Computed Tomography'
      )
)
SELECT COUNT(*) AS total_stays,
       SUM(CASE WHEN days_since_last_discharge <= 30 THEN 1 ELSE 0 END) AS readmissions,
       ROUND(100.0 * SUM(CASE WHEN days_since_last_discharge <= 30 THEN 1 ELSE 0 END) / COUNT(*), 1)
           AS readmission_rate_pct
FROM stays;


-- Part 4: which patients have the most readmissions?
-- Result: top 10 patients = 580 stays (34%) and 369 readmissions (60%)
WITH stays AS (
    SELECT patient,
           start::date - (LAG(stop) OVER (PARTITION BY patient ORDER BY start))::date
               AS days_since_last_discharge
    FROM encounters
    WHERE encounterclass = 'inpatient'
)
SELECT LEFT(patient, 8) AS patient_short,
       COUNT(*) AS stays,
       SUM(CASE WHEN days_since_last_discharge <= 30 THEN 1 ELSE 0 END) AS readmissions
FROM stays
GROUP BY patient
ORDER BY readmissions DESC
LIMIT 10;