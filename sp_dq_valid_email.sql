USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/*
    VALID_EMAIL

    Validates that values in the configured column have a basic email syntax.
    This checks format only; it does not verify that the mailbox actually exists.

    Result scoring:
        quality_percentage = records_passed / records_tested
        q_weight = severity_code * significance

    Severity mapping: Low=1, Medium=2, High=3, Critical=4.
    Significance ranges from 1 to 5.
*/
CREATE PROCEDURE [dq].[sp_dq_valid_email]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT, @schema_name VARCHAR(128), @table_name VARCHAR(128), @column_name VARCHAR(128),
        @warning_threshold DECIMAL(5,2), @failure_threshold DECIMAL(5,2),
        @severity_code INT, @significance INT, @records_tested INT, @records_passed INT, @records_failed INT,
        @quality_percentage DECIMAL(5,2), @status VARCHAR(20), @sql NVARCHAR(MAX), @start_time DATETIME2,
        @execution_time_ms INT;

    -- Select active checks configured for the VALID_EMAIL rule.
    DECLARE email_cursor CURSOR FOR
    SELECT c.check_id, c.schema_name, c.table_name, c.column_name,
           t.warning_threshold, t.failure_threshold, c.severity_code, r.significance
    FROM dq.dq_check c
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold t ON c.check_id = t.check_id
    WHERE c.active = 1 AND r.rule_code = 'VALID_EMAIL';

    OPEN email_cursor;
    FETCH NEXT FROM email_cursor INTO @check_id, @schema_name, @table_name, @column_name,
        @warning_threshold, @failure_threshold, @severity_code, @significance;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();

            -- Basic email syntax: non-empty, no spaces, contains @ and a dot after it.
            SET @sql = N'
                SELECT
                    @records_tested_out = COUNT(*),
                    @records_passed_out = SUM(CASE
                        WHEN ' + QUOTENAME(@column_name) + N' IS NOT NULL
                         AND LTRIM(RTRIM(CONVERT(VARCHAR(500), ' + QUOTENAME(@column_name) + N'))) <> ''''
                         AND LTRIM(RTRIM(CONVERT(VARCHAR(500), ' + QUOTENAME(@column_name) + N'))) NOT LIKE ''% %''
                         AND LTRIM(RTRIM(CONVERT(VARCHAR(500), ' + QUOTENAME(@column_name) + N'))) LIKE ''%_@_%.__%''
                        THEN 1 ELSE 0 END)
                FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N';';

            EXEC sp_executesql @sql,
                N'@records_tested_out INT OUTPUT, @records_passed_out INT OUTPUT',
                @records_tested_out = @records_tested OUTPUT,
                @records_passed_out = @records_passed OUTPUT;

            SET @records_tested = ISNULL(@records_tested, 0);
            SET @records_passed = ISNULL(@records_passed, 0);
            SET @records_failed = @records_tested - @records_passed;
            SET @quality_percentage = CASE WHEN @records_tested = 0 THEN 0 ELSE CAST(CAST(@records_passed AS DECIMAL(18,4)) / @records_tested AS DECIMAL(5,2)) END;

            -- Thresholds use the same 0-1 ratio scale as quality_percentage.
            SET @status = CASE WHEN @quality_percentage >= @warning_threshold THEN 'PASS' WHEN @quality_percentage >= @failure_threshold THEN 'WARNING' ELSE 'FAIL' END;
            SET @execution_time_ms = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());

            INSERT INTO dq.dq_result (execution_id, check_id, records_tested, records_passed, records_failed, quality_percentage, status, q_weight, execution_time_ms, error_message)
            VALUES (@execution_id, @check_id, @records_tested, @records_passed, @records_failed, @quality_percentage, @status, @severity_code * @significance, @execution_time_ms, NULL);
        END TRY
        BEGIN CATCH
            -- Store execution errors without stopping the remaining checks.
            SET @execution_time_ms = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());
            INSERT INTO dq.dq_result (execution_id, check_id, records_tested, records_passed, records_failed, quality_percentage, status, q_weight, execution_time_ms, error_message)
            VALUES (@execution_id, @check_id, 0, 0, 0, 0, 'ERROR', @severity_code * @significance, @execution_time_ms, ERROR_MESSAGE());
        END CATCH;

        FETCH NEXT FROM email_cursor INTO @check_id, @schema_name, @table_name, @column_name,
            @warning_threshold, @failure_threshold, @severity_code, @significance;
    END;

    CLOSE email_cursor;
    DEALLOCATE email_cursor;
END;
GO
