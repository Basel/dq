/*
    UNIQUENESS

    Checks whether each value in the configured column occurs only once.
    TREAT_NULL_AS_FAILURE controls whether NULL values fail the check.

    quality_percentage uses a 0-1 ratio.
    q_weight = severity_code * significance.
    Severity: Low=1, Medium=2, High=3, Critical=4.
    Significance ranges from 1 to 5.
*/
CREATE PROCEDURE [dq].[sp_2_dq_uniqueness]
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
        @treat_null_as_failure BIT,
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

    DECLARE uniqueness_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT
        c.check_id,
        c.schema_name,
        c.table_name,
        c.column_name,
        t.warning_threshold,
        t.failure_threshold,
        c.severity_code,
        r.significance,
        CASE WHEN p.parameter_value = 'FALSE' THEN 0 ELSE 1 END
    FROM dq.dq_check c
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold t ON c.check_id = t.check_id
    LEFT JOIN dq.dq_check_parameters p
        ON c.check_id = p.check_id
        AND p.parameter_name = 'TREAT_NULL_AS_FAILURE'
    WHERE c.active = 1
      AND r.rule_code = 'UNIQUENESS';

    OPEN uniqueness_cursor;

    FETCH NEXT FROM uniqueness_cursor INTO
        @check_id, @schema_name, @table_name, @column_name,
        @warning_threshold, @failure_threshold,
        @severity_code, @significance, @treat_null_as_failure;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();

            /*
               Window functions cannot be nested directly inside COUNT/SUM.
               Calculate the occurrence count per row first, then aggregate the
               resulting pass/fail flags in an outer query.
            */
            SET @sql = N'
                WITH ValueCounts AS
                (
                    SELECT
                        ' + QUOTENAME(@column_name) + N' AS checked_value,
                        COUNT(*) OVER (PARTITION BY ' + QUOTENAME(@column_name) + N') AS occurrence_count
                    FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N'
                )
                SELECT
                    @records_tested_out = COUNT(*),
                    @records_passed_out = SUM(CASE
                        WHEN ' + CASE WHEN @treat_null_as_failure = 1
                            THEN N'checked_value IS NOT NULL AND occurrence_count = 1'
                            ELSE N'checked_value IS NULL OR occurrence_count = 1'
                        END + N'
                        THEN 1 ELSE 0 END)
                FROM ValueCounts;';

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

        FETCH NEXT FROM uniqueness_cursor INTO
            @check_id, @schema_name, @table_name, @column_name,
            @warning_threshold, @failure_threshold,
            @severity_code, @significance, @treat_null_as_failure;
    END;

    CLOSE uniqueness_cursor;
    DEALLOCATE uniqueness_cursor;
END;
