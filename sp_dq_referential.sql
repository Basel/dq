/*
    REFERENTIAL_INTEGRITY

    Checks that values in the source column exist in a configured reference
    table/column. NULL source values are treated as valid by this rule; use
    COMPLETENESS separately when NULLs are not allowed.
*/
CREATE PROCEDURE [dq].[sp_dq_referential]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT, @schema_name VARCHAR(128), @table_name VARCHAR(128), @column_name VARCHAR(128),
        @ref_schema VARCHAR(128), @ref_table VARCHAR(128), @ref_column VARCHAR(128),
        @warning_threshold DECIMAL(5,2), @failure_threshold DECIMAL(5,2),
        @severity_code INT, @significance INT, @records_tested INT, @records_passed INT, @records_failed INT,
        @quality_percentage DECIMAL(5,2), @status VARCHAR(20), @sql NVARCHAR(MAX), @start_time DATETIME2,
        @execution_time_ms INT;

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT ch.check_id, ch.schema_name, ch.table_name, ch.column_name,
           p1.parameter_value, p2.parameter_value, p3.parameter_value,
           th.warning_threshold, th.failure_threshold, ch.severity_code, r.significance
    FROM dq.dq_check ch
    INNER JOIN dq.dq_rule r ON ch.rule_id = r.rule_id
    INNER JOIN dq.dq_threshold th ON ch.check_id = th.check_id
    INNER JOIN dq.dq_check_parameters p1 ON ch.check_id = p1.check_id AND p1.parameter_name = 'REF_SCHEMA'
    INNER JOIN dq.dq_check_parameters p2 ON ch.check_id = p2.check_id AND p2.parameter_name = 'REF_TABLE'
    INNER JOIN dq.dq_check_parameters p3 ON ch.check_id = p3.check_id AND p3.parameter_name = 'REF_COLUMN'
    WHERE ch.active = 1 AND r.rule_code = 'REFERENTIAL_INTEGRITY';

    OPEN c;
    FETCH NEXT FROM c INTO @check_id,@schema_name,@table_name,@column_name,@ref_schema,@ref_table,@ref_column,
        @warning_threshold,@failure_threshold,@severity_code,@significance;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @start_time = SYSDATETIME();

            /* Evaluate referential validity per row, then aggregate the flags. */
            SET @sql = N'
                WITH RowValidation AS
                (
                    SELECT
                        CASE
                            WHEN t.' + QUOTENAME(@column_name) + N' IS NULL
                              OR EXISTS
                              (
                                  SELECT 1
                                  FROM ' + QUOTENAME(@ref_schema) + N'.' + QUOTENAME(@ref_table) + N' r
                                  WHERE r.' + QUOTENAME(@ref_column) + N' = t.' + QUOTENAME(@column_name) + N'
                              )
                            THEN 1 ELSE 0
                        END AS is_valid
                    FROM ' + QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name) + N' t
                )
                SELECT
                    @tested = COUNT(*),
                    @passed = SUM(is_valid)
                FROM RowValidation;';

            EXEC sp_executesql @sql,
                N'@tested INT OUTPUT,@passed INT OUTPUT', @tested=@records_tested OUTPUT,@passed=@records_passed OUTPUT;

            SET @records_tested=ISNULL(@records_tested,0);
            SET @records_passed=ISNULL(@records_passed,0);
            SET @records_failed=@records_tested-@records_passed;
            SET @quality_percentage=CASE WHEN @records_tested=0 THEN 0 ELSE CAST(CAST(@records_passed AS DECIMAL(18,4))/@records_tested AS DECIMAL(5,2)) END;
            SET @status=CASE WHEN @quality_percentage>=@warning_threshold THEN 'PASS' WHEN @quality_percentage>=@failure_threshold THEN 'WARNING' ELSE 'FAIL' END;
            SET @execution_time_ms=DATEDIFF(MILLISECOND,@start_time,SYSDATETIME());

            INSERT INTO dq.dq_result(execution_id,check_id,records_tested,records_passed,records_failed,quality_percentage,status,q_weight,execution_time_ms,error_message)
            VALUES(@execution_id,@check_id,@records_tested,@records_passed,@records_failed,@quality_percentage,@status,@severity_code*@significance,@execution_time_ms,NULL);
        END TRY
        BEGIN CATCH
            SET @execution_time_ms=DATEDIFF(MILLISECOND,@start_time,SYSDATETIME());
            INSERT INTO dq.dq_result(execution_id,check_id,records_tested,records_passed,records_failed,quality_percentage,status,q_weight,execution_time_ms,error_message)
            VALUES(@execution_id,@check_id,0,0,0,0,'ERROR',@severity_code*@significance,@execution_time_ms,ERROR_MESSAGE());
        END CATCH;

        FETCH NEXT FROM c INTO @check_id,@schema_name,@table_name,@column_name,@ref_schema,@ref_table,@ref_column,
            @warning_threshold,@failure_threshold,@severity_code,@significance;
    END

    CLOSE c;
    DEALLOCATE c;
END;
