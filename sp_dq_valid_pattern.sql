/*
    VALID_PATTERN

    Generic character-pattern validation.

    Pattern tokens:
      9 = digit
      A = uppercase letter
      X = letter or digit
      any other character = literal

    The comparison is evaluated per row first and aggregated afterwards.
*/
CREATE PROCEDURE [dq].[sp_dq_valid_pattern]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT, @schema_name VARCHAR(128), @table_name VARCHAR(128), @column_name VARCHAR(128),
        @warning_threshold DECIMAL(5,2), @failure_threshold DECIMAL(5,2), @pattern VARCHAR(500),
        @severity_code INT, @significance INT, @records_tested INT, @records_passed INT, @records_failed INT,
        @quality_percentage DECIMAL(5,2), @status VARCHAR(20), @sql NVARCHAR(MAX), @start_time DATETIME2,
        @execution_time_ms INT;

    DECLARE pattern_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT c.check_id, c.schema_name, c.table_name, c.column_name,
           t.warning_threshold, t.failure_threshold, p.parameter_value,
           c.severity_code, r.significance
    FROM dq.dq_check c
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold t ON c.check_id = t.check_id
    INNER JOIN dq.dq_check_parameters p ON c.check_id = p.check_id
        AND p.parameter_name = 'PATTERN'
    WHERE c.active = 1 AND r.rule_code = 'VALID_PATTERN';

    OPEN pattern_cursor;
    FETCH NEXT FROM pattern_cursor INTO @check_id, @schema_name, @table_name, @column_name,
        @warning_threshold, @failure_threshold, @pattern, @severity_code, @significance;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();

            /*
               Validate each row in a derived table. This avoids SQL Server's
               restriction on using a subquery directly inside an aggregate
               expression such as SUM(CASE WHEN EXISTS(...) THEN 1 END).
            */
            SET @sql = N'
                WITH RowValidation AS
                (
                    SELECT
                        CASE
                            WHEN ' + QUOTENAME(@column_name) + N' IS NOT NULL
                             AND LEN(CONVERT(VARCHAR(500), ' + QUOTENAME(@column_name) + N')) = LEN(@pattern_in)
                             AND NOT EXISTS
                             (
                                 SELECT 1
                                 FROM
                                 (
                                     SELECT TOP (500)
                                            ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
                                     FROM sys.all_objects a
                                     CROSS JOIN sys.all_objects b
                                 ) nums
                                 CROSS APPLY
                                 (
                                     SELECT
                                         SUBSTRING(@pattern_in, nums.n, 1) AS p,
                                         SUBSTRING(CONVERT(VARCHAR(500), ' + QUOTENAME(@column_name) + N'), nums.n, 1) AS v
                                 ) x
                                 WHERE nums.n <= LEN(@pattern_in)
                                   AND
                                   (
                                        (x.p = ''9'' AND x.v NOT LIKE ''[0-9]'')
                                     OR (x.p = ''A'' AND x.v COLLATE Latin1_General_100_BIN2 NOT LIKE ''[A-Z]'')
                                     OR (x.p = ''X'' AND x.v COLLATE Latin1_General_100_BIN2 NOT LIKE ''[A-Za-z0-9]'')
                                     OR (x.p NOT IN (''9'',''A'',''X'') AND x.v <> x.p)
                                   )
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
                N'@pattern_in VARCHAR(500), @records_tested_out INT OUTPUT, @records_passed_out INT OUTPUT',
                @pattern_in = @pattern,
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

        FETCH NEXT FROM pattern_cursor INTO @check_id, @schema_name, @table_name, @column_name,
            @warning_threshold, @failure_threshold, @pattern, @severity_code, @significance;
    END;

    CLOSE pattern_cursor;
    DEALLOCATE pattern_cursor;
END;
