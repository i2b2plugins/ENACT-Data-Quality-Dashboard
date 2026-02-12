/* ENACT QA view - Future dates in visits and facts
   SQL Server 2012 compatible - uses CROSS JOIN to avoid subqueries in aggregates
   
   These views check for visits and observation facts that have start dates
   occurring after the extract date, which indicates a data quality issue
   (future-dated records that shouldn't exist in the dataset).
*/

IF OBJECT_ID('dbo.v_dq_future_visits', 'V') IS NOT NULL DROP VIEW dbo.v_dq_future_visits;
GO

CREATE VIEW dbo.v_dq_future_visits
AS
WITH cfg AS (
    SELECT extract_date FROM dbo.dq_config WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE WHEN v.start_date > cfg.extract_date THEN 1 ELSE 0 END)
    FROM dbo.visit_dimension v
    CROSS JOIN cfg
)
SELECT
    check_name  = 'Future dates',
    metric_name = 'Visits with start_date > extract_date',
    severity    = 'WARN',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'visit_dimension.start_date > dq_config.extract_date',
    sample_keys = CAST(NULL AS VARCHAR(MAX)),
    created_ts  = GETDATE()
FROM base b;
GO


IF OBJECT_ID('dbo.v_dq_future_facts', 'V') IS NOT NULL DROP VIEW dbo.v_dq_future_facts;
GO

CREATE VIEW dbo.v_dq_future_facts
AS
WITH cfg AS (
    SELECT extract_date FROM dbo.dq_config WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE WHEN f.start_date > cfg.extract_date THEN 1 ELSE 0 END)
    FROM dbo.observation_fact f
    CROSS JOIN cfg
)
SELECT
    check_name  = 'Future dates',
    metric_name = 'Facts with start_date > extract_date',
    severity    = 'WARN',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'observation_fact.start_date > dq_config.extract_date',
    sample_keys = CAST(NULL AS VARCHAR(MAX)),
    created_ts  = GETDATE()
FROM base b;
GO
