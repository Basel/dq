/*
    Data Quality Execution

    Stores one record for each run of the DQ engine, including start/end
    timestamps, overall execution status, and how the run was triggered.
*/
CREATE TABLE [dq].[dq_execution](
	[execution_id] [int] IDENTITY(1,1) NOT NULL,
	[start_time] [datetime2](7) NOT NULL,
	[end_time] [datetime2](7) NULL,
	[status] [varchar](20) NOT NULL,
	[trigger_type] [varchar](20) NOT NULL
)
