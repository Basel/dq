/*
    Data Quality Check Parameters

    Stores rule-specific configuration for individual checks.
    Parameters are intentionally stored as VARCHAR so each rule can define
    its own configuration format (for example numeric limits, dates, lists,
    patterns, operators, or time units).
*/
CREATE TABLE [dq].[dq_check_parameters](
	[check_id] [int] NOT NULL,
	[parameter_name] [varchar](100) NOT NULL,
	[parameter_value] [varchar](500) NOT NULL
)
