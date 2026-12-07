-- =====================================================================
-- Q4: How is imaging (CT, ultrasound, X-ray) being used?
-- Note: imaging_studies stores one row per IMAGE, not per scan
--       (a chest CT = ~335 rows), so scans are counted with COUNT(DISTINCT id).
-- Key finding: all 377 CT scans are chest CTs during inpatient stays,
--       for 8 patients, all diagnosed with non-small cell lung cancer.
-- =====================================================================


-- Part 1: scans and patients by scan type
-- one row per scan type
-- Result: CT 377 scans / 8 patients (~47 per patient),
--         Ultrasound 225 / 44, Digital Radiography 214 / 193, Computed Radiography 104 / 40
SELECT modality_description,
       COUNT(DISTINCT id)      AS scans,
       COUNT(DISTINCT patient) AS patients
FROM imaging_studies
GROUP BY modality_description
ORDER BY scans DESC;


-- Part 2: CT scans by body part and visit type
-- encounter in imaging_studies points to id in encounters
-- Result: all 377 CT scans = thoracic (chest), all during inpatient stays, 8 patients
SELECT i.bodysite_description,
       e.encounterclass,
       COUNT(DISTINCT i.id)      AS scans,
       COUNT(DISTINCT i.patient) AS patients
FROM imaging_studies i
JOIN encounters e ON i.encounter = e.id
WHERE i.modality_description = 'Computed Tomography'
GROUP BY i.bodysite_description, e.encounterclass
ORDER BY scans DESC;


-- Part 3a: hypothesis check — are the CT patients COVID-19 cases?
-- Result: 0 -> hypothesis rejected
SELECT COUNT(DISTINCT i.patient) AS ct_patients_with_covid
FROM imaging_studies i
JOIN conditions c ON c.patient = i.patient
WHERE i.modality_description = 'Computed Tomography'
  AND c.description = 'COVID-19';


-- Part 3b: which diagnoses do the CT patients have?
-- Result: all 8 have non-small cell lung cancer (stage 1); 7 of 8 have anemia
SELECT c.description,
       COUNT(DISTINCT c.patient) AS patients
FROM conditions c
WHERE c.patient IN (
    SELECT DISTINCT patient
    FROM imaging_studies
    WHERE modality_description = 'Computed Tomography'
)
  AND c.description NOT LIKE '%(finding)%'
  AND c.description NOT LIKE '%(situation)%'
GROUP BY c.description
ORDER BY patients DESC
LIMIT 15;