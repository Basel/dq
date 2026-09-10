USE [master]
GO
/****** Object:  StoredProcedure [dq].[sp_dq_completeness]    Script Date: 10-Sep-26 12:14:39 PM ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
ALTER   PROCEDURE [dq].[sp_dq_completeness]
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

        @treat_blank_as_null BIT,

        @records_tested INT,
        @records_passed INT,
        @records_failed INT,

        @quality_percentage DECIMAL(5,2),
        @status VARCHAR(20),

        @sql NVARCHAR(MAX),
        @start_time DATETIME2,
        @execution_time_ms INT,

        @parameter_value VARCHAR(500);


    ------------------------------------------------------------
    -- Cursor containing all active COMPLETENESS checks
    ------------------------------------------------------------

    DECLARE completeness_cursor CURSOR FOR

    SELECT
        c.check_id,
        c.schema_name,
        c.table_name,
        c.column_name,
        t.warning_threshold,
        t.failure_threshold,
        ISNULL(
            TRY_CONVERT(
                BIT,
                CASE
                    WHEN p.parameter_value = 'TRUE' THEN 1
                    WHEN p.parameter_value = 'FALSE' THEN 0
                    ELSE NULL
                END
            ),
            1
        ) AS treat_blank_as_null

    FROM dq.dq_check c

    INNER JOIN dq.dq_rule r
        ON c.rule_id = r.rule_id

    INNER JOIN dq.dq_threshold t
        ON c.check_id = t.check_id

    LEFT JOIN dq.dq_check_parameters p
        ON c.check_id = p.check_id
        AND p.parameter_name = 'TREAT_BLANK_AS_NULL'

    WHERE
        c.active = 1
        AND r.rule_code = 'COMPLETENESS';


    OPEN completeness_cursor;

    FETCH NEXT FROM completeness_cursor
    INTO
        @check_id,
        @schema_name,
        @table_name,
        @column_name,
        @warning_threshold,
        @failure_threshold,
        @treat_blank_as_null;


    ------------------------------------------------------------
    -- Process every completeness check
    ------------------------------------------------------------

    WHILE @@FETCH_STATUS = 0
    BEGIN

        BEGIN TRY

            SET @start_time = SYSDATETIME();


            ----------------------------------------------------
            -- Build dynamic SQL
            ----------------------------------------------------

            IF @treat_blank_as_null = 1
            BEGIN

                SET @sql = N'
                    SELECT
                        @records_tested_out = COUNT(*),

                        @records_passed_out =
                            SUM(
                                CASE
                                    WHEN NULLIF(
                                        LTRIM(RTRIM(
                                            CONVERT(VARCHAR(MAX),
                                                ' + QUOTENAME(@column_name) + N'
                                            )
                                        )),
                                        ''''
                                    ) IS NOT NULL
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
                                    + N' IS NOT NULL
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
            -- Calculate failures
            ----------------------------------------------------

            SET @records_tested =
                ISNULL(@records_tested, 0);

            SET @records_passed =
                ISNULL(@records_passed, 0);

            SET @records_failed =
                @records_tested - @records_passed;


            ----------------------------------------------------
            -- Calculate quality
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

            ----------------------------------------------------
            -- Store execution error as DQ result
            ----------------------------------------------------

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


        FETCH NEXT FROM completeness_cursor
        INTO
            @check_id,
            @schema_name,
            @table_name,
            @column_name,
            @warning_threshold,
            @failure_threshold,
            @treat_blank_as_null;

    END;


    CLOSE completeness_cursor;
    DEALLOCATE completeness_cursor;

END;
