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
        @p VARCHAR(500),
        @p1 VARCHAR(500),
        @p2 VARCHAR(500),
        @p3 VARCHAR(500),
        @p6 VARCHAR(100),
        @column_a VARCHAR(128),
        @column_b VARCHAR(128),
        @operator VARCHAR(10),
        @target_schema VARCHAR(128),
        @target_table VARCHAR(128),
        @target_column VARCHAR(128),
        @source_key VARCHAR(128),
        @target_key VARCHAR(128),
        @ref_schema VARCHAR(128),
        @ref_table VARCHAR(128),
        @ref_column VARCHAR(128),
        @source_schema VARCHAR(128),
        @source_table VARCHAR(128),
        @source_value VARCHAR(128),
        @other_schema VARCHAR(128),
        @other_table VARCHAR(128),
        @other_column VARCHAR(128),
        @qcol NVARCHAR(300),
        @qtable NVARCHAR(600);

    DECLARE issue_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT DISTINCT
            c.check_id,
            r.rule_code,
            c.schema_name,
            c.table_name,
            c.column_name
        FROM dq.dq_result AS dr
        INNER JOIN dq.dq_check AS c ON dr.check_id = c.check_id
        INNER JOIN dq.dq_rule AS r ON c.rule_id = r.rule_id
        WHERE dr.execution_id = @execution_id
          AND dr.status IN ('WARNING','FAIL')
          AND r.rule_code IN
          (
              'COMPLETENESS','UNIQUENESS','VALID_EMAIL','VALID_FORMAT',
              'VALID_PATTERN','VALID_SUFFIX','VALID_ALLOWED_VALUES',
              'VALID_RANGE','VALID_DATE_RANGE','VALID_PRECISION','FRESHNESS',
              'CROSS_COLUMN','CROSS_TABLE','REFERENTIAL_INTEGRITY',
              'ACCURACY','CONSISTENCY'
          );

    OPEN issue_cursor;
    FETCH NEXT FROM issue_cursor
        INTO @check_id,@rule_code,@schema_name,@table_name,@column_name;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @sql = NULL;
        SET @p = NULL;
        SET @p1 = NULL;
        SET @p2 = NULL;
        SET @p3 = NULL;
        SET @p6 = NULL;
        SET @column_a = NULL;
        SET @column_b = NULL;
        SET @operator = NULL;
        SET @target_schema = NULL;
        SET @target_table = NULL;
        SET @target_column = NULL;
        SET @source_key = NULL;
        SET @target_key = NULL;
        SET @ref_schema = NULL;
        SET @ref_table = NULL;
        SET @ref_column = NULL;
        SET @source_schema = NULL;
        SET @source_table = NULL;
        SET @source_value = NULL;
        SET @other_schema = NULL;
        SET @other_table = NULL;
        SET @other_column = NULL;

        SELECT
            @p = MAX(CASE
                WHEN parameter_name IN ('PATTERN','ALLOWED_VALUES','SUFFIX','MAX_AGE','DECIMAL_PLACES')
                THEN parameter_value END),
            @p1 = MAX(CASE
                WHEN parameter_name IN ('MIN_VALUE','MIN_DATE')
                THEN parameter_value END),
            @p2 = MAX(CASE
                WHEN parameter_name IN ('MAX_VALUE','MAX_DATE','TIME_UNIT')
                THEN parameter_value END),
            @p3 = MAX(CASE WHEN parameter_name = 'FORMAT_TYPE' THEN parameter_value END),
            @column_a = MAX(CASE WHEN parameter_name = 'COLUMN_A' THEN parameter_value END),
            @column_b = MAX(CASE WHEN parameter_name = 'COLUMN_B' THEN parameter_value END),
            @operator = MAX(CASE WHEN parameter_name = 'OPERATOR' THEN parameter_value END),
            @target_schema = MAX(CASE WHEN parameter_name = 'TARGET_SCHEMA' THEN parameter_value END),
            @target_table = MAX(CASE WHEN parameter_name = 'TARGET_TABLE' THEN parameter_value END),
            @target_column = MAX(CASE WHEN parameter_name = 'TARGET_COLUMN' THEN parameter_value END),
            @source_key = MAX(CASE WHEN parameter_name = 'SOURCE_KEY_COLUMN' THEN parameter_value END),
            @target_key = MAX(CASE WHEN parameter_name = 'TARGET_KEY_COLUMN' THEN parameter_value END),
            @ref_schema = MAX(CASE WHEN parameter_name = 'REF_SCHEMA' THEN parameter_value END),
            @ref_table = MAX(CASE WHEN parameter_name = 'REF_TABLE' THEN parameter_value END),
            @ref_column = MAX(CASE WHEN parameter_name = 'REF_COLUMN' THEN parameter_value END),
            @source_schema = MAX(CASE WHEN parameter_name = 'SOURCE_SCHEMA' THEN parameter_value END),
            @source_table = MAX(CASE WHEN parameter_name = 'SOURCE_TABLE' THEN parameter_value END),
            @source_value = MAX(CASE WHEN parameter_name = 'SOURCE_VALUE_COLUMN' THEN parameter_value END),
            @p6 = MAX(CASE WHEN parameter_name = 'TOLERANCE' THEN parameter_value END),
            @other_schema = MAX(CASE WHEN parameter_name = 'OTHER_SCHEMA' THEN parameter_value END),
            @other_table = MAX(CASE WHEN parameter_name = 'OTHER_TABLE' THEN parameter_value END),
            @other_column = MAX(CASE WHEN parameter_name = 'OTHER_COLUMN' THEN parameter_value END)
        FROM dq.dq_check_parameters
        WHERE check_id = @check_id;

        SET @qcol = QUOTENAME(@column_name);
        SET @qtable = QUOTENAME(@schema_name) + N'.' + QUOTENAME(@table_name);

        IF @rule_code = 'COMPLETENESS'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),'+@qcol+N'),
                       ''MISSING_VALUE'',''Value is NULL or blank''
                FROM '+@qtable+N'
                WHERE '+@qcol+N' IS NULL
                   OR LTRIM(RTRIM(CONVERT(VARCHAR(MAX),'+@qcol+N')))='''';';
        END
        ELSE IF @rule_code = 'UNIQUENESS'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),t.'+@qcol+N'),
                       ''DUPLICATE_VALUE'',''Value occurs more than once''
                FROM '+@qtable+N' t
                WHERE EXISTS
                (
                    SELECT 1
                    FROM '+@qtable+N' d
                    WHERE (t.'+@qcol+N' = d.'+@qcol+N'
                           OR (t.'+@qcol+N' IS NULL AND d.'+@qcol+N' IS NULL))
                    GROUP BY d.'+@qcol+N'
                    HAVING COUNT(*) > 1
                );';
        END
        ELSE IF @rule_code = 'VALID_EMAIL'
              OR (@rule_code = 'VALID_FORMAT' AND UPPER(ISNULL(@p3,'')) = 'EMAIL')
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),'+@qcol+N'),
                       ''INVALID_EMAIL'',''Email does not match expected format''
                FROM '+@qtable+N'
                WHERE '+@qcol+N' IS NULL
                   OR LTRIM(RTRIM(CONVERT(VARCHAR(MAX),'+@qcol+N')))=''''
                   OR '+@qcol+N' NOT LIKE ''%@%.__%''
                   OR '+@qcol+N' LIKE ''% %'';';
        END
        ELSE IF @rule_code = 'VALID_FORMAT'
             AND UPPER(ISNULL(@p3,'')) = 'NL_POSTCODE'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),'+@qcol+N'),
                       ''INVALID_POSTCODE'',''Postcode does not match Dutch postcode format''
                FROM '+@qtable+N'
                WHERE '+@qcol+N' IS NULL
                   OR ('+@qcol+N' NOT LIKE ''[1-9][0-9][0-9][0-9] [A-Z][A-Z]''
                       AND '+@qcol+N' NOT LIKE ''[1-9][0-9][0-9][0-9][A-Z][A-Z]'');';
        END
        ELSE IF @rule_code = 'VALID_PATTERN'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),t.'+@qcol+N'),
                       ''INVALID_PATTERN'',''Value does not match configured pattern''
                FROM '+@qtable+N' t
                WHERE t.'+@qcol+N' IS NULL
                   OR LEN(CONVERT(VARCHAR(500),t.'+@qcol+N')) <> LEN(@p)
                   OR EXISTS
                   (
                       SELECT 1
                       FROM
                       (
                           SELECT TOP (500) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
                           FROM sys.all_objects
                       ) nums
                       CROSS APPLY
                       (
                           SELECT SUBSTRING(@p,nums.n,1) AS expected_char,
                                  SUBSTRING(CONVERT(VARCHAR(500),t.'+@qcol+N'),nums.n,1) AS actual_char
                       ) x
                       WHERE nums.n <= LEN(@p)
                         AND
                         (
                             (x.expected_char=''9'' AND x.actual_char NOT LIKE ''[0-9]'')
                             OR (x.expected_char=''A'' AND x.actual_char COLLATE Latin1_General_100_BIN2 NOT LIKE ''[A-Z]'')
                             OR (x.expected_char=''X'' AND x.actual_char COLLATE Latin1_General_100_BIN2 NOT LIKE ''[A-Za-z0-9]'')
                             OR (x.expected_char NOT IN (''9'',''A'',''X'') AND x.actual_char<>x.expected_char)
                         )
                   );';
        END
        ELSE IF @rule_code = 'VALID_SUFFIX'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),'+@qcol+N'),
                       ''INVALID_SUFFIX'',''Value does not end with configured suffix''
                FROM '+@qtable+N'
                WHERE '+@qcol+N' IS NULL
                   OR LOWER(CONVERT(VARCHAR(1000),'+@qcol+N')) NOT LIKE ''%''+LOWER(@p);';
        END
        ELSE IF @rule_code = 'VALID_ALLOWED_VALUES'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),t.'+@qcol+N'),
                       ''INVALID_ALLOWED_VALUE'',''Value is not in configured allowed values''
                FROM '+@qtable+N' t
                WHERE NOT EXISTS
                (
                    SELECT 1
                    FROM STRING_SPLIT(@p,''|'') a
                    WHERE LTRIM(RTRIM(a.value)) = LTRIM(RTRIM(CONVERT(VARCHAR(500),t.'+@qcol+N')))
                );';
        END
        ELSE IF @rule_code = 'VALID_RANGE'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),t.'+@qcol+N'),
                       ''OUT_OF_RANGE'',''Numeric value is outside configured range''
                FROM '+@qtable+N' t
                WHERE TRY_CONVERT(DECIMAL(38,10),t.'+@qcol+N') IS NULL
                   OR TRY_CONVERT(DECIMAL(38,10),t.'+@qcol+N') < TRY_CONVERT(DECIMAL(38,10),@p1)
                   OR TRY_CONVERT(DECIMAL(38,10),t.'+@qcol+N') > TRY_CONVERT(DECIMAL(38,10),@p2);';
        END
        ELSE IF @rule_code = 'VALID_DATE_RANGE'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),t.'+@qcol+N'),
                       ''OUT_OF_DATE_RANGE'',''Date is outside configured range''
                FROM '+@qtable+N' t
                WHERE TRY_CONVERT(DATE,t.'+@qcol+N') IS NULL
                   OR TRY_CONVERT(DATE,t.'+@qcol+N') < TRY_CONVERT(DATE,@p1)
                   OR TRY_CONVERT(DATE,t.'+@qcol+N') >
                      CASE WHEN UPPER(LTRIM(RTRIM(@p2))) IN (''GETDATE'',''TODAY'')
                           THEN CAST(GETDATE() AS DATE)
                           ELSE TRY_CONVERT(DATE,@p2) END;';
        END
        ELSE IF @rule_code = 'VALID_PRECISION'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),t.'+@qcol+N'),
                       ''INVALID_PRECISION'',''Numeric value has more decimal places than configured''
                FROM '+@qtable+N' t
                WHERE TRY_CONVERT(DECIMAL(38,18),t.'+@qcol+N') IS NULL
                   OR TRY_CONVERT(DECIMAL(38,18),t.'+@qcol+N') <>
                      ROUND(TRY_CONVERT(DECIMAL(38,18),t.'+@qcol+N'),TRY_CONVERT(INT,@p));';
        END
        ELSE IF @rule_code = 'FRESHNESS'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),'+@qcol+N'),
                       ''STALE_VALUE'',''Timestamp is older than configured maximum age''
                FROM '+@qtable+N'
                WHERE '+@qcol+N' IS NULL
                   OR '+@qcol+N' < CASE UPPER(LTRIM(RTRIM(@p2)))
                       WHEN ''MINUTE'' THEN DATEADD(MINUTE,-TRY_CONVERT(INT,@p),SYSDATETIME())
                       WHEN ''HOUR'' THEN DATEADD(HOUR,-TRY_CONVERT(INT,@p),SYSDATETIME())
                       WHEN ''DAY'' THEN DATEADD(DAY,-TRY_CONVERT(INT,@p),SYSDATETIME())
                       WHEN ''WEEK'' THEN DATEADD(WEEK,-TRY_CONVERT(INT,@p),SYSDATETIME())
                     END;';
        END
        ELSE IF @rule_code = 'CROSS_COLUMN'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),t.'+QUOTENAME(@column_a)+N'),
                       ''CROSS_COLUMN_VIOLATION'',''Cross-column comparison failed''
                FROM '+@qtable+N' t
                WHERE t.'+QUOTENAME(@column_a)+N' IS NULL
                   OR t.'+QUOTENAME(@column_b)+N' IS NULL
                   OR NOT (
                       CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@column_a)+N') '+@operator+N'
                       CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@column_b)+N')
                   );';
        END
        ELSE IF @rule_code = 'CROSS_TABLE'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),s.'+@qcol+N'),
                       ''CROSS_TABLE_VIOLATION'',''Cross-table comparison failed or no matching target row exists''
                FROM '+@qtable+N' s
                WHERE NOT EXISTS
                (
                    SELECT 1
                    FROM '+QUOTENAME(@target_schema)+N'.'+QUOTENAME(@target_table)+N' t
                    WHERE CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@target_key)+N') = CONVERT(NVARCHAR(4000),s.'+QUOTENAME(@source_key)+N')
                      AND t.'+QUOTENAME(@target_column)+N' IS NOT NULL
                      AND s.'+@qcol+N' IS NOT NULL
                      AND CONVERT(NVARCHAR(4000),s.'+@qcol+N') '+@operator+N' CONVERT(NVARCHAR(4000),t.'+QUOTENAME(@target_column)+N')
                )
                OR s.'+@qcol+N' IS NULL;';
        END
        ELSE IF @rule_code = 'REFERENTIAL_INTEGRITY'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),s.'+@qcol+N'),
                       ''REFERENTIAL_INTEGRITY_VIOLATION'',''Value does not exist in referenced table''
                FROM '+@qtable+N' s
                WHERE s.'+@qcol+N' IS NULL
                   OR NOT EXISTS
                   (
                       SELECT 1
                       FROM '+QUOTENAME(@ref_schema)+N'.'+QUOTENAME(@ref_table)+N' r
                       WHERE r.'+QUOTENAME(@ref_column)+N' = s.'+@qcol+N'
                   );';
        END
        ELSE IF @rule_code = 'ACCURACY'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),s.'+@qcol+N'),
                       ''ACCURACY_VIOLATION'',''Source value does not match target value''
                FROM '+@qtable+N' s
                LEFT JOIN '+QUOTENAME(@source_schema)+N'.'+QUOTENAME(@source_table)+N' src
                  ON src.'+QUOTENAME(@source_key)+N' = s.'+QUOTENAME(@column_name)+N'
                LEFT JOIN '+QUOTENAME(@target_schema)+N'.'+QUOTENAME(@target_table)+N' tgt
                  ON tgt.'+QUOTENAME(@target_key)+N' = src.'+QUOTENAME(@source_key)+N'
                WHERE src.'+QUOTENAME(@source_key)+N' IS NULL
                   OR tgt.'+QUOTENAME(@target_key)+N' IS NULL
                   OR s.'+@qcol+N' IS NULL
                   OR ABS(TRY_CONVERT(DECIMAL(38,10),s.'+@qcol+N') - TRY_CONVERT(DECIMAL(38,10),tgt.'+QUOTENAME(@target_column)+N')) > TRY_CONVERT(DECIMAL(38,10),COALESCE(@p6,''0''));';
        END
        ELSE IF @rule_code = 'CONSISTENCY'
        BEGIN
            SET @sql = N'
                INSERT INTO dq.dq_issue
                    (execution_id,check_id,record_identifier,column_name,invalid_value,issue_type,issue_description)
                SELECT @eid,@cid,
                       CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(500)),
                       @col,CONVERT(VARCHAR(1000),s.'+@qcol+N'),
                       ''CONSISTENCY_VIOLATION'',''Corresponding value in other table is different or missing''
                FROM '+@qtable+N' s
                LEFT JOIN '+QUOTENAME(@other_schema)+N'.'+QUOTENAME(@other_table)+N' o
                  ON o.'+QUOTENAME(@target_key)+N' = s.'+QUOTENAME(@source_key)+N'
                WHERE o.'+QUOTENAME(@target_key)+N' IS NULL
                   OR s.'+@qcol+N' IS NULL
                   OR CONVERT(NVARCHAR(4000),s.'+@qcol+N') <> CONVERT(NVARCHAR(4000),o.'+QUOTENAME(@other_column)+N');';
        END

        IF @sql IS NOT NULL
        BEGIN
            EXEC sys.sp_executesql
                @sql,
                N'@eid INT,@cid INT,@col VARCHAR(128),@p VARCHAR(500),@p1 VARCHAR(500),@p2 VARCHAR(500),@p3 VARCHAR(500),@p6 VARCHAR(100)',
                @eid=@execution_id,
                @cid=@check_id,
                @col=@column_name,
                @p=@p,
                @p1=@p1,
                @p2=@p2,
                @p3=@p3,
                @p6=@p6;
        END

        FETCH NEXT FROM issue_cursor
            INTO @check_id,@rule_code,@schema_name,@table_name,@column_name;
    END;

    CLOSE issue_cursor;
    DEALLOCATE issue_cursor;
END;