/*
    VALID_DATE_RANGE

    Checks that configured date values fall between MIN_DATE and MAX_DATE.
    Supports literal dates plus the dynamic MAX_DATE value GETDATE/TODAY.
*/
CREATE PROCEDURE [dq].[sp_5_dq_valid_date_range]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT, @schema_name VARCHAR(128), @table_name VARCHAR(128), @column_name VARCHAR(128),
        @warning_threshold DECIMAL(5,2), @failure_threshold DECIMAL(5,2),
        @min_date VARCHAR(500), @max_date VARCHAR(500), @severity_code INT, @significance INT,
        @records_tested INT, @records_passed INT, @records_failed INT, @quality_percentage DECIMAL(5,2),
        @status VARCHAR(20), @sql NVARCHAR(MAX), @start_time DATETIME2, @execution_time_ms INT;

    DECLARE date_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT c.check_id, c.schema_name, c.table_name, c.column_name,
           t.warning_threshold, t.failure_threshold,
           pmin.parameter_value, pmax.parameter_value,
           c.severity_code, r.significance
    FROM dq.dq_check c
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold t ON c.check_id = t.check_id
    INNER JOIN dq.dq_check_parameters pmin ON c.check_id = pmin.check_id AND pmin.parameter_name = 'MIN_DATE'
    INNER JOIN dq.dq_check_parameters pmax ON c.check_id = pmax.check_id AND pmax.parameter_name = 'MAX_DATE'
    WHERE c.active = 1 AND r.rule_code = 'VALID_DATE_RANGE';

    OPEN date_cursor;
    FETCH NEXT FROM date_cursor INTO @check_id, @schema_name, @table_name, @column_name,
        @warning_threshold, @failure_threshold, @min_date, @max_date, @severity_code, @significance;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();
            SET @sql = N'
                SELECT
                    @records_tested_out = COUNT(*),
                    @records_passed_out = SUM(CASE
                        WHEN TRY_CONVERT(DATE, ' + QUOTENAME(@column_name) + N') IS NOT NULL
                         AND TRY_CONVERT(DATE, ' + QUOTENAME(@column_name) + N') >= TRY_CONVERT(DATE, @min_date_in)
                         AND TRY_CONVERT(DATE, ' + QUOTENAME(@column_name) + N') <=
                             CASE
                                 WHEN UPPER(LTRIM(RTRIM(@max_date_in))) IN (''GETDATE'', ''TODAY'')
                                 THEN CAST(GETDATE() AS DATE)
                                 ELSE TRY_CONVERT(DATE, @max_date_in)
                             END
                        THEN 1 ELSE 0 END)
                FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N';';

            EXEC sp_executesql @sql,
                N'@min_date_in VARCHAR(500), @max_date_in VARCHAR(500), @records_tested_out INT OUTPUT, @records_passed_out INT OUTPUT',
                @min_date_in = @min_date, @max_date_in = @max_date,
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

        FETCH NEXT FROM date_cursor INTO @check_id, @schema_name, @table_name, @column_name,
            @warning_threshold, @failure_threshold, @min_date, @max_date, @severity_code, @significance;
    END;

    CLOSE date_cursor;
    DEALLOCATE date_cursor;
END;
