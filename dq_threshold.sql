CREATE TABLE [dq].[dq_threshold](
	[threshold_id] [int] IDENTITY(1,1) NOT NULL,
	[check_id] [int] NOT NULL,
	[warning_threshold] [decimal](5, 2) NOT NULL,
	[failure_threshold] [decimal](5, 2) NOT NULL
) ON [PRIMARY]
GO


