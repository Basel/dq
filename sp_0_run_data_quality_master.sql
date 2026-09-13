CREATE PROCEDURE [dq].[sp_0_run_data_quality_master]
    @trigger_type VARCHAR(20) = 'MANUAL'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @execution_id INT;

    BEGIN TRY
        INSERT INTO dq.dq_execution
        (
            start_time,
            status,
            trigger_type
        )
        VALUES
        (
            SYSDATETIME(),
            'RUNNING',
            @trigger_type
        );

        SET @execution_id = SCOPE_IDENTITY();

        EXEC dq.sp_1_dq_completeness @execution_id = @execution_id;
        EXEC dq.sp_2_dq_uniqueness @execution_id = @execution_id;
        EXEC dq.sp_3_dq_valid_format @execution_id = @execution_id;
        EXEC dq.sp_4_dq_valid_range @execution_id = @execution_id;
        EXEC dq.sp_5_dq_valid_date_range @execution_id = @execution_id;
        EXEC dq.sp_6_dq_valid_allowed_values @execution_id = @execution_id;
        EXEC dq.sp_7_dq_valid_precision @execution_id = @execution_id;
        EXEC dq.sp_8_dq_valid_email @execution_id = @execution_id;
        EXEC dq.sp_9_dq_valid_pattern @execution_id = @execution_id;
        EXEC dq.sp_10_dq_valid_suffix @execution_id = @execution_id;
        EXEC dq.sp_11_dq_freshness @execution_id = @execution_id;
        EXEC dq.sp_12_dq_cross_column @execution_id = @execution_id;
        EXEC dq.sp_13_dq_cross_table @execution_id = @execution_id;
        EXEC dq.sp_14_dq_referential @execution_id = @execution_id;
        EXEC dq.sp_15_dq_accuracy @execution_id = @execution_id;
        EXEC dq.sp_16_dq_consistency @execution_id = @execution_id;
        EXEC dq.sp_17_dq_volume @execution_id = @execution_id;
        EXEC dq.sp_18_dq_schema_drift @execution_id = @execution_id;
        EXEC dq.sp_19_dq_overall @execution_id = @execution_id;
        EXEC dq.sp_20_dq_capture_issues @execution_id = @execution_id;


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
