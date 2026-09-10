/*
    Overall Data Quality Fact

    Stores the final adjusted DQ score for each execution.

    The adjusted score is a weighted average of individual check quality:
        SUM(quality_percentage * q_weight) / SUM(q_weight)

    q_weight is calculated as:
        severity_code * significance

    Severity mapping:
        Low      = 1
        Medium   = 2
        High     = 3
        Critical = 4

    significance ranges from 1 to 5.
*/
USE [master]
GO

CREATE TABLE [dq].[fct_overall](
    [execution_id] [int] NOT NULL,
    [adjusted_dq] [decimal](5, 2) NOT NULL,
    CONSTRAINT [PK_fct_overall] PRIMARY KEY CLUSTERED ([execution_id] ASC)
);
GO