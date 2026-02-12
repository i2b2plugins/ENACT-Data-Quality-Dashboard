/* ENACT Data Quality Configuration Tables
   Creates the configuration and domain pattern tables needed for DQ checks
   
   dbo.dq_config - Stores runtime configuration parameters for all DQ views
   dbo.dq_domain_pattern - Defines DIAG/PROC concept patterns for completeness checks
*/

SET NOCOUNT ON;
GO

-- Configuration table (drives "parameters" for all views)
IF OBJECT_ID('dbo.dq_config', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.dq_config (
        config_id         INT NOT NULL CONSTRAINT PK_dq_config PRIMARY KEY,
        extract_date      DATETIME NOT NULL,
        death_grace_days  INT NOT NULL CONSTRAINT DF_dq_config_death_grace DEFAULT (0),
        sample_n          INT NOT NULL CONSTRAINT DF_dq_config_sample DEFAULT (20)
    );

    INSERT INTO dbo.dq_config(config_id, extract_date, death_grace_days, sample_n)
    VALUES (1, GETDATE(), 0, 20);
    
    PRINT 'Created and initialized dbo.dq_config table';
END
ELSE
BEGIN
    PRINT 'dbo.dq_config table already exists';
END
GO

-- Domain pattern table (for "diagnosis-like" and "procedure-like" completeness)
IF OBJECT_ID('dbo.dq_domain_pattern', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.dq_domain_pattern (
        domain_name     VARCHAR(32) NOT NULL,     -- 'DIAG' / 'PROC'
        like_pattern    VARCHAR(128) NOT NULL,    -- e.g. 'ICD10:%'
        is_enabled      BIT NOT NULL CONSTRAINT DF_dq_domain_pattern_enabled DEFAULT (1),
        sort_order      INT NOT NULL CONSTRAINT DF_dq_domain_pattern_sort DEFAULT (100),
        CONSTRAINT PK_dq_domain_pattern PRIMARY KEY (domain_name, like_pattern)
    );
    
    PRINT 'Created dbo.dq_domain_pattern table';
END
ELSE
BEGIN
    PRINT 'dbo.dq_domain_pattern table already exists';
END
GO

-- Populate default domain patterns if table is empty
IF NOT EXISTS (SELECT 1 FROM dbo.dq_domain_pattern)
BEGIN
    INSERT INTO dbo.dq_domain_pattern(domain_name, like_pattern, sort_order)
    VALUES
      ('DIAG', 'ICD9:%',     10),
      ('DIAG', 'ICD10:%',    20),
      ('DIAG', 'DX:%',       30),
      ('PROC', 'CPT:%',      10),
      ('PROC', 'HCPCS:%',    20),
      ('PROC', 'ICD10PCS:%', 30),
      ('PROC', 'PX:%',       40);
      
    PRINT 'Populated default domain patterns';
END
ELSE
BEGIN
    PRINT 'dbo.dq_domain_pattern table already has data';
END
GO

PRINT 'Configuration tables setup complete';
