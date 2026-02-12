/* ENACT QA view - Start-before-end checks
   SQL Server 2012 compatible - uses CROSS JOIN to avoid subqueries in aggregates
   
   These views check for records where end_date < start_date, which is logically impossible.
*/

IF OBJECT_ID('dbo.v_dq_start_before_end_visits', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_start_before_end_visits;
GO

CREATE VIEW dbo.v_dq_start_before_end_visits
AS
WITH cfg AS (
    SELECT sample_n FROM dbo.dq_config WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE WHEN end_date IS NOT NULL AND start_date IS NOT NULL 
                       AND end_date < start_date THEN 1 ELSE 0 END)
    FROM dbo.visit_dimension
    CROSS JOIN cfg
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
                    FROM dbo.visit_dimension
                    CROSS JOIN cfg
                    WHERE end_date IS NOT NULL AND start_date IS NOT NULL AND end_date < start_date
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
SELECT
    check_name  = 'Start-before-end',
    metric_name = 'Visits with end_date < start_date',
    severity    = 'ERROR',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL 
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'visit_dimension where end_date < start_date',
    sample_keys = s.sample_keys,
    created_ts  = GETDATE()
FROM base b 
CROSS JOIN sample s;
GO


IF OBJECT_ID('dbo.v_dq_start_before_end_facts', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_start_before_end_facts;
GO

CREATE VIEW dbo.v_dq_start_before_end_facts
AS
WITH cfg AS (
    SELECT sample_n FROM dbo.dq_config WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE WHEN end_date IS NOT NULL AND start_date IS NOT NULL 
                       AND end_date < start_date THEN 1 ELSE 0 END)
    FROM dbo.observation_fact
    CROSS JOIN cfg
),
sample AS (
    SELECT sample_keys =
        STUFF((
            SELECT ',' + CAST(x.patient_num AS VARCHAR(50))
            FROM (
                SELECT DISTINCT patient_num
                FROM (
                    SELECT patient_num,
                           ROW_NUMBER() OVER (ORDER BY patient_num) AS rn,
                           cfg.sample_n
                    FROM dbo.observation_fact
                    CROSS JOIN cfg
                    WHERE end_date IS NOT NULL AND start_date IS NOT NULL AND end_date < start_date
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
SELECT
    check_name  = 'Start-before-end',
    metric_name = 'Facts with end_date < start_date',
    severity    = 'ERROR',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL 
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'observation_fact where end_date < start_date',
    sample_keys = s.sample_keys,
    created_ts  = GETDATE()
FROM base b 
CROSS JOIN sample s;
GO
