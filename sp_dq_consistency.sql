USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE PROCEDURE [dq].[sp_dq_consistency]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @check_id INT,@schema_name VARCHAR(128),@table_name VARCHAR(128),@column_name VARCHAR(128),
            @other_schema VARCHAR(128),@other_table VARCHAR(128),@other_column VARCHAR(128),@source_key VARCHAR(128),@target_key VARCHAR(128),
            @warning_threshold DECIMAL(5,2),@failure_threshold DECIMAL(5,2),@severity_code INT,@significance INT,
            @records_tested INT,@records_passed INT,@records_failed INT,@quality_percentage DECIMAL(5,2),@status VARCHAR(20),
            @sql NVARCHAR(MAX),@start_time DATETIME2,@execution_time_ms INT;

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT ch.check_id,ch.schema_name,ch.table_name,ch.column_name,
           p1.parameter_value,p2.parameter_value,p3.parameter_value,p4.parameter_value,p5.parameter_value,
           th.warning_threshold,th.failure_threshold,ch.severity_code,r.significance
    FROM dq.dq_check ch
    INNER JOIN dq.dq_rule r ON ch.rule_id=r.rule_id
    INNER JOIN dq.dq_threshold th ON ch.check_id=th.check_id
    INNER JOIN dq.dq_check_parameters p1 ON ch.check_id=p1.check_id AND p1.parameter_name='OTHER_SCHEMA'
    INNER JOIN dq.dq_check_parameters p2 ON ch.check_id=p2.check_id AND p2.parameter_name='OTHER_TABLE'
    INNER JOIN dq.dq_check_parameters p3 ON ch.check_id=p3.check_id AND p3.parameter_name='OTHER_COLUMN'
    INNER JOIN dq.dq_check_parameters p4 ON ch.check_id=p4.check_id AND p4.parameter_name='SOURCE_KEY_COLUMN'
    INNER JOIN dq.dq_check_parameters p5 ON ch.check_id=p5.check_id AND p5.parameter_name='TARGET_KEY_COLUMN'
    WHERE ch.active=1 AND r.rule_code='CONSISTENCY';

    OPEN c;
    FETCH NEXT FROM c INTO @check_id,@schema_name,@table_name,@column_name,@other_schema,@other_table,@other_column,@source_key,@target_key,
        @warning_threshold,@failure_threshold,@severity_code,@significance;
    WHILE @@FETCH_STATUS=0
    BEGIN
        BEGIN TRY
            SET @start_time=SYSDATETIME();
            SET @sql=N'
                SELECT @tested=COUNT(1),
                       @passed=SUM(CASE WHEN TRY_CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@column_name)+N') = TRY_CONVERT(NVARCHAR(4000),o.'+QUOTENAME(@other_column)+N') THEN 1 ELSE 0 END)
                FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                INNER JOIN '+QUOTENAME(@other_schema)+N'.'+QUOTENAME(@other_table)+N' o ON o.'+QUOTENAME(@target_key)+N'=t.'+QUOTENAME(@source_key)+N';';
            EXEC sp_executesql @sql,N'@tested INT OUTPUT,@passed INT OUTPUT',@tested=@records_tested OUTPUT,@passed=@records_passed OUTPUT;
            SET @records_tested=ISNULL(@records_tested,0);SET @records_passed=ISNULL(@records_passed,0);SET @records_failed=@records_tested-@records_passed;
            SET @quality_percentage=CASE WHEN @records_tested=0 THEN 0 ELSE CAST(CAST(@records_passed AS DECIMAL(18,4))/@records_tested AS DECIMAL(5,2)) END;
            SET @status=CASE WHEN @quality_percentage>=@warning_threshold THEN 'PASS' WHEN @quality_percentage>=@failure_threshold THEN 'WARNING' ELSE 'FAIL' END;
            SET @execution_time_ms=DATEDIFF(MILLISECOND,@start_time,SYSDATETIME());
            INSERT INTO dq.dq_result(execution_id,check_id,records_tested,records_passed,records_failed,quality_percentage,status,q_weight,execution_time_ms,error_message)
            VALUES(@execution_id,@check_id,@records_tested,@records_passed,@records_failed,@quality_percentage,@status,@severity_code*@significance,@execution_time_ms,NULL);
        END TRY
        BEGIN CATCH
            SET @execution_time_ms=DATEDIFF(MILLISECOND,@start_time,SYSDATETIME());
            INSERT INTO dq.dq_result(execution_id,check_id,records_tested,records_passed,records_failed,quality_percentage,status,q_weight,execution_time_ms,error_message)
            VALUES(@execution_id,@check_id,0,0,0,0,'ERROR',@severity_code*@significance,@execution_time_ms,ERROR_MESSAGE());
        END CATCH;
        FETCH NEXT FROM c INTO @check_id,@schema_name,@table_name,@column_name,@other_schema,@other_table,@other_column,@source_key,@target_key,
            @warning_threshold,@failure_threshold,@severity_code,@significance;
    END
    CLOSE c;DEALLOCATE c;
END;
GO
