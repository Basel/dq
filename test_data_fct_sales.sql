/*
    Test data for dbo.fct_sales
    ----------------------------
    350 rows are generated intentionally with a mixture of valid and invalid values.

    Intentional DQ issues include:
      - NULL customer numbers
      - Invalid customer IDs for referential-integrity testing
      - NULL/invalid amounts and amounts outside the configured range
      - Invalid refer codes
      - Purchase dates before registration dates for cross-table testing

    Note:
      amount is DECIMAL(18,2), so the configured 2-decimal precision rule will
      naturally pass for stored values. Range testing can still be exercised.
*/

;WITH Numbers AS
(
    SELECT TOP (350)
           ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a
    CROSS JOIN sys.all_objects b
)
INSERT INTO [dbo].[fct_sales]
(
    sale_id,
    customer_id,
    customer_number,
    amount,
    refer_code,
    purchase_date
)
SELECT
    n,

    /* Some keys deliberately do not exist in dim_customer */
    CASE
        WHEN n % 29 = 0 THEN 9999
        WHEN n % 47 = 0 THEN NULL
        ELSE ((n - 1) % 350) + 1
    END,

    /* Some required values are NULL/blank */
    CASE
        WHEN n % 31 = 0 THEN NULL
        WHEN n % 43 = 0 THEN '   '
        /* Deliberate mismatch against dim_customer for consistency/accuracy testing */
        WHEN n % 37 = 0 THEN CONCAT('CUST-X', RIGHT('000' + CAST(n AS VARCHAR(3)), 3))
        ELSE CONCAT('CUST-', RIGHT('000' + CAST(n AS VARCHAR(3)), 3))
    END,

    /* Valid amounts plus NULL, negative and over-limit values */
    CASE
        WHEN n % 41 = 0 THEN NULL
        WHEN n % 17 = 0 THEN CAST(-25.00 - n AS DECIMAL(18,2))
        WHEN n % 23 = 0 THEN CAST(3500.00 + n AS DECIMAL(18,2))
        WHEN n % 19 = 0 THEN CAST(3000.00 AS DECIMAL(18,2))
        ELSE CAST((n * 17.35) % 2950.00 AS DECIMAL(18,2))
    END,

    /* Expected pattern: 999999 */
    CASE
        WHEN n % 13 = 0 THEN 'ABC123'
        WHEN n % 27 = 0 THEN '12345'
        WHEN n % 61 = 0 THEN NULL
        WHEN n % 73 = 0 THEN '1234567'
        ELSE RIGHT('000000' + CAST((n * 37) % 1000000 AS VARCHAR(6)), 6)
    END,

    /* Mostly valid dates, with deliberate dates before registration_date */
    CASE
        WHEN n % 11 = 0 THEN DATEADD(DAY, -200, CAST('2026-09-01' AS DATE))
        WHEN n % 37 = 0 THEN DATEADD(DAY, -150, CAST('2026-09-01' AS DATE))
        ELSE DATEADD(DAY, -(n % 60), CAST('2026-09-01' AS DATE))
    END
FROM Numbers;
