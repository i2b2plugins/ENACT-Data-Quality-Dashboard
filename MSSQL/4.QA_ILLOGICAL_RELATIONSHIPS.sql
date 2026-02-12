/* ENACT QA view - Illogical relationships: Visits/Facts outside patient life bounds
   SQL Server 2012 compatible - uses CROSS JOIN to avoid subqueries in aggregates
   
   These views check for visits and observation facts that occur outside the logical
   bounds of a patient's life (before birth or after death + grace period). These are
   ERROR-level checks as they represent fundamental logical inconsistencies in the data.
*/

IF OBJECT_ID('dbo.v_dq_visits_outside_patient_life', 'V') IS NOT NULL DROP VIEW dbo.v_dq_visits_outside_patient_life;
GO

CREATE VIEW dbo.v_dq_visits_outside_patient_life
AS
WITH cfg AS (
    SELECT death_grace_days FROM dbo.dq_config WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE
                    WHEN v.start_date < p.birth_date
                      OR (p.death_date IS NOT NULL AND v.start_date > DATEADD(DAY, cfg.death_grace_days, p.death_date))
                    THEN 1 ELSE 0 END)
    FROM dbo.visit_dimension v
    JOIN dbo.patient_dimension p ON p.patient_num = v.patient_num
    CROSS JOIN cfg
)
SELECT
    check_name  = 'Illogical relationships',
    metric_name = 'Visits outside patient life bounds',
    severity    = 'ERROR',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'visit start before birth OR after death(+grace)',
    sample_keys = CAST(NULL AS VARCHAR(MAX)),
    created_ts  = GETDATE()
FROM base b;
GO


IF OBJECT_ID('dbo.v_dq_facts_outside_patient_life', 'V') IS NOT NULL DROP VIEW dbo.v_dq_facts_outside_patient_life;
GO

CREATE VIEW dbo.v_dq_facts_outside_patient_life
AS
WITH cfg AS (
    SELECT death_grace_days FROM dbo.dq_config WHERE config_id = 1
),
base AS (
    SELECT
        den = COUNT_BIG(*),
        num = SUM(CASE
                    WHEN f.start_date < p.birth_date
                      OR (p.death_date IS NOT NULL AND f.start_date > DATEADD(DAY, cfg.death_grace_days, p.death_date))
                    THEN 1 ELSE 0 END)
    FROM dbo.observation_fact f
    JOIN dbo.patient_dimension p ON p.patient_num = f.patient_num
    CROSS JOIN cfg
)
SELECT
    check_name  = 'Illogical relationships',
    metric_name = 'Facts outside patient life bounds',
    severity    = 'ERROR',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'fact start before birth OR after death(+grace)',
    sample_keys = CAST(NULL AS VARCHAR(MAX)),
    created_ts  = GETDATE()
FROM base b;
GO
