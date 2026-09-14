/*
    Data Quality Results

    Stores the result of each check for a specific execution.

    quality_percentage is stored as a ratio from 0 to 1:
        1.00 = 100%
        0.95 = 95%

    q_weight is the weighted importance of the check and is calculated as:
        severity_code * significance

    Severity mapping:
        Low      = 1
        Medium   = 2
        High     = 3
        Critical = 4

    Rule significance ranges from 1 to 5.
*/
CREATE TABLE [dq].[dq_result](
	[result_id] [int] IDENTITY(1,1) NOT NULL,
	[execution_id] [int] NOT NULL,
	[check_id] [int] NOT NULL,
	[records_tested] [int] NOT NULL,
	[records_passed] [int] NOT NULL,
	[records_failed] [int] NOT NULL,
	[quality_percentage] [decimal](5, 2) NOT NULL,
	[status] [varchar](20) NOT NULL,
	[q_weight] [int] NULL,
	[error_message] [varchar](1000) NULL,
	[execution_time_ms] [int] NULL
)
