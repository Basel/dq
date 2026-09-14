/*
    Data Quality Thresholds

    Stores the warning and failure thresholds for each configured check.

    Thresholds use the same 0-1 ratio scale as dq_result.quality_percentage:
        1.00 = 100%
        0.95 = 95%

    Status evaluation is performed by the DQ procedures:
        quality >= warning_threshold -> PASS
        quality >= failure_threshold -> WARNING
        otherwise                     -> FAIL
*/
CREATE TABLE [dq].[dq_threshold](
	[threshold_id] [int] IDENTITY(1,1) NOT NULL,
	[check_id] [int] NOT NULL,
	[warning_threshold] [decimal](5, 2) NOT NULL,
	[failure_threshold] [decimal](5, 2) NOT NULL
) ON [PRIMARY]
GO
