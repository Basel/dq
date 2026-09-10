USE [master]
GO
/****** Object:  StoredProcedure [dq].[sp_dq_uniqueness]    Script Date: 10-Sep-26 12:15:07 PM ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
ALTER   PROCEDURE [dq].[sp_dq_uniqueness]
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

        @records_tested INT,
        @records_passed INT,
        @records_failed INT,

        @quality_percentage DECIMAL(5,2),
        @status VARCHAR(20),

        @sql NVARCHAR(MAX),
        @start_time DATETIME2,
        @execution_time_ms INT;


    ------------------------------------------------------------
    -- Get all active UNIQUENESS checks
    ------------------------------------------------------------

    DECLARE uniqueness_cursor CURSOR FOR

    SELECT
        c.check_id,
        c.schema_name,
        c.table_name,
        c.column_name,
        t.warning_threshold,
        t.failure_threshold,

        CASE
            WHEN p.parameter_value = 'FALSE' THEN 0
            ELSE 1
        END AS treat_null_as_failure

    FROM dq.dq_check c

    INNER JOIN dq.dq_rule r
        ON c.rule_id = r.rule_id

    INNER JOIN dq.dq_threshold t
        ON c.check_id = t.check_id

    LEFT JOIN dq.dq_check_parameters p
        ON c.check_id = p.check_id
        AND p.parameter_name = 'TREAT_NULL_AS_FAILURE'

    WHERE
        c.active = 1
        AND r.rule_code = 'UNIQUENESS';


    OPEN uniqueness_cursor;

    FETCH NEXT FROM uniqueness_cursor
    INTO
        @check_id,
        @schema_name,
        @table_name,
        @column_name,
        @warning_threshold,
        @failure_threshold,
        @treat_null_as_failure;


    ------------------------------------------------------------
    -- Process every uniqueness check
    ------------------------------------------------------------

    WHILE @@FETCH_STATUS = 0
    BEGIN

        BEGIN TRY

            SET @start_time = SYSDATETIME();


            ----------------------------------------------------
            -- Build dynamic SQL
            ----------------------------------------------------

            IF @treat_null_as_failure = 1
            BEGIN

                SET @sql = N'
                    SELECT
                        @records_tested_out = COUNT(*),

                        @records_passed_out =
                            SUM(
                                CASE
                                    WHEN ' + QUOTENAME(@column_name) + N'
                                         IS NOT NULL
                                     AND COUNT(*) OVER (
                                         PARTITION BY '
                                         + QUOTENAME(@column_name) + N'
                                     ) = 1
                                    THEN 1
                                    ELSE 0
                                END
                            )
                    FROM '
                    + QUOTENAME(@schema_name)
                    + N'.'
                    + QUOTENAME(@table_name)
                    + N';';

            END

            ELSE
            BEGIN

                SET @sql = N'
                    SELECT
                        @records_tested_out = COUNT(*),

                        @records_passed_out =
                            SUM(
                                CASE
                                    WHEN '
                                    + QUOTENAME(@column_name)
                                    + N' IS NULL
                                    THEN 1

                                    WHEN COUNT(*) OVER (
                                        PARTITION BY '
                                        + QUOTENAME(@column_name)
                                        + N'
                                    ) = 1
                                    THEN 1

                                    ELSE 0
                                END
                            )
                    FROM '
                    + QUOTENAME(@schema_name)
                    + N'.'
                    + QUOTENAME(@table_name)
                    + N';';

            END;


            ----------------------------------------------------
            -- Execute dynamic SQL
            ----------------------------------------------------

            EXEC sp_executesql
                @sql,
                N'
                    @records_tested_out INT OUTPUT,
                    @records_passed_out INT OUTPUT
                ',
                @records_tested_out = @records_tested OUTPUT,
                @records_passed_out = @records_passed OUTPUT;


            ----------------------------------------------------
            -- Handle NULL values
            ----------------------------------------------------

            SET @records_tested =
                ISNULL(@records_tested, 0);

            SET @records_passed =
                ISNULL(@records_passed, 0);

            SET @records_failed =
                @records_tested - @records_passed;


            ----------------------------------------------------
            -- Calculate quality percentage
            ----------------------------------------------------

            IF @records_tested = 0
            BEGIN
                SET @quality_percentage = 0;
            END
            ELSE
            BEGIN
                SET @quality_percentage =
                    CAST(
                        (
                            CAST(@records_passed AS DECIMAL(18,4))
                            / @records_tested
                        )
                        AS DECIMAL(5,2)
                    );
            END;


            ----------------------------------------------------
            -- Determine status
            ----------------------------------------------------

            IF @quality_percentage >= @warning_threshold
            BEGIN
                SET @status = 'PASS';
            END
            ELSE IF @quality_percentage >= @failure_threshold
            BEGIN
                SET @status = 'WARNING';
            END
            ELSE
            BEGIN
                SET @status = 'FAIL';
            END;


            ----------------------------------------------------
            -- Calculate execution time
            ----------------------------------------------------

            SET @execution_time_ms =
                DATEDIFF(
                    MILLISECOND,
                    @start_time,
                    SYSDATETIME()
                );


            ----------------------------------------------------
            -- Insert result
            ----------------------------------------------------

            INSERT INTO dq.dq_result (
                execution_id,
                check_id,
                records_tested,
                records_passed,
                records_failed,
                quality_percentage,
                status,
                execution_time_ms,
                error_message
            )
            VALUES (
                @execution_id,
                @check_id,
                @records_tested,
                @records_passed,
                @records_failed,
                @quality_percentage,
                @status,
                @execution_time_ms,
                NULL
            );

        END TRY

        BEGIN CATCH

            SET @execution_time_ms =
                DATEDIFF(
                    MILLISECOND,
                    @start_time,
                    SYSDATETIME()
                );


            INSERT INTO dq.dq_result (
                execution_id,
                check_id,
                records_tested,
                records_passed,
                records_failed,
                quality_percentage,
                status,
                execution_time_ms,
                error_message
            )
            VALUES (
                @execution_id,
                @check_id,
                0,
                0,
                0,
                0,
                'ERROR',
                @execution_time_ms,
                ERROR_MESSAGE()
            );

        END CATCH;


        FETCH NEXT FROM uniqueness_cursor
        INTO
            @check_id,
            @schema_name,
            @table_name,
            @column_name,
            @warning_threshold,
            @failure_threshold,
            @treat_null_as_failure;

    END;


    CLOSE uniqueness_cursor;
    DEALLOCATE uniqueness_cursor;

END;
