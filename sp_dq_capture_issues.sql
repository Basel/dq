/*
    CAPTURE ISSUES

    Captures offending records for record-level DQ checks that produced
    WARNING or FAIL results for the supplied execution.

    Supported rules:
      COMPLETENESS, UNIQUENESS, VALID_EMAIL, VALID_FORMAT,
      VALID_PATTERN, VALID_SUFFIX, VALID_ALLOWED_VALUES,
      VALID_RANGE, VALID_DATE_RANGE, VALID_PRECISION, FRESHNESS,
      CROSS_COLUMN, CROSS_TABLE, REFERENTIAL_INTEGRITY,
      ACCURACY, CONSISTENCY.

    Table-level rules such as VOLUME and SCHEMA_DRIFT remain result-level
    checks because they do not map naturally to individual source records.
*/
CREATE PROCEDURE [dq].[sp_dq_capture_issues]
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
        @sql NVARCHAR(MAX),
        @format_type VARCHAR(100),
        @param1 VARCHAR(500), @param2 VARCHAR(500), @param3 VARCHAR(500),
        @param4 VARCHAR(500), @param5 VARCHAR(500), @param6 VARCHAR(500);

    DECLARE issue_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT DISTINCT
        c.check_id, r.rule_code, c.schema_name, c.table_name, c.column_name
    FROM dq.dq_result result
    INNER JOIN dq.dq_check c ON result.check_id = c.check_id
    INNER JOIN dq.dq_rule r ON c.rule_id = r.rule_id
    WHERE result.execution_id = @execution_id
      AND result.status IN ('WARNING', 'FAIL')
      AND r.rule_code IN (
          'COMPLETENESS','UNIQUENESS','VALID_EMAIL','VALID_FORMAT',
          'VALID_PATTERN','VALID_SUFFIX','VALID_ALLOWED_VALUES',
          'VALID_RANGE','VALID_DATE_RANGE','VALID_PRECISION','FRESHNESS',
          'CROSS_COLUMN','CROSS_TABLE','REFERENTIAL_INTEGRITY',
          'ACCURACY','CONSISTENCY'
      );

    OPEN issue_cursor;
    FETCH NEXT FROM issue_cursor INTO @check_id,@rule_code,@schema_name,@table_name,@column_name;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            SET @param1=NULL; SET @param2=NULL; SET @param3=NULL;
            SET @param4=NULL; SET @param5=NULL; SET @param6=NULL;

            SELECT
                @param1 = MAX(CASE WHEN parameter_name IN ('PATTERN','ALLOWED_VALUES','MIN_VALUE','MIN_DATE','MAX_AGE','SUFFIX','OTHER_SCHEMA','REF_SCHEMA','SOURCE_SCHEMA','COLUMN_A') THEN parameter_value END),
                @param2 = MAX(CASE WHEN parameter_name IN ('MAX_VALUE','MAX_DATE','TIME_UNIT','OTHER_TABLE','REF_TABLE','SOURCE_TABLE','COLUMN_B') THEN parameter_value END),
                @param3 = MAX(CASE WHEN parameter_name IN ('DECIMAL_PLACES','OTHER_COLUMN','REF_COLUMN','SOURCE_KEY_COLUMN','OPERATOR') THEN parameter_value END),
                @param4 = MAX(CASE WHEN parameter_name = 'TARGET_KEY_COLUMN' THEN parameter_value END),
                @param5 = MAX(CASE WHEN parameter_name = 'TARGET_COLUMN' THEN parameter_value END),
                @param6 = MAX(CASE WHEN parameter_name = 'TOLERANCE' THEN parameter_value END)
            FROM dq.dq_check_parameters
            WHERE check_id=@check_id;

            /* COMPLETENESS */
            IF @rule_code='COMPLETENESS'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST('+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''MISSING_VALUE'',''Value is NULL or blank''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N'
                    WHERE '+QUOTENAME(@column_name)+N' IS NULL OR LTRIM(RTRIM(CONVERT(VARCHAR(MAX),'+QUOTENAME(@column_name)+N')))=''''';';
            END

            /* UNIQUENESS */
            ELSE IF @rule_code='UNIQUENESS'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''DUPLICATE_VALUE'',''Value occurs more than once''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    INNER JOIN (
                        SELECT '+QUOTENAME(@column_name)+N'
                        FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N'
                        GROUP BY '+QUOTENAME(@column_name)+N'
                        HAVING COUNT(*)>1
                    ) d ON (t.'+QUOTENAME(@column_name)+N'=d.'+QUOTENAME(@column_name)+N')
                       OR (t.'+QUOTENAME(@column_name)+N' IS NULL AND d.'+QUOTENAME(@column_name)+N' IS NULL);';
            END

            /* VALID_EMAIL */
            ELSE IF @rule_code='VALID_EMAIL' OR (@rule_code='VALID_FORMAT' AND UPPER(ISNULL(@param1,''))='EMAIL')
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST('+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_EMAIL'',''Email does not match expected format''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N'
                    WHERE '+QUOTENAME(@column_name)+N' IS NULL
                       OR LTRIM(RTRIM(CONVERT(VARCHAR(MAX),'+QUOTENAME(@column_name)+N')))='''''
                       OR '+QUOTENAME(@column_name)+N' NOT LIKE ''%@%.__%''
                       OR '+QUOTENAME(@column_name)+N' LIKE ''% %'';';
            END

            /* VALID_FORMAT / NL_POSTCODE */
            ELSE IF @rule_code='VALID_FORMAT' AND UPPER(ISNULL(@param1,''))='NL_POSTCODE'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST('+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_POSTCODE'',''Postcode does not match Dutch postcode format''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N'
                    WHERE '+QUOTENAME(@column_name)+N' IS NULL
                       OR ('+QUOTENAME(@column_name)+N' NOT LIKE ''[1-9][0-9][0-9][0-9] [A-Z][A-Z]''
                       AND '+QUOTENAME(@column_name)+N' NOT LIKE ''[1-9][0-9][0-9][0-9][A-Z][A-Z]'');';
            END

            /* VALID_PATTERN */
            ELSE IF @rule_code='VALID_PATTERN'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_PATTERN'',''Value does not match configured pattern''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    WHERE t.'+QUOTENAME(@column_name)+N' IS NULL
                       OR LEN(CONVERT(VARCHAR(500),t.'+QUOTENAME(@column_name)+N'))<>LEN(@p1)
                       OR t.'+QUOTENAME(@column_name)+N' COLLATE Latin1_General_100_BIN2 LIKE ''%[^0-9A-Za-z -]%''
                       OR EXISTS (
                           SELECT 1 FROM (SELECT TOP(500) ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) n FROM sys.all_objects) nums
                           CROSS APPLY (SELECT SUBSTRING(@p1,nums.n,1) p,SUBSTRING(CONVERT(VARCHAR(500),t.'+QUOTENAME(@column_name)+N'),nums.n,1) v) x
                           WHERE nums.n<=LEN(@p1)
                             AND ((x.p=''9'' AND x.v NOT LIKE ''[0-9]'')
                               OR (x.p=''A'' AND x.v COLLATE Latin1_General_100_BIN2 NOT LIKE ''[A-Z]'')
                               OR (x.p=''X'' AND x.v COLLATE Latin1_General_100_BIN2 NOT LIKE ''[A-Za-z0-9]'')
                               OR (x.p NOT IN(''9'',''A'',''X'') AND x.v<>x.p)
                             )
                       );';
            END

            /* VALID_SUFFIX */
            ELSE IF @rule_code='VALID_SUFFIX'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST('+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_SUFFIX'',''Value does not end with configured suffix''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N'
                    WHERE '+QUOTENAME(@column_name)+N' IS NULL
                       OR LOWER(CONVERT(VARCHAR(1000),'+QUOTENAME(@column_name)+N')) NOT LIKE ''%''+LOWER(@p1);';
            END

            /* VALID_ALLOWED_VALUES */
            ELSE IF @rule_code='VALID_ALLOWED_VALUES'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_ALLOWED_VALUE'',''Value is not in configured allowed values''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    WHERE NOT EXISTS(SELECT 1 FROM STRING_SPLIT(@p1,''|'') a WHERE LTRIM(RTRIM(a.value))=LTRIM(RTRIM(CONVERT(VARCHAR(500),t.'+QUOTENAME(@column_name)+N'))));';
            END

            /* VALID_RANGE */
            ELSE IF @rule_code='VALID_RANGE'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''OUT_OF_RANGE'',''Numeric value is outside configured range''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    WHERE TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N') IS NULL
                       OR TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N') < TRY_CONVERT(DECIMAL(38,10),@p1)
                       OR TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N') > TRY_CONVERT(DECIMAL(38,10),@p2);';
            END

            /* VALID_DATE_RANGE */
            ELSE IF @rule_code='VALID_DATE_RANGE'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''OUT_OF_DATE_RANGE'',''Date is outside configured range''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    WHERE TRY_CONVERT(DATE,t.'+QUOTENAME(@column_name)+N') IS NULL
                       OR TRY_CONVERT(DATE,t.'+QUOTENAME(@column_name)+N') < TRY_CONVERT(DATE,@p1)
                       OR TRY_CONVERT(DATE,t.'+QUOTENAME(@column_name)+N') > CASE WHEN UPPER(LTRIM(RTRIM(@p2))) IN(''GETDATE'',''TODAY'') THEN CAST(GETDATE() AS DATE) ELSE TRY_CONVERT(DATE,@p2) END;';
            END

            /* VALID_PRECISION */
            ELSE IF @rule_code='VALID_PRECISION'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_PRECISION'',''Numeric value has more decimal places than configured''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    WHERE TRY_CONVERT(DECIMAL(38,18),t.'+QUOTENAME(@column_name)+N') IS NULL
                       OR TRY_CONVERT(DECIMAL(38,18),t.'+QUOTENAME(@column_name)+N')<>ROUND(TRY_CONVERT(DECIMAL(38,18),t.'+QUOTENAME(@column_name)+N'),TRY_CONVERT(INT,@p1));';
            END

            /* FRESHNESS */
            ELSE IF @rule_code='FRESHNESS'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''STALE_VALUE'',''Timestamp is older than configured maximum age''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    WHERE TRY_CONVERT(DATETIME2,t.'+QUOTENAME(@column_name)+N') IS NULL
                       OR TRY_CONVERT(DATETIME2,t.'+QUOTENAME(@column_name)+N') < CASE UPPER(@p2) WHEN ''MINUTE'' THEN DATEADD(MINUTE,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) WHEN ''HOUR'' THEN DATEADD(HOUR,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) WHEN ''DAY'' THEN DATEADD(DAY,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) WHEN ''WEEK'' THEN DATEADD(WEEK,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) ELSE DATEADD(DAY,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) END;';
            END

            /* CROSS_COLUMN */
            ELSE IF @rule_code='CROSS_COLUMN'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''CROSS_COLUMN_VIOLATION'',''Cross-column comparison failed''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    WHERE t.'+QUOTENAME(@param1)+N' IS NULL OR t.'+QUOTENAME(@param2)+N' IS NULL
                       OR NOT (CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@param1)+N') '+@param3+N' CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@param2)+N'));';
            END

            /* CROSS_TABLE */
            ELSE IF @rule_code='CROSS_TABLE'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(src.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''CROSS_TABLE_VIOLATION'',''Cross-table comparison failed''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' src
                    WHERE NOT EXISTS(SELECT 1 FROM '+QUOTENAME(@param1)+N'.'+QUOTENAME(@param2)+N' tgt WHERE tgt.'+QUOTENAME(@param4)+N'=src.'+QUOTENAME(@param3)+N')
                       OR EXISTS(SELECT 1 FROM '+QUOTENAME(@param1)+N'.'+QUOTENAME(@param2)+N' tgt WHERE tgt.'+QUOTENAME(@param4)+N'=src.'+QUOTENAME(@param3)+N' AND NOT (src.'+QUOTENAME(@column_name)+N' '+@param6+N' tgt.'+QUOTENAME(@param5)+N'));';
            END

            /* REFERENTIAL_INTEGRITY */
            ELSE IF @rule_code='REFERENTIAL_INTEGRITY'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_REFERENCE'',''Value does not exist in referenced table''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    WHERE t.'+QUOTENAME(@column_name)+N' IS NOT NULL
                      AND NOT EXISTS(SELECT 1 FROM '+QUOTENAME(@param1)+N'.'+QUOTENAME(@param2)+N' r WHERE r.'+QUOTENAME(@param3)+N'=t.'+QUOTENAME(@column_name)+N');';
            END

            /* ACCURACY */
            ELSE IF @rule_code='ACCURACY'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INACCURATE_VALUE'',''Value differs from configured source beyond tolerance''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    INNER JOIN '+QUOTENAME(@param1)+N'.'+QUOTENAME(@param2)+N' s ON s.'+QUOTENAME(@param3)+N'=t.'+QUOTENAME(@param4)+N'
                    WHERE t.'+QUOTENAME(@column_name)+N' IS NULL OR s.'+QUOTENAME(@param5)+N' IS NULL
                       OR NOT ((TRY_CONVERT(DECIMAL(38,10),s.'+QUOTENAME(@param5)+N') IS NOT NULL AND TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N') IS NOT NULL AND ABS(TRY_CONVERT(DECIMAL(38,10),s.'+QUOTENAME(@param5)+N')-TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N'))<=TRY_CONVERT(DECIMAL(18,6),ISNULL(@p6,''0'')))
                         OR TRY_CONVERT(NVARCHAR(4000),s.'+QUOTENAME(@param5)+N')=TRY_CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@column_name)+N'));';
            END

            /* CONSISTENCY */
            ELSE IF @rule_code='CONSISTENCY'
            BEGIN
                SET @sql=N'
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,
                           CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INCONSISTENT_VALUE'',''Value differs from corresponding value in configured table''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t
                    INNER JOIN '+QUOTENAME(@param1)+N'.'+QUOTENAME(@param2)+N' o ON o.'+QUOTENAME(@param4)+N'=t.'+QUOTENAME(@param3)+N'
                    WHERE TRY_CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@column_name)+N')<>TRY_CONVERT(NVARCHAR(4000),o.'+QUOTENAME(@param5)+N')
                       OR t.'+QUOTENAME(@column_name)+N' IS NULL OR o.'+QUOTENAME(@param5)+N' IS NULL;';
            END

            ELSE SET @sql=NULL;

            IF @sql IS NOT NULL
            BEGIN
                EXEC sp_executesql @sql,
                    N'@eid INT,@cid INT,@col VARCHAR(128),@p1 VARCHAR(500),@p2 VARCHAR(500),@p3 VARCHAR(500),@p4 VARCHAR(500),@p5 VARCHAR(500),@p6 VARCHAR(500)',
                    @eid=@execution_id,@cid=@check_id,@col=@column_name,
                    @p1=@param1,@p2=@param2,@p3=@param3,@p4=@param4,@p5=@param5,@p6=@param6;
            END
        END TRY
        BEGIN CATCH
            /* Do not stop issue capture for other checks. */
        END CATCH;

        FETCH NEXT FROM issue_cursor INTO @check_id,@rule_code,@schema_name,@table_name,@column_name;
    END;

    CLOSE issue_cursor;
    DEALLOCATE issue_cursor;
END;
