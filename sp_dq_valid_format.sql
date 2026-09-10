USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
ALTER PROCEDURE [dq].[sp_dq_valid_format]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT,
        @schema_name VARCHAR(128),
        @table_name VARCHAR(128),
        @column_name VARCHAR(128),
        @warning_threshold DECIMAL(5,2),
        @failure_threshold DECIMAL(5,2),
        @format_type VARCHAR(100),
        @severity_code INT,
        @significance INT,
        @q_weight INT,
        @records_tested INT,
        @records_passed INT,
        @records_failed INT,
        @quality_percentage DECIMAL(5,2),
        @status VARCHAR(20),
        @sql NVARCHAR(MAX),
        @start_time DATETIME2,
        @execution_time_ms INT;

    DECLARE format_cursor CURSOR FOR
    SELECT
        c.check_id,
        c.schema_name,
        c.table_name,
        c.column_name,
        t.warning_threshold,
        t.failure_threshold,
        p.parameter_value AS format_type,
        c.severity_code,
        r.significance
    FROM dq.dq_check c
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold t ON c.check_id = t.check_id
    INNER JOIN dq.dq_check_parameters p
        ON c.check_id = p.check_id
        AND p.parameter_name = 'FORMAT_TYPE'
    WHERE c.active = 1
      AND r.rule_code = 'VALID_FORMAT';

    OPEN format_cursor;

    FETCH NEXT FROM format_cursor INTO
        @check_id, @schema_name, @table_name, @column_name,
        @warning_threshold, @failure_threshold, @format_type,
        @severity_code, @significance;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();

            IF @format_type = 'EMAIL'
            BEGIN
                SET @sql = N'
                    SELECT
                        @records_tested_out = COUNT(*),
                        @records_passed_out = SUM(CASE
                            WHEN ' + QUOTENAME(@column_name) + N' IS NOT NULL
                             AND LTRIM(RTRIM(CONVERT(VARCHAR(500), ' + QUOTENAME(@column_name) + N'))) <> ''''
                             AND ' + QUOTENAME(@column_name) + N' LIKE ''%@%.__%''
                             AND ' + QUOTENAME(@column_name) + N' NOT LIKE ''% %''
                            THEN 1 ELSE 0 END)
                    FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N';';
            END
            ELSE IF @format_type = 'NL_POSTCODE'
            BEGIN
                SET @sql = N'
                    SELECT
                        @records_tested_out = COUNT(*),
                        @records_passed_out = SUM(CASE
                            WHEN ' + QUOTENAME(@column_name) + N' LIKE ''[1-9][0-9][0-9][0-9] [A-Z][A-Z]''
                              OR ' + QUOTENAME(@column_name) + N' LIKE ''[1-9][0-9][0-9][0-9][A-Z][A-Z]''
                            THEN 1 ELSE 0 END)
                    FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N';';
            END
            ELSE
            BEGIN
                THROW 50001, 'Unsupported FORMAT_TYPE in dq_check_parameters.', 1;
            END;

            EXEC sp_executesql
                @sql,
                N'@records_tested_out INT OUTPUT, @records_passed_out INT OUTPUT',
                @records_tested_out = @records_tested OUTPUT,
                @records_passed_out = @records_passed OUTPUT;

            SET @records_tested = ISNULL(@records_tested, 0);
            SET @records_passed = ISNULL(@records_passed, 0);
            SET @records_failed = @records_tested - @records_passed;

            IF @records_tested = 0
                SET @quality_percentage = 0;
            ELSE
                SET @quality_percentage = CAST(
                    CAST(@records_passed AS DECIMAL(18,4)) / @records_tested
                    AS DECIMAL(5,2));

            IF @quality_percentage >= @warning_threshold
                SET @status = 'PASS';
            ELSE IF @quality_percentage >= @failure_threshold
                SET @status = 'WARNING';
            ELSE
                SET @status = 'FAIL';

            SET @q_weight = @severity_code * @significance;

            SET @execution_time_ms = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());

            INSERT INTO dq.dq_result (
                execution_id, check_id, records_tested, records_passed,
                records_failed, quality_percentage, status, q_weight,
                execution_time_ms, error_message
            )
            VALUES (
                @execution_id, @check_id, @records_tested, @records_passed,
                @records_failed, @quality_percentage, @status, @q_weight,
                @execution_time_ms, NULL
            );
        END TRY
        BEGIN CATCH
            SET @execution_time_ms = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());

            INSERT INTO dq.dq_result (
                execution_id, check_id, records_tested, records_passed,
                records_failed, quality_percentage, status, q_weight,
                execution_time_ms, error_message
            )
            VALUES (
                @execution_id, @check_id, 0, 0, 0, 0, 'ERROR',
                @severity_code * @significance,
                @execution_time_ms, ERROR_MESSAGE()
            );
        END CATCH;

        FETCH NEXT FROM format_cursor INTO
            @check_id, @schema_name, @table_name, @column_name,
            @warning_threshold, @failure_threshold, @format_type,
            @severity_code, @significance;
    END;

    CLOSE format_cursor;
    DEALLOCATE format_cursor;
END;
