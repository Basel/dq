USE [master]
GO
/****** Object:  StoredProcedure [dq].[sp_dq_capture_issues]    Script Date: 10-Sep-26 12:13:16 PM ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--------------------------
---- dq_capture_issues
ALTER   PROCEDURE [dq].[sp_dq_capture_issues]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT,
        @rule_code VARCHAR(50),
        @schema_name VARCHAR(128),
        @table_name VARCHAR(128),
        @column_name VARCHAR(128),

        @format_type VARCHAR(100),

        @sql NVARCHAR(MAX);


    ------------------------------------------------------------
    -- Cursor through checks that belong to this execution
    ------------------------------------------------------------

    DECLARE issue_cursor CURSOR FOR

    SELECT
        c.check_id,
        r.rule_code,
        c.schema_name,
        c.table_name,
        c.column_name,

        MAX(
            CASE
                WHEN p.parameter_name = 'FORMAT_TYPE'
                THEN p.parameter_value
            END
        ) AS format_type

    FROM dq.dq_result result

    INNER JOIN dq.dq_check c
        ON result.check_id = c.check_id

    INNER JOIN dq.dq_rule r
        ON c.rule_id = r.rule_id

    LEFT JOIN dq.dq_check_parameters p
        ON c.check_id = p.check_id

    WHERE
        result.execution_id = @execution_id
        AND result.status IN ('WARNING', 'FAIL')

    GROUP BY
        c.check_id,
        r.rule_code,
        c.schema_name,
        c.table_name,
        c.column_name;


    OPEN issue_cursor;

    FETCH NEXT FROM issue_cursor
    INTO
        @check_id,
        @rule_code,
        @schema_name,
        @table_name,
        @column_name,
        @format_type;


    WHILE @@FETCH_STATUS = 0
    BEGIN

        --------------------------------------------------------
        -- COMPLETENESS
        --------------------------------------------------------

        IF @rule_code = 'COMPLETENESS'
        BEGIN

            SET @sql = N'

                INSERT INTO dq.dq_issue (
                    execution_id,
                    check_id,
                    record_identifier,
                    column_name,
                    invalid_value,
                    issue_type,
                    issue_description
                )

                SELECT
                    @execution_id,
                    @check_id,

                    CAST(
                        ROW_NUMBER() OVER (ORDER BY (SELECT NULL))
                        AS VARCHAR(500)
                    ),

                    @column_name,

                    CAST(
                        ' + QUOTENAME(@column_name) + N'
                        AS VARCHAR(1000)
                    ),

                    ''MISSING_VALUE'',

                    ''Value is NULL or blank''

                FROM '
                + QUOTENAME(@schema_name)
                + N'.'
                + QUOTENAME(@table_name)
                + N'

                WHERE
                    '
                    + QUOTENAME(@column_name)
                    + N' IS NULL

                    OR LTRIM(RTRIM(
                        CONVERT(
                            VARCHAR(MAX),
                            '
                            + QUOTENAME(@column_name)
                            + N'
                        )
                    )) = '''';
            ';


            EXEC sp_executesql
                @sql,
                N'
                    @execution_id INT,
                    @check_id INT,
                    @column_name VARCHAR(128)
                ',
                @execution_id = @execution_id,
                @check_id = @check_id,
                @column_name = @column_name;

        END;


        --------------------------------------------------------
        -- UNIQUENESS
        --------------------------------------------------------

        ELSE IF @rule_code = 'UNIQUENESS'
        BEGIN

            SET @sql = N'

                WITH duplicate_values AS (

                    SELECT
                        ' + QUOTENAME(@column_name) + N'

                    FROM '
                    + QUOTENAME(@schema_name)
                    + N'.'
                    + QUOTENAME(@table_name)
                    + N'

                    GROUP BY
                        ' + QUOTENAME(@column_name) + N'

                    HAVING COUNT(*) > 1
                )

                INSERT INTO dq.dq_issue (
                    execution_id,
                    check_id,
                    record_identifier,
                    column_name,
                    invalid_value,
                    issue_type,
                    issue_description
                )

                SELECT
                    @execution_id,

                    @check_id,

                    CAST(
                        ROW_NUMBER() OVER (
                            ORDER BY source_data.'
                            + QUOTENAME(@column_name)
                            + N'
                        )
                        AS VARCHAR(500)
                    ),

                    @column_name,

                    CAST(
                        source_data.'
                        + QUOTENAME(@column_name)
                        + N'
                        AS VARCHAR(1000)
                    ),

                    ''DUPLICATE_VALUE'',

                    ''Value occurs more than once''

                FROM '
                + QUOTENAME(@schema_name)
                + N'.'
                + QUOTENAME(@table_name)
                + N' source_data

                INNER JOIN duplicate_values duplicates
                    ON source_data.'
                    + QUOTENAME(@column_name)
                    + N' = duplicates.'
                    + QUOTENAME(@column_name)
                    + N';
            ';


            EXEC sp_executesql
                @sql,
                N'
                    @execution_id INT,
                    @check_id INT,
                    @column_name VARCHAR(128)
                ',
                @execution_id = @execution_id,
                @check_id = @check_id,
                @column_name = @column_name;

        END;


        --------------------------------------------------------
        -- VALID FORMAT
        --------------------------------------------------------

        ELSE IF @rule_code = 'VALID_FORMAT'
        BEGIN

            ----------------------------------------------------
            -- EMAIL
            ----------------------------------------------------

            IF @format_type = 'EMAIL'
            BEGIN

                SET @sql = N'

                    INSERT INTO dq.dq_issue (
                        execution_id,
                        check_id,
                        record_identifier,
                        column_name,
                        invalid_value,
                        issue_type,
                        issue_description
                    )

                    SELECT
                        @execution_id,

                        @check_id,

                        CAST(
                            ROW_NUMBER() OVER (
                                ORDER BY (SELECT NULL)
                            )
                            AS VARCHAR(500)
                        ),

                        @column_name,

                        CAST(
                            '
                            + QUOTENAME(@column_name)
                            + N'
                            AS VARCHAR(1000)
                        ),

                        ''INVALID_EMAIL'',

                        ''Email does not match expected format''

                    FROM '
                    + QUOTENAME(@schema_name)
                    + N'.'
                    + QUOTENAME(@table_name)
                    + N'

                    WHERE
                        '
                        + QUOTENAME(@column_name)
                        + N' IS NULL

                        OR LTRIM(RTRIM(
                            CONVERT(
                                VARCHAR(MAX),
                                '
                                + QUOTENAME(@column_name)
                                + N'
                            )
                        )) = ''''

                        OR '
                        + QUOTENAME(@column_name)
                        + N' NOT LIKE ''%@%.__%''

                        OR '
                        + QUOTENAME(@column_name)
                        + N' LIKE ''% %'';
                ';


                EXEC sp_executesql
                    @sql,
                    N'
                        @execution_id INT,
                        @check_id INT,
                        @column_name VARCHAR(128)
                    ',
                    @execution_id = @execution_id,
                    @check_id = @check_id,
                    @column_name = @column_name;

            END;


            ----------------------------------------------------
            -- NL POSTCODE
            ----------------------------------------------------

            ELSE IF @format_type = 'NL_POSTCODE'
            BEGIN

                SET @sql = N'

                    INSERT INTO dq.dq_issue (
                        execution_id,
                        check_id,
                        record_identifier,
                        column_name,
                        invalid_value,
                        issue_type,
                        issue_description
                    )

                    SELECT
                        @execution_id,

                        @check_id,

                        CAST(
                            ROW_NUMBER() OVER (
                                ORDER BY (SELECT NULL)
                            )
                            AS VARCHAR(500)
                        ),

                        @column_name,

                        CAST(
                            '
                            + QUOTENAME(@column_name)
                            + N'
                            AS VARCHAR(1000)
                        ),

                        ''INVALID_POSTCODE'',

                        ''Postcode does not match Dutch postcode format''

                    FROM '
                    + QUOTENAME(@schema_name)
                    + N'.'
                    + QUOTENAME(@table_name)
                    + N'

                    WHERE
                        '
                        + QUOTENAME(@column_name)
                        + N' NOT LIKE ''[1-9][0-9][0-9][0-9] [A-Z][A-Z]''

                        AND '
                        + QUOTENAME(@column_name)
                        + N' NOT LIKE ''[1-9][0-9][0-9][0-9][A-Z][A-Z]'';
                ';


                EXEC sp_executesql
                    @sql,
                    N'
                        @execution_id INT,
                        @check_id INT,
                        @column_name VARCHAR(128)
                    ',
                    @execution_id = @execution_id,
                    @check_id = @check_id,
                    @column_name = @column_name;

            END;

        END;


        FETCH NEXT FROM issue_cursor
        INTO
            @check_id,
            @rule_code,
            @schema_name,
            @table_name,
            @column_name,
            @format_type;

    END;


    CLOSE issue_cursor;
    DEALLOCATE issue_cursor;

END;
