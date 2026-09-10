CREATE TABLE [dq].[dq_rule](
	[rule_id] [int] IDENTITY(1,1) NOT NULL,
	[rule_code] [varchar](50) NOT NULL,
	[name] [varchar](100) NOT NULL,
	[rule_type] [varchar](50) NOT NULL,
	[description] [varchar](500) NULL,
	[significance] [int] NULL)