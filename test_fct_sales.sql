CREATE TABLE [dbo].[fct_sales]
(
    sale_id          INT            NOT NULL,
    customer_id      INT            NULL,
    customer_number  VARCHAR(20)    NULL,
    amount           DECIMAL(18,2)  NULL,
    refer_code       VARCHAR(20)    NULL,
    purchase_date    DATE           NULL,

    CONSTRAINT PK_fct_sales
        PRIMARY KEY (sale_id)
);
