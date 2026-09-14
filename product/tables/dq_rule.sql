/*
    Data Quality Rule Catalogue

    Defines the reusable DQ rules supported by the engine.

    significance indicates the business importance of the rule and ranges
    from 1 to 5, where 5 represents the highest significance.

    The scoring engine combines rule significance with check severity:
        q_weight = severity_code * significance
*/
CREATE TABLE [dq].[dq_rule](
	[rule_id] [int] IDENTITY(1,1) NOT NULL,
	[rule_code] [varchar](50) NOT NULL,
	[name] [varchar](100) NOT NULL,
	[rule_type] [varchar](50) NOT NULL,
	[description] [varchar](500) NULL,
	[significance] [int] NULL
)
