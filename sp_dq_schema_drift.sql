USE [master]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE PROCEDURE [dq].[sp_dq_schema_drift]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @check_id INT,@schema_name VARCHAR(128),@table_name VARCHAR(128),@expected_schema VARCHAR(500),
            @warning_threshold DECIMAL(5,2),@failure_threshold DECIMAL(5,2),@severity_code INT,@significance INT,
            @records_tested INT,@records_passed INT,@records_failed INT,@quality_percentage DECIMAL(5,2),@status VARCHAR(20),
            @sql NVARCHAR(MAX),@start_time DATETIME2,@execution_time_ms INT;

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT ch.check_id,ch.schema_name,ch.table_name,p.parameter_value,
           th.warning_threshold,th.failure_threshold,ch.severity_code,r.significance
    FROM dq.dq_check ch
    INNER JOIN dq.dq_rule r ON ch.rule_id=r.rule_id
    INNER JOIN dq.dq_threshold th ON ch.check_id=th.check_id
    INNER JOIN dq.dq_check_parameters p ON ch.check_id=p.check_id AND p.parameter_name='EXPECTED_SCHEMA'
    WHERE ch.active=1 AND r.rule_code='SCHEMA_DRIFT';

    OPEN c;
    FETCH NEXT FROM c INTO @check_id,@schema_name,@table_name,@expected_schema,@warning_threshold,@failure_threshold,@severity_code,@significance;
    WHILE @@FETCH_STATUS=0
    BEGIN
        BEGIN TRY
            SET @start_time=SYSDATETIME();
            CREATE TABLE #expected(column_name SYSNAME NOT NULL,data_type VARCHAR(128) NOT NULL);
            INSERT INTO #expected(column_name,data_type)
            SELECT LTRIM(RTRIM(LEFT(value,CHARINDEX(':',value)-1))),LOWER(LTRIM(RTRIM(SUBSTRING(value,CHARINDEX(':',value)+1,128))))
            FROM STRING_SPLIT(@expected_schema,'|')
            WHERE CHARINDEX(':',value)>1;

            SET @sql=N'
                SELECT @tested=COUNT(1),
                       @passed=SUM(CASE WHEN EXISTS(
                           SELECT 1 FROM #expected e
                           INNER JOIN INFORMATION_SCHEMA.COLUMNS c
                             ON c.TABLE_SCHEMA=@schema_in AND c.TABLE_NAME=@table_in
                            AND c.COLUMN_NAME=e.column_name AND LOWER(c.DATA_TYPE)=e.data_type
                           WHERE e.column_name=x.column_name AND e.data_type=x.data_type)
                           THEN 1 ELSE 0 END)
                FROM #expected x;';
            EXEC sp_executesql @sql,N'@schema_in VARCHAR(128),@table_in VARCHAR(128),@tested INT OUTPUT,@passed INT OUTPUT',
                @schema_in=@schema_name,@table_in=@table_name,@tested=@records_tested OUTPUT,@passed=@records_passed OUTPUT;

            SET @records_tested=ISNULL(@records_tested,0);
            SET @records_passed=ISNULL(@records_passed,0);
            SET @sql=N'
                IF EXISTS(
                    SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS c
                    WHERE c.TABLE_SCHEMA=@schema_in AND c.TABLE_NAME=@table_in
                      AND NOT EXISTS(SELECT 1 FROM #expected e WHERE e.column_name=c.COLUMN_NAME)
                ) SET @extra=1 ELSE SET @extra=0;';
            DECLARE @extra INT=0;
            EXEC sp_executesql @sql,N'@schema_in VARCHAR(128),@table_in VARCHAR(128),@extra INT OUTPUT',@schema_in=@schema_name,@table_in=@table_name,@extra=@extra OUTPUT;
            IF @extra=1 SET @records_passed=0;

            SET @records_failed=CASE WHEN @records_tested>@records_passed THEN @records_tested-@records_passed ELSE 0 END;
            SET @quality_percentage=CASE WHEN @records_tested=0 THEN 0 ELSE CAST(CAST(@records_passed AS DECIMAL(18,4))/@records_tested AS DECIMAL(5,2)) END;
            SET @status=CASE WHEN @quality_percentage>=@warning_threshold THEN 'PASS' WHEN @quality_percentage>=@failure_threshold THEN 'WARNING' ELSE 'FAIL' END;
            SET @execution_time_ms=DATEDIFF(MILLISECOND,@start_time,SYSDATETIME());
            INSERT INTO dq.dq_result(execution_id,check_id,records_tested,records_passed,records_failed,quality_percentage,status,q_weight,execution_time_ms,error_message)
            VALUES(@execution_id,@check_id,@records_tested,@records_passed,@records_failed,@quality_percentage,@status,@severity_code*@significance,@execution_time_ms,NULL);
            DROP TABLE #expected;
        END TRY
        BEGIN CATCH
            IF OBJECT_ID('tempdb..#expected') IS NOT NULL DROP TABLE #expected;
            SET @execution_time_ms=DATEDIFF(MILLISECOND,@start_time,SYSDATETIME());
            INSERT INTO dq.dq_result(execution_id,check_id,records_tested,records_passed,records_failed,quality_percentage,status,q_weight,execution_time_ms,error_message)
            VALUES(@execution_id,@check_id,0,0,0,0,'ERROR',@severity_code*@significance,@execution_time_ms,ERROR_MESSAGE());
        END CATCH;
        FETCH NEXT FROM c INTO @check_id,@schema_name,@table_name,@expected_schema,@warning_threshold,@failure_threshold,@severity_code,@significance;
    END
    CLOSE c;DEALLOCATE c;
END;
GO
