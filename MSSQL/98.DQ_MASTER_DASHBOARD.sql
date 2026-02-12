/* ENACT Data Quality - Master Dashboard View
   
   This view combines ALL data quality checks into a single queryable endpoint.
   It UNIONs all individual DQ check views together.
   
   Usage:
     -- Set configuration first
     EXEC dbo.usp_dq_set_config @extract_date = GETDATE(), @death_grace_days = 30, @sample_n = 20;
     
     -- Query the dashboard
     SELECT * FROM dbo.v_dq_all_checks ORDER BY check_name, metric_name;
*/

IF OBJECT_ID('dbo.v_dq_all_checks', 'V') IS NOT NULL 
    DROP VIEW dbo.v_dq_all_checks;
GO

CREATE VIEW dbo.v_dq_all_checks
AS
-- Temporal plausibility checks
SELECT * FROM dbo.v_dq_temporal_facts_before_birth
UNION ALL SELECT * FROM dbo.v_dq_temporal_facts_after_death_grace

-- Start-before-end checks
UNION ALL SELECT * FROM dbo.v_dq_start_before_end_visits
UNION ALL SELECT * FROM dbo.v_dq_start_before_end_facts

-- Orphan key checks
UNION ALL SELECT * FROM dbo.v_dq_orphan_patient_keys
UNION ALL SELECT * FROM dbo.v_dq_orphan_encounter_keys

-- Encounter mapping checks
UNION ALL SELECT * FROM dbo.v_dq_encounter_multi_patient_visitdim
UNION ALL SELECT * FROM dbo.v_dq_encounter_multi_patient_fact

-- Future date checks
UNION ALL SELECT * FROM dbo.v_dq_future_visits
UNION ALL SELECT * FROM dbo.v_dq_future_facts

-- Illogical relationship checks
UNION ALL SELECT * FROM dbo.v_dq_facts_outside_visit_bounds
UNION ALL SELECT * FROM dbo.v_dq_visits_outside_patient_life
UNION ALL SELECT * FROM dbo.v_dq_facts_outside_patient_life

-- Domain completeness check (returns 3 rows internally)
UNION ALL SELECT * FROM dbo.v_dq_domain_completeness;
GO

PRINT 'Created master dashboard view: dbo.v_dq_all_checks';
PRINT 'This view returns all DQ checks. Query with: SELECT * FROM dbo.v_dq_all_checks ORDER BY check_name, metric_name;';
