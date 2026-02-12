/* ENACT QA view - Encounter mapping checks
   SQL Server 2012 compatible - uses CROSS JOIN to avoid subqueries in aggregates
   
   These views identify encounters that map to multiple different patients,
   which indicates a data integrity problem.
*/

IF OBJECT_ID('dbo.v_dq_encounter_multi_patient_visitdim', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_encounter_multi_patient_visitdim;
GO

CREATE VIEW dbo.v_dq_encounter_multi_patient_visitdim
AS
WITH cfg AS (
    SELECT sample_n FROM dbo.dq_config WHERE config_id = 1
),
multi AS (
    SELECT encounter_num
    FROM dbo.visit_dimension
    GROUP BY encounter_num
    HAVING COUNT(DISTINCT patient_num) > 1
),
base AS (
    SELECT
        den = (SELECT COUNT_BIG(DISTINCT encounter_num) FROM dbo.visit_dimension),
        num = (SELECT COUNT_BIG(*) FROM multi)
),
sample AS (
    SELECT sample_keys =
        STUFF((
            SELECT ',' + CAST(x.encounter_num AS VARCHAR(50))
            FROM (
                SELECT encounter_num
                FROM (
                    SELECT encounter_num,
                           ROW_NUMBER() OVER (ORDER BY encounter_num) AS rn,
                           cfg.sample_n
                    FROM multi
                    CROSS JOIN cfg
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
SELECT
    check_name  = 'Encounter mapping',
    metric_name = 'Encounters mapping to >1 patient in visit_dimension',
    severity    = 'ERROR',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL 
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'visit_dimension GROUP BY encounter_num HAVING COUNT(DISTINCT patient_num) > 1',
    sample_keys = s.sample_keys,
    created_ts  = GETDATE()
FROM base b 
CROSS JOIN sample s;
GO


IF OBJECT_ID('dbo.v_dq_encounter_multi_patient_fact', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_encounter_multi_patient_fact;
GO

CREATE VIEW dbo.v_dq_encounter_multi_patient_fact
AS
WITH cfg AS (
    SELECT sample_n FROM dbo.dq_config WHERE config_id = 1
),
multi AS (
    SELECT encounter_num
    FROM dbo.observation_fact
    WHERE encounter_num IS NOT NULL
    GROUP BY encounter_num
    HAVING COUNT(DISTINCT patient_num) > 1
),
base AS (
    SELECT
        den = (SELECT COUNT_BIG(DISTINCT encounter_num) FROM dbo.observation_fact WHERE encounter_num IS NOT NULL),
        num = (SELECT COUNT_BIG(*) FROM multi)
),
sample AS (
    SELECT sample_keys =
        STUFF((
            SELECT ',' + CAST(x.encounter_num AS VARCHAR(50))
            FROM (
                SELECT encounter_num
                FROM (
                    SELECT encounter_num,
                           ROW_NUMBER() OVER (ORDER BY encounter_num) AS rn,
                           cfg.sample_n
                    FROM multi
                    CROSS JOIN cfg
                ) ranked
                WHERE rn <= sample_n
            ) x
            FOR XML PATH(''), TYPE
        ).value('.', 'VARCHAR(MAX)'), 1, 1, '')
)
SELECT
    check_name  = 'Encounter mapping',
    metric_name = 'Encounters mapping to >1 patient in observation_fact',
    severity    = 'ERROR',
    numerator   = b.num,
    denominator = b.den,
    pct         = CASE WHEN b.den = 0 THEN NULL 
                       ELSE CAST(b.num AS DECIMAL(18,4)) * 100.0 / CAST(b.den AS DECIMAL(18,4)) END,
    details     = 'observation_fact GROUP BY encounter_num HAVING COUNT(DISTINCT patient_num) > 1',
    sample_keys = s.sample_keys,
    created_ts  = GETDATE()
FROM base b 
CROSS JOIN sample s;
GO
