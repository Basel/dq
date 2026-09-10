/*
    CAPTURE ISSUES

    Captures offending records for record-level checks with WARNING or FAIL
    results in the supplied execution. Table-level rules such as VOLUME and
    SCHEMA_DRIFT remain result-level checks.
*/
CREATE PROCEDURE [dq].[sp_dq_capture_issues]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @check_id INT, @rule_code VARCHAR(50),
        @schema_name VARCHAR(128), @table_name VARCHAR(128), @column_name VARCHAR(128),
        @sql NVARCHAR(MAX),
        @p_pattern VARCHAR(500), @p_allowed VARCHAR(500), @p_min_value VARCHAR(500), @p_max_value VARCHAR(500),
        @p_min_date VARCHAR(500), @p_max_date VARCHAR(500), @p_max_age VARCHAR(500), @p_time_unit VARCHAR(50),
        @p_suffix VARCHAR(500), @p_format_type VARCHAR(100),
        @p_column_a VARCHAR(128), @p_column_b VARCHAR(128), @p_operator VARCHAR(10),
        @p_target_schema VARCHAR(128), @p_target_table VARCHAR(128), @p_target_column VARCHAR(128),
        @p_source_key VARCHAR(128), @p_target_key VARCHAR(128),
        @p_ref_schema VARCHAR(128), @p_ref_table VARCHAR(128), @p_ref_column VARCHAR(128),
        @p_source_schema VARCHAR(128), @p_source_table VARCHAR(128), @p_source_key_accuracy VARCHAR(128),
        @p_source_value VARCHAR(128), @p_target_key_accuracy VARCHAR(128), @p_tolerance VARCHAR(100),
        @p_other_schema VARCHAR(128), @p_other_table VARCHAR(128), @p_other_column VARCHAR(128),
        @p_source_key_consistency VARCHAR(128), @p_target_key_consistency VARCHAR(128);

    DECLARE issue_cursor CURSOR LOCAL FAST_FORWARD FOR
    SELECT DISTINCT c.check_id,r.rule_code,c.schema_name,c.table_name,c.column_name
    FROM dq.dq_result result
    INNER JOIN dq.dq_check c ON result.check_id=c.check_id
    INNER JOIN dq.dq_rule r ON c.rule_id=r.rule_id
    WHERE result.execution_id=@execution_id
      AND result.status IN ('WARNING','FAIL')
      AND r.rule_code IN ('COMPLETENESS','UNIQUENESS','VALID_EMAIL','VALID_FORMAT','VALID_PATTERN',
                          'VALID_SUFFIX','VALID_ALLOWED_VALUES','VALID_RANGE','VALID_DATE_RANGE',
                          'VALID_PRECISION','FRESHNESS','CROSS_COLUMN','CROSS_TABLE',
                          'REFERENTIAL_INTEGRITY','ACCURACY','CONSISTENCY');

    OPEN issue_cursor;
    FETCH NEXT FROM issue_cursor INTO @check_id,@rule_code,@schema_name,@table_name,@column_name;

    WHILE @@FETCH_STATUS=0
    BEGIN
        BEGIN TRY
            SET @p_pattern=NULL; SET @p_allowed=NULL; SET @p_min_value=NULL; SET @p_max_value=NULL;
            SET @p_min_date=NULL; SET @p_max_date=NULL; SET @p_max_age=NULL; SET @p_time_unit=NULL;
            SET @p_suffix=NULL; SET @p_format_type=NULL; SET @p_column_a=NULL; SET @p_column_b=NULL; SET @p_operator=NULL;
            SET @p_target_schema=NULL; SET @p_target_table=NULL; SET @p_target_column=NULL;
            SET @p_source_key=NULL; SET @p_target_key=NULL; SET @p_ref_schema=NULL; SET @p_ref_table=NULL; SET @p_ref_column=NULL;
            SET @p_source_schema=NULL; SET @p_source_table=NULL; SET @p_source_key_accuracy=NULL; SET @p_source_value=NULL; SET @p_target_key_accuracy=NULL; SET @p_tolerance=NULL;
            SET @p_other_schema=NULL; SET @p_other_table=NULL; SET @p_other_column=NULL; SET @p_source_key_consistency=NULL; SET @p_target_key_consistency=NULL;

            SELECT
                @p_pattern=MAX(CASE WHEN parameter_name='PATTERN' THEN parameter_value END),
                @p_allowed=MAX(CASE WHEN parameter_name='ALLOWED_VALUES' THEN parameter_value END),
                @p_min_value=MAX(CASE WHEN parameter_name='MIN_VALUE' THEN parameter_value END),
                @p_max_value=MAX(CASE WHEN parameter_name='MAX_VALUE' THEN parameter_value END),
                @p_min_date=MAX(CASE WHEN parameter_name='MIN_DATE' THEN parameter_value END),
                @p_max_date=MAX(CASE WHEN parameter_name='MAX_DATE' THEN parameter_value END),
                @p_max_age=MAX(CASE WHEN parameter_name='MAX_AGE' THEN parameter_value END),
                @p_time_unit=MAX(CASE WHEN parameter_name='TIME_UNIT' THEN parameter_value END),
                @p_suffix=MAX(CASE WHEN parameter_name='SUFFIX' THEN parameter_value END),
                @p_format_type=MAX(CASE WHEN parameter_name='FORMAT_TYPE' THEN parameter_value END),
                @p_column_a=MAX(CASE WHEN parameter_name='COLUMN_A' THEN parameter_value END),
                @p_column_b=MAX(CASE WHEN parameter_name='COLUMN_B' THEN parameter_value END),
                @p_operator=MAX(CASE WHEN parameter_name='OPERATOR' THEN parameter_value END),
                @p_target_schema=MAX(CASE WHEN parameter_name='TARGET_SCHEMA' THEN parameter_value END),
                @p_target_table=MAX(CASE WHEN parameter_name='TARGET_TABLE' THEN parameter_value END),
                @p_target_column=MAX(CASE WHEN parameter_name='TARGET_COLUMN' THEN parameter_value END),
                @p_source_key=MAX(CASE WHEN parameter_name='SOURCE_KEY_COLUMN' THEN parameter_value END),
                @p_target_key=MAX(CASE WHEN parameter_name='TARGET_KEY_COLUMN' THEN parameter_value END),
                @p_ref_schema=MAX(CASE WHEN parameter_name='REF_SCHEMA' THEN parameter_value END),
                @p_ref_table=MAX(CASE WHEN parameter_name='REF_TABLE' THEN parameter_value END),
                @p_ref_column=MAX(CASE WHEN parameter_name='REF_COLUMN' THEN parameter_value END),
                @p_source_schema=MAX(CASE WHEN parameter_name='SOURCE_SCHEMA' THEN parameter_value END),
                @p_source_table=MAX(CASE WHEN parameter_name='SOURCE_TABLE' THEN parameter_value END),
                @p_source_key_accuracy=MAX(CASE WHEN parameter_name='SOURCE_KEY_COLUMN' THEN parameter_value END),
                @p_source_value=MAX(CASE WHEN parameter_name='SOURCE_VALUE_COLUMN' THEN parameter_value END),
                @p_target_key_accuracy=MAX(CASE WHEN parameter_name='TARGET_KEY_COLUMN' THEN parameter_value END),
                @p_tolerance=MAX(CASE WHEN parameter_name='TOLERANCE' THEN parameter_value END),
                @p_other_schema=MAX(CASE WHEN parameter_name='OTHER_SCHEMA' THEN parameter_value END),
                @p_other_table=MAX(CASE WHEN parameter_name='OTHER_TABLE' THEN parameter_value END),
                @p_other_column=MAX(CASE WHEN parameter_name='OTHER_COLUMN' THEN parameter_value END),
                @p_source_key_consistency=MAX(CASE WHEN parameter_name='SOURCE_KEY_COLUMN' THEN parameter_value END),
                @p_target_key_consistency=MAX(CASE WHEN parameter_name='TARGET_KEY_COLUMN' THEN parameter_value END)
            FROM dq.dq_check_parameters
            WHERE check_id=@check_id;

            IF @rule_code='COMPLETENESS'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST('+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''MISSING_VALUE'',''Value is NULL or blank''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' WHERE '+QUOTENAME(@column_name)+N' IS NULL OR LTRIM(RTRIM(CONVERT(VARCHAR(MAX),'+QUOTENAME(@column_name)+N')))=''''';';

            ELSE IF @rule_code='UNIQUENESS'
                SET @sql=N'WITH d AS (SELECT '+QUOTENAME(@column_name)+N' FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' GROUP BY '+QUOTENAME(@column_name)+N' HAVING COUNT(*)>1)
                    INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''DUPLICATE_VALUE'',''Value occurs more than once''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t INNER JOIN d ON (t.'+QUOTENAME(@column_name)+N'=d.'+QUOTENAME(@column_name)+N' OR (t.'+QUOTENAME(@column_name)+N' IS NULL AND d.'+QUOTENAME(@column_name)+N' IS NULL));';

            ELSE IF @rule_code='VALID_EMAIL' OR (@rule_code='VALID_FORMAT' AND UPPER(ISNULL(@p_format_type,''))='EMAIL')
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST('+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_EMAIL'',''Email does not match expected format''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' WHERE '+QUOTENAME(@column_name)+N' IS NULL OR LTRIM(RTRIM(CONVERT(VARCHAR(MAX),'+QUOTENAME(@column_name)+N')))='''' OR '+QUOTENAME(@column_name)+N' NOT LIKE ''%@%.__%'' OR '+QUOTENAME(@column_name)+N' LIKE ''% %'';';

            ELSE IF @rule_code='VALID_FORMAT' AND UPPER(ISNULL(@p_format_type,''))='NL_POSTCODE'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST('+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_POSTCODE'',''Postcode does not match Dutch postcode format''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' WHERE '+QUOTENAME(@column_name)+N' IS NULL OR ('+QUOTENAME(@column_name)+N' NOT LIKE ''[1-9][0-9][0-9][0-9] [A-Z][A-Z]'' AND '+QUOTENAME(@column_name)+N' NOT LIKE ''[1-9][0-9][0-9][0-9][A-Z][A-Z]'');';

            ELSE IF @rule_code='VALID_PATTERN'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_PATTERN'',''Value does not match configured pattern''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t WHERE t.'+QUOTENAME(@column_name)+N' IS NULL OR LEN(CONVERT(VARCHAR(500),t.'+QUOTENAME(@column_name)+N'))<>LEN(@p)
                    OR t.'+QUOTENAME(@column_name)+N' COLLATE Latin1_General_100_BIN2 LIKE ''%[^0-9A-Za-z -]%'' OR EXISTS(SELECT 1 FROM (SELECT TOP(500) ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) n FROM sys.all_objects) nums CROSS APPLY(SELECT SUBSTRING(@p,nums.n,1) a,SUBSTRING(CONVERT(VARCHAR(500),t.'+QUOTENAME(@column_name)+N'),nums.n,1) b)x WHERE nums.n<=LEN(@p) AND ((x.a=''9'' AND x.b NOT LIKE ''[0-9]'') OR (x.a=''A'' AND x.b COLLATE Latin1_General_100_BIN2 NOT LIKE ''[A-Z]'') OR (x.a=''X'' AND x.b COLLATE Latin1_General_100_BIN2 NOT LIKE ''[A-Za-z0-9]'') OR (x.a NOT IN(''9'',''A'',''X'') AND x.b<>x.a)));';

            ELSE IF @rule_code='VALID_SUFFIX'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST('+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_SUFFIX'',''Value does not end with configured suffix''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' WHERE '+QUOTENAME(@column_name)+N' IS NULL OR LOWER(CONVERT(VARCHAR(1000),'+QUOTENAME(@column_name)+N')) NOT LIKE ''%''+LOWER(@p);';

            ELSE IF @rule_code='VALID_ALLOWED_VALUES'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_ALLOWED_VALUE'',''Value is not in configured allowed values''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t WHERE NOT EXISTS(SELECT 1 FROM STRING_SPLIT(@p,''|'') a WHERE LTRIM(RTRIM(a.value))=LTRIM(RTRIM(CONVERT(VARCHAR(500),t.'+QUOTENAME(@column_name)+N'))));';

            ELSE IF @rule_code='VALID_RANGE'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''OUT_OF_RANGE'',''Numeric value is outside configured range''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t WHERE TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N') IS NULL OR TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N')<TRY_CONVERT(DECIMAL(38,10),@p1) OR TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N')>TRY_CONVERT(DECIMAL(38,10),@p2);';

            ELSE IF @rule_code='VALID_DATE_RANGE'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''OUT_OF_DATE_RANGE'',''Date is outside configured range''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t WHERE TRY_CONVERT(DATE,t.'+QUOTENAME(@column_name)+N') IS NULL OR TRY_CONVERT(DATE,t.'+QUOTENAME(@column_name)+N')<TRY_CONVERT(DATE,@p1) OR TRY_CONVERT(DATE,t.'+QUOTENAME(@column_name)+N')>CASE WHEN UPPER(LTRIM(RTRIM(@p2))) IN(''GETDATE'',''TODAY'') THEN CAST(GETDATE() AS DATE) ELSE TRY_CONVERT(DATE,@p2) END;';

            ELSE IF @rule_code='VALID_PRECISION'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_PRECISION'',''Numeric value has more decimal places than configured''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t WHERE TRY_CONVERT(DECIMAL(38,18),t.'+QUOTENAME(@column_name)+N') IS NULL OR TRY_CONVERT(DECIMAL(38,18),t.'+QUOTENAME(@column_name)+N')<>ROUND(TRY_CONVERT(DECIMAL(38,18),t.'+QUOTENAME(@column_name)+N'),TRY_CONVERT(INT,@p1));';

            ELSE IF @rule_code='FRESHNESS'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''STALE_VALUE'',''Timestamp is older than configured maximum age''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t WHERE TRY_CONVERT(DATETIME2,t.'+QUOTENAME(@column_name)+N') IS NULL OR TRY_CONVERT(DATETIME2,t.'+QUOTENAME(@column_name)+N')<CASE UPPER(@p2) WHEN ''MINUTE'' THEN DATEADD(MINUTE,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) WHEN ''HOUR'' THEN DATEADD(HOUR,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) WHEN ''DAY'' THEN DATEADD(DAY,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) WHEN ''WEEK'' THEN DATEADD(WEEK,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) ELSE DATEADD(DAY,-TRY_CONVERT(DECIMAL(18,4),@p1),SYSDATETIME()) END;';

            ELSE IF @rule_code='CROSS_COLUMN'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''CROSS_COLUMN_VIOLATION'',''Cross-column comparison failed''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t WHERE t.'+QUOTENAME(@p_column_a)+N' IS NULL OR t.'+QUOTENAME(@p_column_b)+N' IS NULL OR NOT(CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@p_column_a)+N') '+@p_operator+N' CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@p_column_b)+N'));';

            ELSE IF @rule_code='CROSS_TABLE'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(src.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''CROSS_TABLE_VIOLATION'',''Cross-table comparison failed''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' src WHERE NOT EXISTS(SELECT 1 FROM '+QUOTENAME(@p_target_schema)+N'.'+QUOTENAME(@p_target_table)+N' tgt WHERE tgt.'+QUOTENAME(@p_target_key)+N'=src.'+QUOTENAME(@p_source_key)+N') OR EXISTS(SELECT 1 FROM '+QUOTENAME(@p_target_schema)+N'.'+QUOTENAME(@p_target_table)+N' tgt WHERE tgt.'+QUOTENAME(@p_target_key)+N'=src.'+QUOTENAME(@p_source_key)+N' AND NOT(src.'+QUOTENAME(@column_name)+N' '+@p_operator+N' tgt.'+QUOTENAME(@p_target_column)+N'));';

            ELSE IF @rule_code='REFERENTIAL_INTEGRITY'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INVALID_REFERENCE'',''Value does not exist in referenced table''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t WHERE t.'+QUOTENAME(@column_name)+N' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM '+QUOTENAME(@p_ref_schema)+N'.'+QUOTENAME(@p_ref_table)+N' r WHERE r.'+QUOTENAME(@p_ref_column)+N'=t.'+QUOTENAME(@column_name)+N');';

            ELSE IF @rule_code='ACCURACY'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INACCURATE_VALUE'',''Value differs from configured source beyond tolerance''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t INNER JOIN '+QUOTENAME(@p_source_schema)+N'.'+QUOTENAME(@p_source_table)+N' s ON s.'+QUOTENAME(@p_source_key_accuracy)+N'=t.'+QUOTENAME(@p_target_key_accuracy)+N'
                    WHERE t.'+QUOTENAME(@column_name)+N' IS NULL OR s.'+QUOTENAME(@p_source_value)+N' IS NULL OR NOT((TRY_CONVERT(DECIMAL(38,10),s.'+QUOTENAME(@p_source_value)+N') IS NOT NULL AND TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N') IS NOT NULL AND ABS(TRY_CONVERT(DECIMAL(38,10),s.'+QUOTENAME(@p_source_value)+N')-TRY_CONVERT(DECIMAL(38,10),t.'+QUOTENAME(@column_name)+N'))<=TRY_CONVERT(DECIMAL(18,6),ISNULL(@p6,''0''))) OR TRY_CONVERT(NVARCHAR(4000),s.'+QUOTENAME(@p_source_value)+N')=TRY_CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@column_name)+N'));';

            ELSE IF @rule_code='CONSISTENCY'
                SET @sql=N'INSERT INTO dq.dq_issue(execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                    SELECT @eid,@cid,CAST(ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) AS VARCHAR(500)),@col,CAST(t.'+QUOTENAME(@column_name)+N' AS VARCHAR(1000)),''INCONSISTENT_VALUE'',''Value differs from corresponding value in configured table''
                    FROM '+QUOTENAME(@schema_name)+N'.'+QUOTENAME(@table_name)+N' t INNER JOIN '+QUOTENAME(@p_other_schema)+N'.'+QUOTENAME(@p_other_table)+N' o ON o.'+QUOTENAME(@p_target_key_consistency)+N'=t.'+QUOTENAME(@p_source_key_consistency)+N'
                    WHERE t.'+QUOTENAME(@column_name)+N' IS NULL OR o.'+QUOTENAME(@p_other_column)+N' IS NULL OR TRY_CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@column_name)+N')<>TRY_CONVERT(NVARCHAR(4000),o.'+QUOTENAME(@p_other_column)+N');';

            ELSE SET @sql=NULL;

            IF @sql IS NOT NULL
                EXEC sp_executesql @sql,
                    N'@eid INT,@cid INT,@col VARCHAR(128),@p VARCHAR(500),@p1 VARCHAR(500),@p2 VARCHAR(500),@p6 VARCHAR(100)',
                    @eid=@execution_id,@cid=@check_id,@col=@column_name,
                    @p=@p_pattern,@p1=COALESCE(@p_min_value,@p_min_date,@p_max_age,@p_allowed,@p_suffix),
                    @p2=COALESCE(@p_max_value,@p_max_date,@p_time_unit),@p6=@p_tolerance;
        END TRY
        BEGIN CATCH
            /* Issue capture must not prevent other checks from being captured. */
        END CATCH;

        FETCH NEXT FROM issue_cursor INTO @check_id,@rule_code,@schema_name,@table_name,@column_name;
    END;

    CLOSE issue_cursor;
    DEALLOCATE issue_cursor;
END;
