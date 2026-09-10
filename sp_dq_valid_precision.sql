/*
    VALID_PRECISION

    Checks numeric values and enforces a maximum number of meaningful decimal
    places. Trailing zeroes are ignored, so 12.3400 has 2 decimal places.
*/
CREATE PROCEDURE [dq].[sp_dq_valid_precision]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT, @schema_name VARCHAR(128), @table_name VARCHAR(128), @column_name VARCHAR(128),
        @warning_threshold DECIMAL(5,2), @failure_threshold DECIMAL(5,2), @decimal_places INT,
        @severity_code INT, @significance INT, @records_tested INT, @records_passed INT, @records_failed INT,
        @quality_percentage DECIMAL(5,2), @status VARCHAR(20), @sql NVARCHAR(MAX), @start_time DATETIME2,
        @execution_time_ms INT;

    DECLARE precision_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT c.check_id, c.schema_name, c.table_name, c.column_name,
           t.warning_threshold, t.failure_threshold,
           TRY_CONVERT(INT, p.parameter_value), c.severity_code, r.significance
    FROM dq.dq_check c
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold t ON c.check_id = t.check_id
    INNER JOIN dq.dq_check_parameters p ON c.check_id = p.check_id
        AND p.parameter_name = 'DECIMAL_PLACES'
    WHERE c.active = 1 AND r.rule_code = 'VALID_PRECISION';

    OPEN precision_cursor;
    FETCH NEXT FROM precision_cursor INTO @check_id, @schema_name, @table_name, @column_name,
        @warning_threshold, @failure_threshold, @decimal_places, @severity_code, @significance;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();
            IF @decimal_places IS NULL OR @decimal_places < 0
                THROW 50002, 'DECIMAL_PLACES must be a non-negative integer.', 1;

            SET @sql = N'
                SELECT
                    @records_tested_out = COUNT(*),
                    @records_passed_out = SUM(CASE
                        WHEN TRY_CONVERT(DECIMAL(38,18), ' + QUOTENAME(@column_name) + N') IS NOT NULL
                         AND (
                            CHARINDEX(''.'', CONVERT(VARCHAR(100), TRY_CONVERT(DECIMAL(38,18), ' + QUOTENAME(@column_name) + N'))) = 0
                            OR LEN(
                                REVERSE(
                                    SUBSTRING(
                                        REVERSE(CONVERT(VARCHAR(100), TRY_CONVERT(DECIMAL(38,18), ' + QUOTENAME(@column_name) + N'))),
                                        1,
                                        CHARINDEX(''.'', REVERSE(CONVERT(VARCHAR(100), TRY_CONVERT(DECIMAL(38,18), ' + QUOTENAME(@column_name) + N')))) - 1
                                    )
                                )
                            ) <= @decimal_places_in
                         )
                        THEN 1 ELSE 0 END)
                FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N';';

            /* Simpler and robust precision calculation using numeric multiplication.
               A value passes when rounding it to the configured scale does not change it. */
            SET @sql = N'
                SELECT
                    @records_tested_out = COUNT(*),
                    @records_passed_out = SUM(CASE
                        WHEN TRY_CONVERT(DECIMAL(38,18), ' + QUOTENAME(@column_name) + N') IS NOT NULL
                         AND TRY_CONVERT(DECIMAL(38,18), ' + QUOTENAME(@column_name) + N') =
                             ROUND(TRY_CONVERT(DECIMAL(38,18), ' + QUOTENAME(@column_name) + N'), @decimal_places_in)
                        THEN 1 ELSE 0 END)
                FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N';';

            EXEC sp_executesql @sql,
                N'@decimal_places_in INT, @records_tested_out INT OUTPUT, @records_passed_out INT OUTPUT',
                @decimal_places_in = @decimal_places,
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

        FETCH NEXT FROM precision_cursor INTO @check_id, @schema_name, @table_name, @column_name,
            @warning_threshold, @failure_threshold, @decimal_places, @severity_code, @significance;
    END;

    CLOSE precision_cursor;
    DEALLOCATE precision_cursor;
END;
