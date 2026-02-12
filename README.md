# ENACT Data Quality Dashboard

Data quality validation framework for i2b2 databases in the ENACT network.

## Overview

This repository provides a comprehensive suite of SQL Server views that assess data quality across multiple dimensions:
- **Temporal plausibility** - Facts occurring outside logical time boundaries
- **Referential integrity** - Orphaned foreign keys and mapping issues
- **Logical consistency** - Start/end date validation, life bounds checking
- **Domain completeness** - Missing diagnosis or procedure facts
- **Future dating** - Records dated after data extraction

All checks are SQL Server 2012+ compatible and return standardized metrics (numerator, denominator, percentage, severity, sample keys).

## Installation

### Prerequisites
- SQL Server 2012 or later
- i2b2 database with standard tables: `observation_fact`, `patient_dimension`, `visit_dimension`
- Appropriate database permissions to create tables, views, and stored procedures

### Deployment Steps

1. **Create configuration tables**
   ```sql
   :r MSSQL/0.CreateConfigTables.sql
   ```
   Creates:
   - `dbo.dq_config` - Runtime configuration parameters
   - `dbo.dq_domain_pattern` - DIAG/PROC concept patterns

2. **Create configuration stored procedure**
   ```sql
   :r MSSQL/0.CreateConfigProcedure.sql
   ```
   Creates `dbo.usp_dq_set_config` for easy configuration updates

3. **Create QA schema and metadata** (if needed)
   ```sql
   :r MSSQL/0.CreateSchemaObjects.sql
   :r MSSQL/0.QA_ACT_V41_DEM-CalculatedFieldMetadata.sql
   ```

4. **Deploy quality check views**
   ```sql
   -- Original QA checks
   :r MSSQL/1.QA_LOS.sql
   :r MSSQL/1.QA_PATIENT_AGE.sql
   
   -- New DQ checks (files 2-10)
   :r MSSQL/2.QA_TEMPORAL_FACTS_AFTER_DEATH.sql
   :r MSSQL/3.QA_FUTURE_DATES.sql
   :r MSSQL/4.QA_ILLOGICAL_RELATIONSHIPS.sql
   :r MSSQL/5.QA_TEMPORAL_BEFORE_BIRTH.sql
   :r MSSQL/6.QA_START_BEFORE_END.sql
   :r MSSQL/7.QA_ORPHAN_KEYS.sql
   :r MSSQL/8.QA_ENCOUNTER_MAPPING.sql
   :r MSSQL/9.QA_FACTS_OUTSIDE_VISIT_BOUNDS.sql
   :r MSSQL/10.QA_DOMAIN_COMPLETENESS.sql
   ```

5. **Create dashboard views**
   ```sql
   :r MSSQL/98.DQ_MASTER_DASHBOARD.sql  -- dbo.v_dq_all_checks
   :r MSSQL/99.QUALITY_DASHBOARD.sql    -- QA.QUALITY_DASHBOARD
   ```

## Configuration

### Setting Configuration Parameters

```sql
-- Update configuration
EXEC dbo.usp_dq_set_config 
    @extract_date = '2026-02-12',      -- Date of data extraction
    @death_grace_days = 30,            -- Grace period after death for valid records
    @sample_n = 20;                    -- Number of sample keys to return

-- View current configuration
SELECT * FROM dbo.dq_config WHERE config_id = 1;
```

### Customizing Domain Patterns

The `dbo.dq_domain_pattern` table defines concept code patterns for diagnosis and procedure completeness checks:

```sql
-- View current patterns
SELECT * FROM dbo.dq_domain_pattern ORDER BY domain_name, sort_order;

-- Add custom pattern
INSERT INTO dbo.dq_domain_pattern(domain_name, like_pattern, sort_order)
VALUES ('DIAG', 'SNOMED:%', 40);

-- Disable a pattern
UPDATE dbo.dq_domain_pattern 
SET is_enabled = 0 
WHERE domain_name = 'PROC' AND like_pattern = 'HCPCS:%';
```

## Usage

### Query All DQ Checks

```sql
-- Option 1: New DQ checks only (standardized schema)
SELECT * 
FROM dbo.v_dq_all_checks 
ORDER BY check_name, metric_name;

-- Option 2: All checks including original QA views
SELECT * 
FROM QA.QUALITY_DASHBOARD
ORDER BY check_name, metric_name;
```

### Filter by Severity

```sql
SELECT * 
FROM dbo.v_dq_all_checks 
WHERE severity = 'ERROR'
ORDER BY pct DESC;
```

### Example Output

| check_name | metric_name | severity | numerator | denominator | pct | details | sample_keys | created_ts |
|------------|-------------|----------|-----------|-------------|-----|---------|-------------|------------|
| Temporal plausibility | Facts before birth_date | ERROR | 127 | 1000000 | 0.0127 | observation_fact.start_date < patient_dimension.birth_date | 1001,1023,1045,... | 2026-02-12 14:30:00 |
| Orphan keys | Facts with patient_num not in patient_dimension | ERROR | 0 | 1000000 | 0.0000 | observation_fact.patient_num missing from patient_dimension | NULL | 2026-02-12 14:30:00 |

## Quality Check Categories

### 1. Temporal Plausibility (3 checks)
- Facts before birth date (ERROR)
- Facts after death + grace period (WARN)
- Visits/facts outside patient life bounds (ERROR)

### 2. Start-Before-End (2 checks)
- Visits where end_date < start_date (ERROR)
- Facts where end_date < start_date (ERROR)

### 3. Orphan Keys (2 checks)
- Facts with missing patient_num (ERROR)
- Facts with missing encounter_num (ERROR)

### 4. Encounter Mapping (2 checks)
- Encounters mapping to >1 patient in visit_dimension (ERROR)
- Encounters mapping to >1 patient in observation_fact (ERROR)

### 5. Future Dates (2 checks)
- Visits with start_date > extract_date (WARN)
- Facts with start_date > extract_date (WARN)

### 6. Illogical Relationships (3 checks)
- Visits outside patient life bounds (ERROR)
- Facts outside patient life bounds (ERROR)
- Facts outside visit time bounds (WARN)

### 7. Domain Completeness (3 metrics)
- Patients missing DIAG-like facts (WARN)
- Patients missing PROC-like facts (WARN)
- Patients missing BOTH (ERROR)

## SQL Server 2012 Compatibility

All views use the **CROSS JOIN pattern** to avoid subqueries inside aggregate functions, which are not supported in SQL Server 2012:

```sql
-- ❌ BROKEN in SQL Server 2012
SUM(CASE WHEN date > (SELECT cfg_date FROM cfg) THEN 1 END)

-- ✅ FIXED with CROSS JOIN
FROM table
CROSS JOIN cfg
...
SUM(CASE WHEN date > cfg.cfg_date THEN 1 END)
```

## Troubleshooting

### No results returned
- Check that `dbo.dq_config` has a row with `config_id = 1`
- Verify i2b2 tables are accessible and populated

### Error: "Subquery returned more than 1 value"
- Ensure `dbo.dq_config WHERE config_id = 1` returns exactly one row

### Domain completeness shows 100% missing
- Check `dbo.dq_domain_pattern` is populated
- Verify concept codes in `observation_fact` match the LIKE patterns

## Contributing

This is a development repository for the ENACT network. For issues or enhancements, please contact the ENACT DQ working group.

## License

[Add appropriate license information]
