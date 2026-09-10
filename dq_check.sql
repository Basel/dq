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
	[severity_code] [int] NULL)