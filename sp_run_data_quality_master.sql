USE [master]
GO
/****** Object:  StoredProcedure [dq].[sp_run_data_quality_master]    Script Date: 10-Sep-26 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dq].[sp_run_data_quality_master]
    @trigger_type VARCHAR(20) = 'MANUAL'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @execution_id INT;

    BEGIN TRY
        INSERT INTO dq.dq_execution (trigger_type)
        VALUES (@trigger_type);

        SET @execution_id = SCOPE_IDENTITY();

        EXEC dq.sp_dq_completeness @execution_id = @execution_id;
        EXEC dq.sp_dq_uniqueness @execution_id = @execution_id;
        EXEC dq.sp_dq_valid_format @execution_id = @execution_id;

        -- Validity rules
        EXEC dq.sp_dq_valid_range @execution_id = @execution_id;
        EXEC dq.sp_dq_valid_date_range @execution_id = @execution_id;
        EXEC dq.sp_dq_valid_allowed_values @execution_id = @execution_id;
        EXEC dq.sp_dq_valid_precision @execution_id = @execution_id;
        EXEC dq.sp_dq_valid_email @execution_id = @execution_id;
        EXEC dq.sp_dq_valid_pattern @execution_id = @execution_id;
        EXEC dq.sp_dq_valid_suffix @execution_id = @execution_id;

        -- Freshness and same-table cross-column rules
        EXEC dq.sp_dq_freshness @execution_id = @execution_id;
        EXEC dq.sp_dq_cross_column @execution_id = @execution_id;

        -- Cross-table and table-level rules
        EXEC dq.sp_dq_cross_table @execution_id = @execution_id;
        EXEC dq.sp_dq_referential @execution_id = @execution_id;
        EXEC dq.sp_dq_accuracy @execution_id = @execution_id;
        EXEC dq.sp_dq_consistency @execution_id = @execution_id;
        EXEC dq.sp_dq_volume @execution_id = @execution_id;
        EXEC dq.sp_dq_schema_drift @execution_id = @execution_id;

        EXEC dq.sp_dq_capture_issues @execution_id = @execution_id;
        EXEC dq.sp_dq_overall @execution_id = @execution_id;

        UPDATE dq.dq_execution
        SET end_time = SYSDATETIME(), status = 'COMPLETED'
        WHERE execution_id = @execution_id;

        SELECT @execution_id AS execution_id;
    END TRY
    BEGIN CATCH
        IF @execution_id IS NOT NULL
        BEGIN
            UPDATE dq.dq_execution
            SET end_time = SYSDATETIME(), status = 'FAILED'
            WHERE execution_id = @execution_id;
        END;

        THROW;
    END CATCH;
END;
GO
