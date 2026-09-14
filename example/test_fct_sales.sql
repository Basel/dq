/*
    Test table for dbo.fct_sales.
    Includes every column referenced by sample_dq_configuration.sql.
*/

IF OBJECT_ID('[dbo].[fct_sales]', 'U') IS NOT NULL
    DROP TABLE [dbo].[fct_sales];

CREATE TABLE [dbo].[fct_sales]
(
    sale_id          INT            NOT NULL,
    customer_id      INT            NULL,
    customer_number  VARCHAR(20)    NULL,
    amount           DECIMAL(18,2)  NULL,
    refer_code       VARCHAR(20)    NULL,
    purchase_date    DATE           NULL,
    shipment_date    DATE           NULL,
    quantity         INT            NULL,
    unit_price       DECIMAL(18,4)  NULL,
    total_amount     DECIMAL(18,4)  NULL,
    last_updated     DATETIME2(7)   NULL,
    status           VARCHAR(20)    NULL,

    CONSTRAINT PK_fct_sales
        PRIMARY KEY (sale_id)
);
