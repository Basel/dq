/*
    CROSS_TABLE

    Compares a source-table column with a target-table column using a
    configurable key relationship and operator.

    Parameters:
        TARGET_SCHEMA, TARGET_TABLE, TARGET_COLUMN
        SOURCE_KEY_COLUMN, TARGET_KEY_COLUMN
        OPERATOR (=, <>, <, <=, >, >=)

    The source schema/table/column come from dq_check. A source row passes
    when at least one target row exists for its key and no matching target
    row violates the configured comparison.

    NULL source/target values do not satisfy the comparison and are therefore
    treated as failures when a target row exists.
*/
CREATE PROCEDURE [dq].[sp_dq_cross_table]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT, @schema_name VARCHAR(128), @table_name VARCHAR(128), @column_name VARCHAR(128),
        @target_schema VARCHAR(128), @target_table VARCHAR(128), @target_column VARCHAR(128),
        @source_key_column VARCHAR(128), @target_key_column VARCHAR(128), @operator VARCHAR(10),
        @warning_threshold DECIMAL(5,2), @failure_threshold DECIMAL(5,2),
        @severity_code INT, @significance INT, @records_tested INT, @records_passed INT, @records_failed INT,
        @quality_percentage DECIMAL(5,2), @status VARCHAR(20), @sql NVARCHAR(MAX), @start_time DATETIME2,
        @execution_time_ms INT;

    DECLARE cross_table_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT c.check_id, c.schema_name, c.table_name, c.column_name,
           p1.parameter_value, p2.parameter_value, p3.parameter_value,
           p4.parameter_value, p5.parameter_value, p6.parameter_value,
           t.warning_threshold, t.failure_threshold,
           c.severity_code, r.significance
    FROM dq.dq_check c
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold t ON c.check_id = t.check_id
    INNER JOIN dq.dq_check_parameters p1 ON c.check_id = p1.check_id AND p1.parameter_name = 'TARGET_SCHEMA'
    INNER JOIN dq.dq_check_parameters p2 ON c.check_id = p2.check_id AND p2.parameter_name = 'TARGET_TABLE'
    INNER JOIN dq.dq_check_parameters p3 ON c.check_id = p3.check_id AND p3.parameter_name = 'TARGET_COLUMN'
    INNER JOIN dq.dq_check_parameters p4 ON c.check_id = p4.check_id AND p4.parameter_name = 'SOURCE_KEY_COLUMN'
    INNER JOIN dq.dq_check_parameters p5 ON c.check_id = p5.check_id AND p5.parameter_name = 'TARGET_KEY_COLUMN'
    INNER JOIN dq.dq_check_parameters p6 ON c.check_id = p6.check_id AND p6.parameter_name = 'OPERATOR'
    WHERE c.active = 1 AND r.rule_code = 'CROSS_TABLE';

    OPEN cross_table_cursor;
    FETCH NEXT FROM cross_table_cursor INTO
        @check_id, @schema_name, @table_name, @column_name,
        @target_schema, @target_table, @target_column,
        @source_key_column, @target_key_column, @operator,
        @warning_threshold, @failure_threshold, @severity_code, @significance;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();

            IF @operator NOT IN ('=', '<>', '<', '<=', '>', '>=')
                THROW 50004, 'CROSS_TABLE OPERATOR must be one of =, <>, <, <=, >, >=.', 1;

            /*
               Evaluate each source row first. The outer query then aggregates
               the per-row validation result, avoiding aggregate/subquery errors.
               Explicit NULL checks make UNKNOWN comparisons count as failures.
            */
            SET @sql = N'
                WITH RowValidation AS
                (
                    SELECT
                        CASE
                            WHEN EXISTS
                            (
                                SELECT 1
                                FROM ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table) + N' tgt
                                WHERE tgt.' + QUOTENAME(@target_key_column) + N' = src.' + QUOTENAME(@source_key_column) + N'
                            )
                            AND NOT EXISTS
                            (
                                SELECT 1
                                FROM ' + QUOTENAME(@target_schema) + N'.' + QUOTENAME(@target_table) + N' tgt
                                WHERE tgt.' + QUOTENAME(@target_key_column) + N' = src.' + QUOTENAME(@source_key_column) + N'
                                  AND (
                                        src.' + QUOTENAME(@column_name) + N' IS NULL
                                     OR tgt.' + QUOTENAME(@target_column) + N' IS NULL
                                     OR NOT (src.' + QUOTENAME(@column_name) + N' ' + @operator + N' tgt.' + QUOTENAME(@target_column) + N')
                                  )
                            )
                            THEN 1 ELSE 0
                        END AS is_valid
                    FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N' src
                )
                SELECT
                    @records_tested_out = COUNT(*),
                    @records_passed_out = SUM(is_valid)
                FROM RowValidation;';

            EXEC sp_executesql @sql,
                N'@records_tested_out INT OUTPUT, @records_passed_out INT OUTPUT',
                @records_tested_out = @records_tested OUTPUT,
                @records_passed_out = @records_passed OUTPUT;

            SET @records_tested = ISNULL(@records_tested, 0);
            SET @records_passed = ISNULL(@records_passed, 0);
            SET @records_failed = @records_tested - @records_passed;
            SET @quality_percentage = CASE WHEN @records_tested = 0 THEN 0 ELSE CAST(CAST(@records_passed AS DECIMAL(18,4)) / @records_tested AS DECIMAL(5,2)) END;
            SET @status = CASE WHEN @quality_percentage >= @warning_threshold THEN 'PASS' WHEN @quality_percentage >= @failure_threshold THEN 'WARNING' ELSE 'FAIL' END;
            SET @execution_time_ms = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());

            INSERT INTO dq.dq_result
                (execution_id, check_id, records_tested, records_passed, records_failed,
                 quality_percentage, status, q_weight, execution_time_ms, error_message)
            VALUES
                (@execution_id, @check_id, @records_tested, @records_passed, @records_failed,
                 @quality_percentage, @status, @severity_code * @significance, @execution_time_ms, NULL);
        END TRY
        BEGIN CATCH
            SET @execution_time_ms = DATEDIFF(MILLISECOND, @start_time, SYSDATETIME());
            INSERT INTO dq.dq_result
                (execution_id, check_id, records_tested, records_passed, records_failed,
                 quality_percentage, status, q_weight, execution_time_ms, error_message)
            VALUES
                (@execution_id, @check_id, 0, 0, 0, 0, 'ERROR',
                 @severity_code * @significance, @execution_time_ms, ERROR_MESSAGE());
        END CATCH;

        FETCH NEXT FROM cross_table_cursor INTO
            @check_id, @schema_name, @table_name, @column_name,
            @target_schema, @target_table, @target_column,
            @source_key_column, @target_key_column, @operator,
            @warning_threshold, @failure_threshold, @severity_code, @significance;
    END;

    CLOSE cross_table_cursor;
    DEALLOCATE cross_table_cursor;
END;
