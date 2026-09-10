/*
    Upgrade existing test tables so they contain every column referenced by
    sample_dq_configuration.sql.

    Use this script when the test tables already exist and you do not want to
    drop/recreate them. New columns are added only when missing.
*/

IF OBJECT_ID('[dbo].[dim_customer]', 'U') IS NOT NULL
BEGIN
    IF COL_LENGTH('dbo.dim_customer', 'birth_date') IS NULL
        ALTER TABLE [dbo].[dim_customer] ADD [birth_date] DATE NULL;

    IF COL_LENGTH('dbo.dim_customer', 'last_updated') IS NULL
        ALTER TABLE [dbo].[dim_customer] ADD [last_updated] DATETIME2(7) NULL;

    IF COL_LENGTH('dbo.dim_customer', 'credit_limit') IS NULL
        ALTER TABLE [dbo].[dim_customer] ADD [credit_limit] DECIMAL(18,2) NULL;

    IF COL_LENGTH('dbo.dim_customer', 'order_count') IS NULL
        ALTER TABLE [dbo].[dim_customer] ADD [order_count] INT NULL;
END;

IF OBJECT_ID('[dbo].[fct_sales]', 'U') IS NOT NULL
BEGIN
    IF COL_LENGTH('dbo.fct_sales', 'shipment_date') IS NULL
        ALTER TABLE [dbo].[fct_sales] ADD [shipment_date] DATE NULL;

    IF COL_LENGTH('dbo.fct_sales', 'quantity') IS NULL
        ALTER TABLE [dbo].[fct_sales] ADD [quantity] INT NULL;

    IF COL_LENGTH('dbo.fct_sales', 'unit_price') IS NULL
        ALTER TABLE [dbo].[fct_sales] ADD [unit_price] DECIMAL(18,4) NULL;

    IF COL_LENGTH('dbo.fct_sales', 'total_amount') IS NULL
        ALTER TABLE [dbo].[fct_sales] ADD [total_amount] DECIMAL(18,4) NULL;

    IF COL_LENGTH('dbo.fct_sales', 'last_updated') IS NULL
        ALTER TABLE [dbo].[fct_sales] ADD [last_updated] DATETIME2(7) NULL;

    IF COL_LENGTH('dbo.fct_sales', 'status') IS NULL
        ALTER TABLE [dbo].[fct_sales] ADD [status] VARCHAR(20) NULL;
END;
