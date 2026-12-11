# Healthcare Operations Analytics

End-to-end analysis of hospital visits, costs, readmissions, length of stay and imaging use, built with **PostgreSQL**, **Python** and **Power BI** on synthetic patient data.

> **Headline finding:** 30-day readmissions are highly concentrated. **10 patients (3.5% of all inpatients) account for 60% of all readmissions**, and every CT scan in the dataset belongs to just **8 lung cancer patients**.

---

## Questions this project answers

1. **Cost:** Which medical conditions drive the most cost?
2. **Readmissions:** How many patients return to hospital within 30 days, and who are they?
3. **Length of stay:** How long do inpatient stays last, and which conditions make them longer?
4. **Imaging:** How are CT, ultrasound and X-ray being used, and for whom?

---

## Key findings

### Q1: Cost by condition

- **Total cost ≠ cost per visit.** Ambulatory visits cost the most in total because of sheer volume; inpatient stays cost the most per visit.
- **Normal pregnancy is the largest total cost driver** (527 visits, ~$27.1M total) because of volume.
- **Sepsis is rare but the most expensive per visit** (40 visits, ~$113k each), more than twice a pregnancy visit.
- _Decision:_ normal pregnancy is kept in the ranking because it causes real clinical care; social findings (e.g. employment status) are excluded because they are administrative notes, not reasons for care.

### Q2: 30-day readmissions

- **Readmission rate: 35.5%** (613 of 1,728 inpatient stays), roughly double commonly cited real-world benchmarks.
- **Verified by reconciliation:** 613 readmissions + 830 non-readmissions + 285 first stays = 1,728 stays.
- **8 lung cancer patients (2.8% of inpatients)** account for 22% of all stays and 31% of readmissions, through regular ~monthly 1-day admissions (likely scheduled treatment cycles). Excluding them lowers the rate only to **31.6%**.
- **10 patients (3.5% of inpatients) account for 60% of all readmissions.** The rate is driven by a small group of high-utilisation patients, not by the hospital population as a whole.

### Q3: Length of stay

- **94% of inpatient stays (1,624 of 1,728) last exactly 1 day.** Median: 1 day.
- **The mean is misleading:** a single 4,969-day stay (~13.6 years, likely long-term care modelled as one encounter) pushes the average from 1.6 to 4.5 days. Median and distribution are reported instead; stays over 30 days are treated as outliers.
- **Respiratory and clotting conditions drive the longest stays** (~9–10 days): pneumonia, hypoxemia, acute respiratory failure, viral sepsis, deep vein thrombosis and pulmonary embolism.

### Q4: Imaging

| Scan type            | Scans | Patients | Scans per patient |
| -------------------- | ----- | -------- | ----------------- |
| Computed Tomography  | 377   | 8        | ~47               |
| Ultrasound           | 225   | 44       | ~5                |
| Digital Radiography  | 214   | 193      | ~1                |
| Computed Radiography | 104   | 40       | ~2.6              |

- **All 377 CT scans are chest CTs during inpatient stays, for 8 patients, all diagnosed with non-small cell lung cancer.** 7 of the 8 also have anemia.
- **Hypothesis tested and rejected:** COVID-19 was checked as an explanation for the CT cluster; none of the 8 CT patients had a COVID-19 diagnosis.
- Digital X-ray is mostly one scan per patient, consistent with one-off imaging such as suspected fractures.

---

## Data quality issues found and handled

Finding these was a large part of the work, and each one would have silently distorted the results.

| Issue                                                                                        | Impact if missed                                                             | How it was handled                                                                               |
| -------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| **Hidden whitespace in text columns** (`'inpatient'` stored as 15 characters)                | Every text filter returned zero rows                                         | All text values stripped at load time; row totals verified unchanged (61,459 visits)             |
| **Imaging stored as one row per image, not per scan** (a chest CT ≈ 335 rows)                | Chest imaging overstated ~1,000× (81,699 rows vs 244 scans in one breakdown) | Scans counted with `COUNT(DISTINCT id)`                                                          |
| **Social findings and situations recorded as "conditions"** (e.g. employment status, stress) | Non-diseases ranked as top cost drivers                                      | Excluded by SNOMED CT semantic tag `(finding)` / `(situation)`                                   |
| **"History of…" terms** describe past events, not reasons for admission                      | Past surgery ranked as an inpatient cost driver                              | Excluded with `NOT LIKE 'History of%'`                                                           |
| **Small samples** (diagnoses with 1–2 stays)                                                 | Single unusual patients ranked as top drivers                                | Minimum of 5 stays per diagnosis (`HAVING COUNT(*) >= 5`)                                        |
| **Extreme length-of-stay outliers** (up to 4,969 days)                                       | Average stay inflated ~3×                                                    | Median reported; stays > 30 days excluded from per-diagnosis averages                            |
| **One visit can carry several diagnoses**                                                    | Visit costs counted once per diagnosis                                       | Documented: condition-level totals do not add up to total hospital cost                          |
| **No "planned admission" flag** (inpatient descriptions are generic)                         | Scheduled treatment counted as readmissions                                  | Reported as **all-cause** readmission rate; effect of one planned-care group measured separately |

---

## Data

- **Source:** [Synthea](https://synthetichealth.github.io/synthea/), I used synthetic patient data from Synthea (1,163 simulated patients, 1,000 living and 163 who died during the simulation; no real people), loaded it into PostgreSQL with Python, and did the analysis in SQL. A Power BI dashboard is in progress.

- **Privacy:** names, addresses, SSN, passport and driver's licence numbers are dropped at load time, so all analysis runs on pseudonymised patient IDs, as it would under GDPR with real health data.
- **Currency:** Synthea models the US healthcare system, so all costs are in **US dollars**.
- **Tables used:** `patients`, `encounters`, `conditions`, `imaging_studies`, `organizations`, `providers`, `payers`.

### How the tables connect

```
patients ──< encounters ──< conditions
                       └──< imaging_studies
```

Each visit (`encounters`) belongs to a patient; each diagnosis and each scan belongs to a visit.

---

## Tools and techniques

- **PostgreSQL:** joins, CTEs (`WITH`), window functions (`LAG`, `LEAD`, `PARTITION BY`), `CASE WHEN`, `HAVING`, subqueries (`IN` / `NOT IN`), date arithmetic
- **Python (pandas, SQLAlchemy):** data loading and cleaning pipeline
- **Power BI:** interactive dashboard _(in progress)_

---

## Repository structure

```
├── data/raw/              # Synthea CSVs (not committed; download from Synthea)
├── scripts/
│   └── load_data.py       # loads CSVs into PostgreSQL, drops identifiers, cleans text
├── sql/
│   ├── q1_cost_by_condition.sql
│   ├── q2_readmissions.sql
│   ├── q3_length_of_stay.sql
│   └── q4_imaging.sql
├── notebooks/             # exploratory analysis (in progress)
├── dashboard/             # Power BI dashboard (in progress)
└── notes.md               # working notes and findings log
```

---

## How to reproduce

1. Install PostgreSQL and create a database called `synthea`.
2. Download the Synthea 1,000-patient CSV sample and place the files in `data/raw/`.
3. Set up Python:
   ```
   python -m venv .venv
   .venv\Scripts\activate
   pip install pandas sqlalchemy psycopg2-binary
   ```
4. Load the data: `python scripts/load_data.py` (you'll be asked for your PostgreSQL password).
5. Run the queries in `sql/` in pgAdmin or any SQL client.

---

## Limitations and open questions

- Synthea data is synthetic: patterns reflect the simulation's disease models, not real hospital behaviour.
- Planned and unplanned admissions cannot be separated, so readmissions are **all-cause**.
- **Open:** what do the 10 highest-readmission patients have in common?
- **Open:** women have more inpatient stays than men (1,000 vs 728), but men's stays cost almost twice as much on average (~$11,400 vs ~$6,900). Is this driven by childbirth admissions?
- **Open:** two different pneumonia codes show very different stays (10.4 days vs 1.0 day).

---

## Status

- ✅ Data pipeline and cleaning
- ✅ SQL analysis (Q1–Q4)
- 🚧 Python exploratory notebook
- 🚧 Power BI dashboard
