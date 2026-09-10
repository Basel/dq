USE [master]
GO
/****** Object:  StoredProcedure [dq].[sp_run_data_quality_master]    Script Date: 10-Sep-26 12:15:53 PM ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

------------ sp run data quality
ALTER PROCEDURE [dq].[sp_run_data_quality_master]
    @trigger_type VARCHAR(20) = 'MANUAL'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @execution_id INT;

    BEGIN TRY

        --------------------------------------------------------
        -- 1. Create a new DQ execution
        --------------------------------------------------------
        INSERT INTO dq.dq_execution (trigger_type)
        VALUES (@trigger_type);

        SET @execution_id = SCOPE_IDENTITY();

        --------------------------------------------------------
        -- 2. Run completeness checks
        --------------------------------------------------------
        EXEC dq.sp_dq_completeness
            @execution_id = @execution_id;

        --------------------------------------------------------
        -- 3. Run uniqueness checks
        --------------------------------------------------------
        EXEC dq.sp_dq_uniqueness
            @execution_id = @execution_id;

        --------------------------------------------------------
        -- 4. Run valid format checks
        --------------------------------------------------------
        EXEC dq.sp_dq_valid_format
            @execution_id = @execution_id;

        --------------------------------------------------------
        -- 5. Run referential integrity checks
        --    Uncomment when the SP is created
        --------------------------------------------------------
        -- EXEC dq.sp_dq_referential
        --     @execution_id = @execution_id;

        --------------------------------------------------------
        -- 6. Run consistency checks
        --    Uncomment when the SP is created
        --------------------------------------------------------
        -- EXEC dq.sp_dq_consistency
        --     @execution_id = @execution_id;

        --------------------------------------------------------
        -- 7. Capture individual DQ issues
        --------------------------------------------------------
        EXEC dq.sp_dq_capture_issues
            @execution_id = @execution_id;

        --------------------------------------------------------
        -- 8. Calculate overall adjusted DQ
        --    Produces exactly one row in dq.fct_overall
        --    for the current execution.
        --------------------------------------------------------
        EXEC dq.sp_dq_overall
            @execution_id = @execution_id;

        --------------------------------------------------------
        -- 9. Mark execution as completed
        --------------------------------------------------------
        UPDATE dq.dq_execution
        SET
            end_time = SYSDATETIME(),
            status = 'COMPLETED'
        WHERE execution_id = @execution_id;

        --------------------------------------------------------
        -- 10. Return the execution ID
        --------------------------------------------------------
        SELECT @execution_id AS execution_id;

    END TRY
    BEGIN CATCH

        --------------------------------------------------------
        -- Mark execution as failed
        --------------------------------------------------------
        IF @execution_id IS NOT NULL
        BEGIN
            UPDATE dq.dq_execution
            SET
                end_time = SYSDATETIME(),
                status = 'FAILED'
            WHERE execution_id = @execution_id;
        END;

        THROW;

    END CATCH;
END;
GO
