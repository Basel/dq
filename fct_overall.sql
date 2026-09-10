USE [master]
GO

CREATE TABLE [dq].[fct_overall](
    [execution_id] [int] NOT NULL,
    [adjusted_dq] [decimal](5, 2) NOT NULL,
    CONSTRAINT [PK_fct_overall] PRIMARY KEY CLUSTERED ([execution_id] ASC)
);
GO
