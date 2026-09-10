USE [master]
GO

CREATE OR ALTER PROCEDURE [dq].[sp_dq_overall]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @adjusted_dq DECIMAL(5,2);

    SELECT
        @adjusted_dq =
            CASE
                WHEN SUM(r.q_weight) = 0 THEN 0
                ELSE CAST(
                    SUM(
                        CAST(r.quality_percentage AS DECIMAL(18,4))
                        * r.q_weight
                    ) / SUM(r.q_weight)
                    AS DECIMAL(5,2)
                )
            END
    FROM dq.dq_result r
    WHERE r.execution_id = @execution_id
      AND r.q_weight IS NOT NULL;

    SET @adjusted_dq = ISNULL(@adjusted_dq, 0);

    INSERT INTO dq.fct_overall (
        execution_id,
        adjusted_dq
    )
    VALUES (
        @execution_id,
        @adjusted_dq
    );
END;
GO
