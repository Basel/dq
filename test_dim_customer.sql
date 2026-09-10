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

    CONSTRAINT PK_dim_customer
        PRIMARY KEY (customer_id)
);
