/* ENACT Data Quality Configuration Stored Procedure
   
   usp_dq_set_config - Helper procedure to update DQ configuration parameters
   
   Usage:
     EXEC dbo.usp_dq_set_config
         @extract_date = '2026-02-12',
         @death_grace_days = 30,
         @sample_n = 20;
*/

IF OBJECT_ID('dbo.usp_dq_set_config', 'P') IS NOT NULL
    DROP PROCEDURE dbo.usp_dq_set_config;
GO

CREATE PROCEDURE dbo.usp_dq_set_config
    @extract_date DATETIME = NULL,
    @death_grace_days INT = NULL,
    @sample_n INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    IF @extract_date IS NULL SET @extract_date = GETDATE();

    UPDATE dbo.dq_config
    SET extract_date = COALESCE(@extract_date, extract_date),
        death_grace_days = COALESCE(@death_grace_days, death_grace_days),
        sample_n = COALESCE(@sample_n, sample_n)
    WHERE config_id = 1;
    
    IF @@ROWCOUNT = 0
    BEGIN
        RAISERROR('Config row with config_id=1 not found', 16, 1);
        RETURN;
    END
    
    -- Display updated config
    SELECT config_id, extract_date, death_grace_days, sample_n
    FROM dbo.dq_config
    WHERE config_id = 1;
END
GO

PRINT 'Created procedure dbo.usp_dq_set_config';
