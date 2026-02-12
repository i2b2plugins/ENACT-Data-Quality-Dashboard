/* ENACT QA view - Domain completeness
   SQL Server 2012 compatible - uses CROSS JOIN to avoid subqueries in aggregates
   
   This view checks for patients with visits but missing diagnosis-like or
   procedure-like facts, based on concept patterns defined in dq_domain_pattern table.
   
   Returns THREE metrics:
   - Patients missing any DIAG-like facts
   - Patients missing any PROC-like facts  
   - Patients missing BOTH DIAG and PROC facts (most severe)
*/

IF OBJECT_ID('dbo.v_dq_domain_completeness', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_domain_completeness;
GO

CREATE VIEW dbo.v_dq_domain_completeness
AS
WITH cfg AS (
    SELECT sample_n FROM dbo.dq_config WHERE config_id = 1
),
patients_with_visits AS (
    SELECT DISTINCT patient_num
    FROM dbo.visit_dimension
    WHERE patient_num IS NOT NULL
),
diag_patients AS (
    SELECT DISTINCT f.patient_num
    FROM dbo.observation_fact f
    JOIN patients_with_visits pv ON pv.patient_num = f.patient_num
    WHERE EXISTS (
        SELECT 1
        FROM dbo.dq_domain_pattern dp
        WHERE dp.is_enabled = 1
          AND dp.domain_name = 'DIAG'
          AND f.concept_cd LIKE dp.like_pattern
    )
),
proc_patients AS (
    SELECT DISTINCT f.patient_num
    FROM dbo.observation_fact f
    JOIN patients_with_visits pv ON pv.patient_num = f.patient_num
    WHERE EXISTS (
        SELECT 1
        FROM dbo.dq_domain_pattern dp
        WHERE dp.is_enabled = 1
          AND dp.domain_name = 'PROC'
          AND f.concept_cd LIKE dp.like_pattern
    )
),
scored AS (
    SELECT
        pv.patient_num,
        has_diag = CASE WHEN d.patient_num IS NULL THEN 0 ELSE 1 END,
        has_proc = CASE WHEN pr.patient_num IS NULL THEN 0 ELSE 1 END
    FROM patients_with_visits pv
    LEFT JOIN diag_patients d ON d.patient_num = pv.patient_num
    LEFT JOIN proc_patients pr ON pr.patient_num = pv.patient_num
),
agg AS (
    SELECT
        den = COUNT_BIG(*),
        missing_diag = SUM(CASE WHEN has_diag = 0 THEN 1 ELSE 0 END),
        missing_proc = SUM(CASE WHEN has_proc = 0 THEN 1 ELSE 0 END),
        missing_both = SUM(CASE WHEN has_diag = 0 AND has_proc = 0 THEN 1 ELSE 0 END)
    FROM scored
),
sample AS (
    SELECT sample_keys =
        STUFF((
            SELECT ',' + CAST(x.patient_num AS VARCHAR(50))
            FROM (
                SELECT patient_num
                FROM (
                    SELECT patient_num,
                           ROW_NUMBER() OVER (ORDER BY patient_num) AS rn,
                           cfg.sample_n
                    FROM scored
                    CROSS JOIN cfg
                    WHERE has_diag = 0 AND has_proc = 0
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
-- This view returns THREE rows (one per metric) by UNION ALL internally
SELECT
    check_name  = 'Domain completeness',
    metric_name = 'Patients w/ encounters missing any DIAG-like facts',
    severity    = 'WARN',
    numerator   = a.missing_diag,
    denominator = a.den,
    pct         = CASE WHEN a.den=0 THEN NULL 
                       ELSE CAST(a.missing_diag AS DECIMAL(18,4))*100.0/CAST(a.den AS DECIMAL(18,4)) END,
    details     = 'Patients with visits but no DIAG-like concepts (dq_domain_pattern)',
    sample_keys = CAST(NULL AS VARCHAR(MAX)),
    created_ts  = GETDATE()
FROM agg a
UNION ALL
SELECT
    'Domain completeness',
    'Patients w/ encounters missing any PROC-like facts',
    'WARN',
    a.missing_proc,
    a.den,
    CASE WHEN a.den=0 THEN NULL 
         ELSE CAST(a.missing_proc AS DECIMAL(18,4))*100.0/CAST(a.den AS DECIMAL(18,4)) END,
    'Patients with visits but no PROC-like concepts (dq_domain_pattern)',
    CAST(NULL AS VARCHAR(MAX)),
    GETDATE()
FROM agg a
UNION ALL
SELECT
    'Domain completeness',
    'Patients w/ encounters missing BOTH DIAG-like and PROC-like facts',
    'ERROR',
    a.missing_both,
    a.den,
    CASE WHEN a.den=0 THEN NULL 
         ELSE CAST(a.missing_both AS DECIMAL(18,4))*100.0/CAST(a.den AS DECIMAL(18,4)) END,
    'Patients with visits but neither DIAG-like nor PROC-like concepts',
    s.sample_keys,
    GETDATE()
FROM agg a 
CROSS JOIN sample s;
GO
