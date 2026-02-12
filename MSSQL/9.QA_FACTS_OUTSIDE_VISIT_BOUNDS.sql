/* ENACT QA view - Facts outside visit bounds
   SQL Server 2012 compatible - uses CROSS JOIN to avoid subqueries in aggregates
   
   This view checks for observation facts that occur outside their associated
   visit's start and end dates, which may indicate data quality issues.
*/

IF OBJECT_ID('dbo.v_dq_facts_outside_visit_bounds', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_facts_outside_visit_bounds;
GO

CREATE VIEW dbo.v_dq_facts_outside_visit_bounds
AS
WITH cfg AS (
    SELECT sample_n FROM dbo.dq_config WHERE config_id = 1
),
joined AS (
    SELECT 
        f.encounter_num, 
        f.start_date AS fact_start, 
        v.start_date AS visit_start, 
        v.end_date AS visit_end
    FROM dbo.observation_fact f
    JOIN dbo.visit_dimension v ON v.encounter_num = f.encounter_num
    CROSS JOIN cfg
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE WHEN fact_start < visit_start 
                       OR (visit_end IS NOT NULL AND fact_start > visit_end) 
                       THEN 1 ELSE 0 END)
    FROM joined
),
sample AS (
    SELECT sample_keys =
        STUFF((
            SELECT ',' + CAST(x.encounter_num AS VARCHAR(50))
            FROM (
                SELECT DISTINCT encounter_num
                FROM (
                    SELECT encounter_num,
                           ROW_NUMBER() OVER (ORDER BY encounter_num) AS rn,
                          cfg.sample_n
                    FROM joined
                    CROSS JOIN cfg
                    WHERE fact_start < visit_start 
                       OR (visit_end IS NOT NULL AND fact_start > visit_end)
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
SELECT
    check_name  = 'Illogical relationships',
    metric_name = 'Facts outside visit bounds (by start_date)',
    severity    = 'WARN',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL 
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'fact_start < visit_start OR fact_start > visit_end (when end exists)',
    sample_keys = s.sample_keys,
    created_ts  = GETDATE()
FROM base b 
CROSS JOIN sample s;
GO
