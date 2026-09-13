/*
    Data Quality Check Configuration

    Stores the individual checks that the DQ engine executes against source data.

    Severity is stored as a business-friendly label and severity_code is its
    numeric translation used by the scoring engine:
        Low      = 1
        Medium   = 2
        High     = 3
        Critical = 4

    severity_code is used together with dq_rule.significance to calculate the
    quality weight (q_weight = severity_code * significance).
*/
CREATE TABLE [dq].[dq_check](
	[check_id] [int] IDENTITY(1001,1) NOT NULL,
	[rule_id] [int] NOT NULL,
	[schema_name] [varchar](128) NOT NULL,
	[table_name] [varchar](128) NOT NULL,
	[column_name] [varchar](128) NULL,
	[active] [bit] NOT NULL,
	[severity] [varchar](20) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NULL,
	[severity_code] [int] NULL
)
