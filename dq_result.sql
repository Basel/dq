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
	[execution_time_ms] [int] NULL)