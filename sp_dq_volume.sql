USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/*
    VOLUME

    Validates table row count against an optional minimum and/or maximum.
    MIN_ROWS and MAX_ROWS are configured in dq_check_parameters.

    This is a table-level check, so one logical record is tested:
        1 = row count satisfies the configured limits
        0 = row count is outside the limits

    quality_percentage therefore becomes 1.00 or 0.00.
    q_weight = severity_code * significance.
    Severity: Low=1, Medium=2, High=3, Critical=4.
    Significance ranges from 1 to 5.
*/
CREATE PROCEDURE [dq].[sp_dq_volume]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @check_id INT,@schema_name VARCHAR(128),@table_name VARCHAR(128),@min_rows BIGINT,@max_rows BIGINT,
            @warning_threshold DECIMAL(5,2),@failure_threshold DECIMAL(5,2),@severity_code INT,@significance INT,
            @records_tested INT,@records_passed INT,@records_failed INT,@quality_percentage DECIMAL(5,2),@status VARCHAR(20),
            @sql NVARCHAR(MAX),@row_count BIGINT,@start_time DATETIME2,@execution_time_ms INT;

    -- Select active volume checks with at least one configured row-count boundary.
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT ch.check_id,ch.schema_name,ch.table_name,
           TRY_CONVERT(BIGINT,p1.parameter_value),TRY_CONVERT(BIGINT,p2.parameter_value),
           th.warning_threshold,th.failure_threshold,ch.severity_code,r.significance
    FROM dq.dq_check ch
    INNER JOIN dq.dq_rule r ON ch.rule_id=r.rule_id
    INNER JOIN dq.dq_threshold th ON ch.check_id=th.check_id
    LEFT JOIN dq.dq_check_parameters p1 ON ch.check_id=p1.check_id AND p1.parameter_name='MIN_ROWS'
    LEFT JOIN dq.dq_check_parameters p2 ON ch.check_id=p2.check_id AND p2.parameter_name='MAX_ROWS'
    WHERE ch.active=1 AND r.rule_code='VOLUME' AND (p1.parameter_value IS NOT NULL OR p2.parameter_value IS NOT NULL);

    OPEN c;
    FETCH NEXT FROM c INTO @check_id,@schema_name,@table_name,@min_rows,@max_rows,@warning_threshold,@failure_threshold,@severity_code,@significance;
    WHILE @@FETCH_STATUS=0
    BEGIN
        BEGIN TRY
            SET @start_time=SYSDATETIME();

            -- Count the target table and evaluate it against the configured boundaries.
            SET @sql=N'SELECT @rc=COUNT_BIG(1) FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N';';
            EXEC sp_executesql @sql,N'@rc BIGINT OUTPUT',@rc=@row_count OUTPUT;
            SET @row_count=ISNULL(@row_count,0);
            SET @records_tested=1;
            SET @records_passed=CASE WHEN (@min_rows IS NULL OR @row_count>=@min_rows) AND (@max_rows IS NULL OR @row_count<=@max_rows) THEN 1 ELSE 0 END;
            SET @records_failed=1-@records_passed;
            SET @quality_percentage=CAST(@records_passed AS DECIMAL(5,2));
            SET @status=CASE WHEN @quality_percentage>=@warning_threshold THEN 'PASS' WHEN @quality_percentage>=@failure_threshold THEN 'WARNING' ELSE 'FAIL' END;
            SET @execution_time_ms=DATEDIFF(MILLISECOND,@start_time,SYSDATETIME());
            INSERT INTO dq.dq_result(execution_id,check_id,records_tested,records_passed,records_failed,quality_percentage,status,q_weight,execution_time_ms,error_message)
            VALUES(@execution_id,@check_id,@records_tested,@records_passed,@records_failed,@quality_percentage,@status,@severity_code*@significance,@execution_time_ms,NULL);
        END TRY
        BEGIN CATCH
            -- Capture errors as check results instead of terminating the overall execution.
            SET @execution_time_ms=DATEDIFF(MILLISECOND,@start_time,SYSDATETIME());
            INSERT INTO dq.dq_result(execution_id,check_id,records_tested,records_passed,records_failed,quality_percentage,status,q_weight,execution_time_ms,error_message)
            VALUES(@execution_id,@check_id,0,0,0,0,'ERROR',@severity_code*@significance,@execution_time_ms,ERROR_MESSAGE());
        END CATCH;
        FETCH NEXT FROM c INTO @check_id,@schema_name,@table_name,@min_rows,@max_rows,@warning_threshold,@failure_threshold,@severity_code,@significance;
    END
    CLOSE c;DEALLOCATE c;
END;
GO
