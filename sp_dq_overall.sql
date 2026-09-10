USE [master]
GO

/*
    Calculates and stores the adjusted overall DQ score for one execution.

    The score is a weighted average of all check results for the execution:
        SUM(quality_percentage * q_weight) / SUM(q_weight)

    q_weight = severity_code * significance.
    Severity: Low=1, Medium=2, High=3, Critical=4.
    Significance ranges from 1 to 5.

    quality_percentage and adjusted_dq use a 0-1 ratio scale.
*/
CREATE OR ALTER PROCEDURE [dq].[sp_dq_overall]
    @execution_id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE
        @adjusted_dq DECIMAL(5,2);

    -- Calculate the weighted DQ score across all checks in this execution.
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

    -- Store one final overall score per execution.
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
