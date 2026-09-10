/*
    VALID_ALLOWED_VALUES

    Checks that values belong to a pipe-delimited configured list.
    Values are trimmed before comparison.
*/
CREATE PROCEDURE [dq].[sp_dq_valid_allowed_values]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT, @schema_name VARCHAR(128), @table_name VARCHAR(128), @column_name VARCHAR(128),
        @warning_threshold DECIMAL(5,2), @failure_threshold DECIMAL(5,2), @allowed_values VARCHAR(500),
        @severity_code INT, @significance INT, @records_tested INT, @records_passed INT, @records_failed INT,
        @quality_percentage DECIMAL(5,2), @status VARCHAR(20), @sql NVARCHAR(MAX), @start_time DATETIME2,
        @execution_time_ms INT;

    DECLARE allowed_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT c.check_id, c.schema_name, c.table_name, c.column_name,
           t.warning_threshold, t.failure_threshold, p.parameter_value,
           c.severity_code, r.significance
    FROM dq.dq_check c
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold t ON c.check_id = t.check_id
    INNER JOIN dq.dq_check_parameters p ON c.check_id = p.check_id
        AND p.parameter_name = 'ALLOWED_VALUES'
    WHERE c.active = 1 AND r.rule_code = 'VALID_ALLOWED_VALUES';

    OPEN allowed_cursor;
    FETCH NEXT FROM allowed_cursor INTO @check_id, @schema_name, @table_name, @column_name,
        @warning_threshold, @failure_threshold, @allowed_values, @severity_code, @significance;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();

            /* Evaluate each row first, then aggregate the validation flags. */
            SET @sql = N'
                WITH RowValidation AS
                (
                    SELECT
                        CASE
                            WHEN EXISTS
                            (
                                SELECT 1
                                FROM STRING_SPLIT(@allowed_values_in, ''|'') a
                                WHERE LTRIM(RTRIM(a.value)) = LTRIM(RTRIM(CONVERT(VARCHAR(500), ' + QUOTENAME(@column_name) + N')))
                            )
                            THEN 1 ELSE 0
                        END AS is_valid
                    FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N'
                )
                SELECT
                    @records_tested_out = COUNT(*),
                    @records_passed_out = SUM(is_valid)
                FROM RowValidation;';

            EXEC sp_executesql @sql,
                N'@allowed_values_in VARCHAR(500), @records_tested_out INT OUTPUT, @records_passed_out INT OUTPUT',
                @allowed_values_in = @allowed_values,
                @records_tested_out = @records_tested OUTPUT,
                @records_passed_out = @records_passed OUTPUT;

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

        FETCH NEXT FROM allowed_cursor INTO @check_id, @schema_name, @table_name, @column_name,
            @warning_threshold, @failure_threshold, @allowed_values, @severity_code, @significance;
    END;

    CLOSE allowed_cursor;
    DEALLOCATE allowed_cursor;
END;
