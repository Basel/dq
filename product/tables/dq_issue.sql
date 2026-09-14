/*
    Data Quality Issues

    Stores row-level issues identified for checks that return WARNING or FAIL.
    The table provides the detailed issue evidence behind aggregated results
    stored in dq_result.
*/
CREATE TABLE [dq].[dq_issue](
	[issue_id] [bigint] IDENTITY(1,1) NOT NULL,
	[execution_id] [int] NOT NULL,
	[check_id] [int] NOT NULL,
	[record_identifier] [varchar](500) NULL,
	[column_name] [varchar](128) NULL,
	[invalid_value] [varchar](1000) NULL,
	[issue_type] [varchar](100) NOT NULL,
	[issue_description] [varchar](1000) NULL,
	[detected_at] [datetime2](7) NOT NULL
        CONSTRAINT DF_dq_issue_detected_at DEFAULT SYSDATETIME()
)
