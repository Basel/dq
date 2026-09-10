/*
    Test data for dbo.fct_sales
    ----------------------------
    350 rows are generated intentionally with a mixture of valid and invalid values.

    Intentional DQ issues include:
      - NULL customer numbers
      - Invalid customer IDs for referential-integrity testing
      - NULL/invalid amounts and amounts outside the configured range
      - Invalid refer codes
      - Purchase dates outside the configured range
      - Shipment dates before purchase dates for CROSS_COLUMN testing
      - Invalid quantities
      - Unit prices with more than two decimal places
      - Stale timestamps
      - Invalid statuses
*/

;WITH Numbers AS
(
    SELECT TOP (350)
           ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a
    CROSS JOIN sys.all_objects b
), SalesBase AS
(
    SELECT
        n,
        CASE
            WHEN n % 11 = 0 THEN DATEADD(DAY, -200, CAST('2026-09-01' AS DATE))
            WHEN n % 37 = 0 THEN DATEADD(DAY, -150, CAST('2026-09-01' AS DATE))
            ELSE DATEADD(DAY, -(n % 60), CAST('2026-09-01' AS DATE))
        END AS purchase_date
    FROM Numbers
)
INSERT INTO [dbo].[fct_sales]
(
    sale_id,
    customer_id,
    customer_number,
    amount,
    refer_code,
    purchase_date,
    shipment_date,
    quantity,
    unit_price,
    total_amount,
    last_updated,
    status
)
SELECT
    n,

    CASE
        WHEN n % 29 = 0 THEN 9999
        WHEN n % 47 = 0 THEN NULL
        ELSE ((n - 1) % 350) + 1
    END,

    CASE
        WHEN n % 31 = 0 THEN NULL
        WHEN n % 43 = 0 THEN '   '
        WHEN n % 37 = 0 THEN CONCAT('CUST-X', RIGHT('000' + CAST(n AS VARCHAR(3)), 3))
        ELSE CONCAT('CUST-', RIGHT('000' + CAST(n AS VARCHAR(3)), 3))
    END,

    CASE
        WHEN n % 41 = 0 THEN NULL
        WHEN n % 17 = 0 THEN CAST(-25.00 - n AS DECIMAL(18,2))
        WHEN n % 23 = 0 THEN CAST(3500.00 + n AS DECIMAL(18,2))
        WHEN n % 19 = 0 THEN CAST(3000.00 AS DECIMAL(18,2))
        ELSE CAST((n * 17.35) % 2950.00 AS DECIMAL(18,2))
    END,

    CASE
        WHEN n % 13 = 0 THEN 'ABC123'
        WHEN n % 27 = 0 THEN '12345'
        WHEN n % 61 = 0 THEN NULL
        WHEN n % 73 = 0 THEN '1234567'
        ELSE RIGHT('000000' + CAST((n * 37) % 1000000 AS VARCHAR(6)), 6)
    END,

    purchase_date,

    /* Most shipments occur after purchase; some deliberately occur before it. */
    CASE
        WHEN n % 17 = 0 THEN DATEADD(DAY, -2, purchase_date)
        WHEN n % 31 = 0 THEN NULL
        ELSE DATEADD(DAY, 1 + (n % 7), purchase_date)
    END,

    /* Configured range: 1-100. */
    CASE
        WHEN n % 29 = 0 THEN 0
        WHEN n % 41 = 0 THEN -3
        WHEN n % 53 = 0 THEN 150
        WHEN n % 67 = 0 THEN NULL
        ELSE 1 + (n % 20)
    END,

    /* DECIMAL(18,4) intentionally allows precision failures. */
    CASE
        WHEN n % 23 = 0 THEN CAST(12.3456 AS DECIMAL(18,4))
        WHEN n % 37 = 0 THEN CAST(99.9999 AS DECIMAL(18,4))
        WHEN n % 61 = 0 THEN NULL
        ELSE CAST(5.00 + ((n * 7) % 1000) / 100.0 AS DECIMAL(18,4))
    END,

    /* Example derived measure for future cross-column rules. */
    CAST(
        (CASE
            WHEN n % 29 = 0 OR n % 41 = 0 OR n % 53 = 0 OR n % 67 = 0 THEN 1
            ELSE 1 + (n % 20)
         END)
        * (CASE
            WHEN n % 23 = 0 THEN 12.3456
            WHEN n % 37 = 0 THEN 99.9999
            WHEN n % 61 = 0 THEN NULL
            ELSE 5.00 + ((n * 7) % 1000) / 100.0
           END)
        AS DECIMAL(18,4)
    ),

    CASE
        WHEN n % 19 = 0 THEN DATEADD(HOUR, -72, SYSDATETIME())
        WHEN n % 29 = 0 THEN DATEADD(HOUR, -30, SYSDATETIME())
        ELSE DATEADD(MINUTE, -(n % 180), SYSDATETIME())
    END,

    CASE
        WHEN n % 29 = 0 THEN 'INVALID'
        WHEN n % 43 = 0 THEN NULL
        WHEN n % 5 = 0 THEN 'PAID'
        WHEN n % 5 = 1 THEN 'SHIPPED'
        WHEN n % 5 = 2 THEN 'CANCELLED'
        ELSE 'NEW'
    END
FROM SalesBase;
