/* ENACT QA view - Orphan key checks
   SQL Server 2012 compatible - uses CROSS JOIN to avoid subqueries in aggregates
   
   These views check for foreign key integrity issues where observation_fact
   references patient_num or encounter_num values that don't exist in dimension tables.
*/

IF OBJECT_ID('dbo.v_dq_orphan_patient_keys', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_orphan_patient_keys;
GO

CREATE VIEW dbo.v_dq_orphan_patient_keys
AS
WITH cfg AS (
    SELECT sample_n FROM dbo.dq_config WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE WHEN p.patient_num IS NULL THEN 1 ELSE 0 END)
    FROM dbo.observation_fact f
    LEFT JOIN dbo.patient_dimension p ON p.patient_num = f.patient_num
    CROSS JOIN cfg
),
sample AS (
    SELECT sample_keys =
        STUFF((
            SELECT ',' + CAST(x.patient_num AS VARCHAR(50))
            FROM (
                SELECT DISTINCT patient_num
                FROM (
                    SELECT f.patient_num,
                           ROW_NUMBER() OVER (ORDER BY f.patient_num) AS rn,
                           cfg.sample_n
                    FROM dbo.observation_fact f
                    LEFT JOIN dbo.patient_dimension p ON p.patient_num = f.patient_num
                    CROSS JOIN cfg
                    WHERE p.patient_num IS NULL
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
SELECT
    check_name  = 'Orphan keys',
    metric_name = 'Facts with patient_num not in patient_dimension',
    severity    = 'ERROR',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL 
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'observation_fact.patient_num missing from patient_dimension',
    sample_keys = s.sample_keys,
    created_ts  = GETDATE()
FROM base b 
CROSS JOIN sample s;
GO


IF OBJECT_ID('dbo.v_dq_orphan_encounter_keys', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_orphan_encounter_keys;
GO

CREATE VIEW dbo.v_dq_orphan_encounter_keys
AS
WITH cfg AS (
    SELECT sample_n FROM dbo.dq_config WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE WHEN f.encounter_num IS NOT NULL AND v.encounter_num IS NULL 
                       THEN 1 ELSE 0 END)
    FROM dbo.observation_fact f
    LEFT JOIN dbo.visit_dimension v ON v.encounter_num = f.encounter_num
    CROSS JOIN cfg
),
sample AS (
    SELECT sample_keys =
        STUFF((
            SELECT ',' + CAST(x.encounter_num AS VARCHAR(50))
            FROM (
                SELECT DISTINCT encounter_num
                FROM (
                    SELECT f.encounter_num,
                           ROW_NUMBER() OVER (ORDER BY f.encounter_num) AS rn,
                           cfg.sample_n
                    FROM dbo.observation_fact f
                    LEFT JOIN dbo.visit_dimension v ON v.encounter_num = f.encounter_num
                    CROSS JOIN cfg
                    WHERE f.encounter_num IS NOT NULL AND v.encounter_num IS NULL
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
SELECT
    check_name  = 'Orphan keys',
    metric_name = 'Facts with encounter_num not in visit_dimension',
    severity    = 'ERROR',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL 
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'observation_fact.encounter_num missing from visit_dimension',
    sample_keys = s.sample_keys,
    created_ts  = GETDATE()
FROM base b 
CROSS JOIN sample s;
GO
