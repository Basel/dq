/*
    Migration: add default detection timestamp to dq.dq_issue.

    Required for existing installations where dq_issue already exists.
*/

IF NOT EXISTS (
    SELECT 1
    FROM sys.default_constraints dc
    INNER JOIN sys.columns c
        ON dc.parent_object_id = c.object_id
        AND dc.parent_column_id = c.column_id
    INNER JOIN sys.tables t
        ON c.object_id = t.object_id
    INNER JOIN sys.schemas s
        ON t.schema_id = s.schema_id
    WHERE s.name = 'dq'
      AND t.name = 'dq_issue'
      AND c.name = 'detected_at'
)
BEGIN
    ALTER TABLE [dq].[dq_issue]
        ADD CONSTRAINT [DF_dq_issue_detected_at]
        DEFAULT SYSDATETIME() FOR [detected_at];
END;
