/*
    Test table for dbo.dim_customer.
    Includes every column referenced by sample_dq_configuration.sql.
*/

IF OBJECT_ID('[dbo].[dim_customer]', 'U') IS NOT NULL
    DROP TABLE [dbo].[dim_customer];

CREATE TABLE [dbo].[dim_customer]
(
    customer_id       INT            NOT NULL,
    customer_number   VARCHAR(20)    NULL,
    name              VARCHAR(100)   NULL,
    email             VARCHAR(255)   NULL,
    work_email        VARCHAR(255)   NULL,
    mobile_number     VARCHAR(20)    NULL,
    post_code         VARCHAR(10)    NULL,
    licence_plate     VARCHAR(10)    NULL,
    active            BIT            NULL,
    registration_date DATE           NULL,
    birth_date        DATE           NULL,
    last_updated      DATETIME2(7)   NULL,
    credit_limit      DECIMAL(18,2)  NULL,
    order_count       INT            NULL,

    CONSTRAINT PK_dim_customer
        PRIMARY KEY (customer_id)
);
