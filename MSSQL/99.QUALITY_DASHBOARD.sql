/* ENACT Quality Dashboard - Combined View
   
   This view combines ALL data quality check views with standardized output:
   - Original QA schema views (QA.LENGTH_OF_STAY_VW, QA.PATIENT_AGE_VW) - converted to standardized format
   - New dbo schema DQ check views (dbo.v_dq_*)
   
   All views now use the same output schema:
   check_name, metric_name, severity, numerator, denominator, pct, details, sample_keys, created_ts
   
   For a subset of only new dbo checks, query: dbo.v_dq_all_checks
*/

IF OBJECT_ID('QA.QUALITY_DASHBOARD', 'V') IS NOT NULL
    DROP VIEW QA.QUALITY_DASHBOARD;
GO

CREATE VIEW QA.QUALITY_DASHBOARD AS
-- Original QA checks (now using standardized output schema)
SELECT * FROM QA.LENGTH_OF_STAY_VW
UNION ALL
SELECT * FROM QA.PATIENT_AGE_VW

-- New DQ checks (standardized output schema)
UNION ALL
SELECT * FROM dbo.v_dq_temporal_facts_before_birth
UNION ALL
SELECT * FROM dbo.v_dq_temporal_facts_after_death_grace
UNION ALL
SELECT * FROM dbo.v_dq_start_before_end_visits
UNION ALL
SELECT * FROM dbo.v_dq_start_before_end_facts
UNION ALL
SELECT * FROM dbo.v_dq_orphan_patient_keys
UNION ALL
SELECT * FROM dbo.v_dq_orphan_encounter_keys
UNION ALL
SELECT * FROM dbo.v_dq_encounter_multi_patient_visitdim
UNION ALL
SELECT * FROM dbo.v_dq_encounter_multi_patient_fact
UNION ALL
SELECT * FROM dbo.v_dq_future_visits
UNION ALL
SELECT * FROM dbo.v_dq_future_facts
UNION ALL
SELECT * FROM dbo.v_dq_facts_outside_visit_bounds
UNION ALL
SELECT * FROM dbo.v_dq_visits_outside_patient_life
UNION ALL
SELECT * FROM dbo.v_dq_facts_outside_patient_life
UNION ALL
SELECT * FROM dbo.v_dq_domain_completeness
