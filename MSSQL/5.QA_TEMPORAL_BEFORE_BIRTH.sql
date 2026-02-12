/* ENACT QA view - Temporal plausibility: Facts before birth
   SQL Server 2012 compatible - uses CROSS JOIN to avoid subqueries in aggregates
   
   This view checks for observation facts that occur before a patient's birth date,
   which is a critical temporal plausibility error.
*/

IF OBJECT_ID('dbo.v_dq_temporal_facts_before_birth', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_temporal_facts_before_birth;
GO

CREATE VIEW dbo.v_dq_temporal_facts_before_birth
AS
WITH cfg AS (
    SELECT extract_date, death_grace_days, sample_n 
    FROM dbo.dq_config 
    WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE WHEN f.start_date < p.birth_date THEN 1 ELSE 0 END)
    FROM dbo.observation_fact f
    JOIN dbo.patient_dimension p ON p.patient_num = f.patient_num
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
                    JOIN dbo.patient_dimension p ON p.patient_num = f.patient_num
                    CROSS JOIN cfg
                    WHERE f.start_date < p.birth_date
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
SELECT
    check_name  = 'Temporal plausibility',
    metric_name = 'Facts before birth_date',
    severity    = 'ERROR',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL 
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'observation_fact.start_date < patient_dimension.birth_date',
    sample_keys = s.sample_keys,
    created_ts  = GETDATE()
FROM base b 
CROSS JOIN sample s;
GO
