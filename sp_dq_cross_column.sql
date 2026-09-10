USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE PROCEDURE [dq].[sp_dq_cross_column]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT, @schema_name VARCHAR(128), @table_name VARCHAR(128), @column_a VARCHAR(128),
        @column_b VARCHAR(128), @operator VARCHAR(10), @warning_threshold DECIMAL(5,2),
        @failure_threshold DECIMAL(5,2), @severity_code INT, @significance INT,
        @records_tested INT, @records_passed INT, @records_failed INT, @quality_percentage DECIMAL(5,2),
        @status VARCHAR(20), @sql NVARCHAR(MAX), @start_time DATETIME2, @execution_time_ms INT;

    DECLARE cross_cursor CURSOR FOR
    SELECT c.check_id, c.schema_name, c.table_name,
           pa.parameter_value, pb.parameter_value, UPPER(po.parameter_value),
           t.warning_threshold, t.failure_threshold, c.severity_code, r.significance
    FROM dq.dq_check c
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold t ON c.check_id = t.check_id
    INNER JOIN dq.dq_check_parameters pa ON c.check_id = pa.check_id AND pa.parameter_name = 'COLUMN_A'
    INNER JOIN dq.dq_check_parameters pb ON c.check_id = pb.check_id AND pb.parameter_name = 'COLUMN_B'
    INNER JOIN dq.dq_check_parameters po ON c.check_id = po.check_id AND po.parameter_name = 'OPERATOR'
    WHERE c.active = 1 AND r.rule_code = 'CROSS_COLUMN';

    OPEN cross_cursor;
    FETCH NEXT FROM cross_cursor INTO @check_id, @schema_name, @table_name, @column_a, @column_b,
        @operator, @warning_threshold, @failure_threshold, @severity_code, @significance;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();

            IF @operator NOT IN ('=', '<>', '<', '<=', '>', '>=')
                THROW 50002, 'Unsupported CROSS_COLUMN operator. Allowed: =, <>, <, <=, >, >=.', 1;

            SET @sql = N'
                SELECT
                    @records_tested_out = COUNT(*),
                    @records_passed_out = SUM(CASE
                        WHEN ' + QUOTENAME(@column_a) + N' IS NOT NULL
                         AND ' + QUOTENAME(@column_b) + N' IS NOT NULL
                         AND CONVERT(NVARCHAR(4000), ' + QUOTENAME(@column_a) + N') ' + @operator + N'
                             CONVERT(NVARCHAR(4000), ' + QUOTENAME(@column_b) + N')
                        THEN 1 ELSE 0 END)
                FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N';';

            EXEC sp_executesql @sql,
                N'@records_tested_out INT OUTPUT, @records_passed_out INT OUTPUT',
                @records_tested_out = @records_tested OUTPUT, @records_passed_out = @records_passed OUTPUT;

            SET @records_tested = ISNULL(@records_tested, 0);
            SET @records_passed = ISNULL(@records_passed, 0);
            SET @records_failed = @records_tested - @records_passed;
            SET @quality_percentage = CASE WHEN @records_tested = 0 THEN 0 ELSE CAST(CAST(@records_passed AS DECIMAL(18,4)) / @records_tested AS DECIMAL(5,2)) END;
            SET @status = CASE WHEN @quality_percentage >= @warning_threshold THEN 'PASS' WHEN @quality_percentage >= @failure_threshold THEN 'WARNING' ELSE 'FAIL' END;
            SET @execution_time_ms = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());

            INSERT INTO dq.dq_result (execution_id, check_id, records_tested, records_passed, records_failed, quality_percentage, status, q_weight, execution_time_ms, error_message)
            VALUES (@execution_id, @check_id, @records_tested, @records_passed, @records_failed, @quality_percentage, @status, @severity_code * @significance, @execution_time_ms, NULL);
        END TRY
        BEGIN CATCH
            SET @execution_time_ms = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());
            INSERT INTO dq.dq_result (execution_id, check_id, records_tested, records_passed, records_failed, quality_percentage, status, q_weight, execution_time_ms, error_message)
            VALUES (@execution_id, @check_id, 0, 0, 0, 0, 'ERROR', @severity_code * @significance, @execution_time_ms, ERROR_MESSAGE());
        END CATCH;

        FETCH NEXT FROM cross_cursor INTO @check_id, @schema_name, @table_name, @column_a, @column_b,
            @operator, @warning_threshold, @failure_threshold, @severity_code, @significance;
    END;

    CLOSE cross_cursor;
    DEALLOCATE cross_cursor;
END;
GO
