/* ENACT QA view - Temporal plausibility: Facts after death + grace period
   SQL Server 2012 compatible - uses CROSS JOIN to avoid subqueries in aggregates
   
   This view checks for observation facts that occur after a patient's death date
   plus a configurable grace period. This is a temporal plausibility check that
   identifies data quality issues where clinical facts are recorded beyond a
   reasonable timeframe after death.
*/

IF OBJECT_ID('dbo.v_dq_temporal_facts_after_death_grace', 'V') IS NOT NULL
    DROP VIEW dbo.v_dq_temporal_facts_after_death_grace;
GO

CREATE VIEW dbo.v_dq_temporal_facts_after_death_grace
AS
WITH cfg AS (
    SELECT extract_date, death_grace_days, sample_n
    FROM dbo.dq_config
    WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE
                    WHEN p.death_date IS NOT NULL
                     AND f.start_date > DATEADD(DAY, cfg.death_grace_days, p.death_date)
                    THEN 1 ELSE 0 END)
    FROM dbo.observation_fact f
    JOIN dbo.patient_dimension p ON p.patient_num = f.patient_num
    CROSS JOIN cfg
    WHERE 1=1  -- Already has CROSS JOIN, this is correct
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
                    WHERE p.death_date IS NOT NULL
                      AND f.start_date > DATEADD(DAY, cfg.death_grace_days, p.death_date)
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
SELECT
    check_name  = 'Temporal plausibility',
    metric_name = 'Facts after death_date + grace',
    severity    = 'WARN',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'observation_fact.start_date > patient_dimension.death_date (+grace)',
    sample_keys = s.sample_keys,
    created_ts  = GETDATE()
FROM base b
CROSS JOIN sample s;
GO
