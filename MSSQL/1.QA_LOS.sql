/* ENACT QA view - QA_LOS (Converted to standardized DQ format)
   v 0.2 - Converted to standardized output schema
   v 0.1 - 20250331 - Darren W Henderson <darren.henderson@uky.edu>

   The following QA measures are calculated:
   LOS.0.1--NULL length of stay
   LOS.0.2--The site may be using NULL to represent 0 day length of stay
   LOS.0.3--LENGTH_OF_STAY differs from a calculated length of stay (based on START_DATE and END_DATE)
   LOS.0.4--LENGTH_OF_STAY differs from a calculated length of stay (based on START_DATE and END_DATE)
   LOS.0.5--START_DATE > END_DATE
   LOS.0.6--END_DATE is future dated

*/

IF OBJECT_ID('QA.LENGTH_OF_STAY_VW', 'V') IS NOT NULL
    DROP VIEW QA.LENGTH_OF_STAY_VW;
GO

CREATE VIEW QA.LENGTH_OF_STAY_VW AS
WITH CTE_LOS_QA AS (
SELECT 
    START_DATE
  , END_DATE
  , DATEDIFF(DD,START_DATE,END_DATE) CALC_LOS
  , LENGTH_OF_STAY
  , TRY_CAST(ABS(DATEDIFF(DD,START_DATE,END_DATE)-LENGTH_OF_STAY) AS BIT) AS CODED_DIFF
  , ABS(DATEDIFF(DD,START_DATE,END_DATE)-LENGTH_OF_STAY) AS CODED_DIFF_NUM_DAYS
  , IIF(DATEDIFF(DD,START_DATE,END_DATE)=0 AND LENGTH_OF_STAY IS NULL,1,0) NULL_AS_ZERO_LOS
FROM DBO.VISIT_DIMENSION
)
-- Check 1: NULL length of stay
SELECT 
    check_name  = 'Length of stay',
    metric_name = 'NULL length of stay',
    severity    = 'WARN',
    numerator   = SUM(CASE WHEN LENGTH_OF_STAY IS NULL THEN 1 ELSE 0 END),
    denominator = COUNT(*),
    pct         = CASE WHEN COUNT(*) = 0 THEN NULL 
                       ELSE CAST(SUM(CASE WHEN LENGTH_OF_STAY IS NULL THEN 1 ELSE 0 END) AS DECIMAL(18,4)) * 100.0 / CAST(COUNT(*) AS DECIMAL(18,4)) END,
    details     = 'Number of records with a null length of stay in VISIT_DIMENSION.LENGTH_OF_STAY',
    sample_keys = CAST(NULL AS VARCHAR(MAX)),
    created_ts  = GETDATE()
FROM CTE_LOS_QA

UNION ALL

-- Check 2: NULL as zero day LOS
SELECT 
    'Length of stay',
    'NULL possibly representing 0-day stay',
    'INFO',
    SUM(NULL_AS_ZERO_LOS),
    COUNT(*),
    CASE WHEN COUNT(*) = 0 THEN NULL 
         ELSE CAST(SUM(NULL_AS_ZERO_LOS) AS DECIMAL(18,4)) * 100.0 / CAST(COUNT(*) AS DECIMAL(18,4)) END,
    'Number of records where START_DATE=END_DATE AND null length of stay is present in VISIT_DIMENSION.LENGTH_OF_STAY',
    CAST(NULL AS VARCHAR(MAX)),
    GETDATE()
FROM CTE_LOS_QA

UNION ALL

-- Check 3: LOS differs from calculated (incidents)
SELECT 
    'Length of stay',
    'LENGTH_OF_STAY differs from calculated (incidents)',
    'WARN',
    SUM(CASE WHEN CODED_DIFF=1 THEN 1 ELSE 0 END),
    COUNT(*),
    CASE WHEN COUNT(*) = 0 THEN NULL 
         ELSE CAST(SUM(CASE WHEN CODED_DIFF=1 THEN 1 ELSE 0 END) AS DECIMAL(18,4)) * 100.0 / CAST(COUNT(*) AS DECIMAL(18,4)) END,
    'Number of records where the length of stay in VISIT_DIMENSION.LENGTH_OF_STAY does not agree with a datediff calculation between START_DATE AND END_DATE',
    CAST(NULL AS VARCHAR(MAX)),
    GETDATE()
FROM CTE_LOS_QA

UNION ALL

-- Check 4: LOS differs from calculated (total days)
SELECT 
    'Length of stay',
    'LENGTH_OF_STAY differs from calculated (total days impact)',
    'WARN',
    SUM(CODED_DIFF_NUM_DAYS),
    SUM(CASE WHEN CODED_DIFF=1 THEN 1 ELSE 0 END),
    NULL, -- percentage not applicable for this metric
    'Sum of total days (absolute difference) where LENGTH_OF_STAY != DATEDIFF(DD,START_DATE,END_DATE). AVG_DIFFERENCE=' + 
        CAST(CAST(1.0*SUM(CODED_DIFF_NUM_DAYS)/NULLIF(SUM(CASE WHEN CODED_DIFF=1 THEN 1 ELSE 0 END),0) AS DECIMAL(18,2)) AS VARCHAR(20)) + ' days',
    CAST(NULL AS VARCHAR(MAX)),
    GETDATE()
FROM CTE_LOS_QA

UNION ALL

-- Check 5: START_DATE > END_DATE
SELECT 
    'Illogical relationships',
    'Visits with START_DATE > END_DATE',
    'ERROR',
    SUM(CASE WHEN START_DATE > END_DATE THEN 1 ELSE 0 END),
    COUNT(*),
    CASE WHEN COUNT(*) = 0 THEN NULL 
         ELSE CAST(SUM(CASE WHEN START_DATE > END_DATE THEN 1 ELSE 0 END) AS DECIMAL(18,4)) * 100.0 / CAST(COUNT(*) AS DECIMAL(18,4)) END,
    'VISIT_DIMENSION.START_DATE > VISIT_DIMENSION.END_DATE. AVG_DIFFERENCE=' + 
        CAST(CAST(AVG(CASE WHEN START_DATE > END_DATE THEN (1.0*DATEDIFF(HH,END_DATE,START_DATE)) ELSE NULL END)/24 AS DECIMAL(18,2)) AS VARCHAR(20)) + 
        ' days, MIN=' + ISNULL(TRY_CONVERT(VARCHAR(100),MIN(CASE WHEN START_DATE > END_DATE THEN START_DATE ELSE NULL END),120),'N/A') +
        ', MAX=' + ISNULL(TRY_CONVERT(VARCHAR(100),MAX(CASE WHEN START_DATE > END_DATE THEN START_DATE ELSE NULL END),120),'N/A'),
    CAST(NULL AS VARCHAR(MAX)),
    GETDATE()
FROM CTE_LOS_QA

UNION ALL

-- Check 6: END_DATE is future dated
SELECT 
    'Future dates',
    'Visits with future END_DATE',
    'ERROR',
    SUM(CASE WHEN END_DATE > GETDATE() THEN 1 ELSE 0 END),
    COUNT(*),
    CASE WHEN COUNT(*) = 0 THEN NULL 
         ELSE CAST(SUM(CASE WHEN END_DATE > GETDATE() THEN 1 ELSE 0 END) AS DECIMAL(18,4)) * 100.0 / CAST(COUNT(*) AS DECIMAL(18,4)) END,
    'VISIT_DIMENSION.END_DATE > GETDATE(). AVG_DIFFERENCE=' + 
        CAST(CAST(AVG(CASE WHEN END_DATE > GETDATE() THEN DATEDIFF(HH,GETDATE(),END_DATE) ELSE NULL END)/24 AS DECIMAL(18,2)) AS VARCHAR(20)) + 
        ' days, MIN=' + ISNULL(TRY_CONVERT(VARCHAR(100),MIN(CASE WHEN END_DATE > GETDATE() THEN END_DATE ELSE NULL END),120),'N/A') +
        ', MAX=' + ISNULL(TRY_CONVERT(VARCHAR(100),MAX(CASE WHEN END_DATE > GETDATE() THEN END_DATE ELSE NULL END),120),'N/A'),
    CAST(NULL AS VARCHAR(MAX)),
    GETDATE()
FROM CTE_LOS_QA;
GO


--TESTING
--SELECT * FROM QA.LENGTH_OF_STAY_VW


