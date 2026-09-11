/*
    Test data for dbo.dim_customer
    --------------------------------
    350,000 rows are generated intentionally with a mixture of valid and invalid values.

    Intentional DQ issues include:
      - NULL/blank required values
      - Duplicate customer numbers
      - Invalid email addresses
      - Invalid mobile number patterns
      - Invalid Dutch postcode patterns
      - Invalid licence plate patterns
      - NULL active values
      - Invalid birth dates
      - Stale customer timestamps
      - Invalid credit limits
      - Dates used by cross-table testing
*/

;WITH Numbers AS
(
    SELECT TOP (350000)
           ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a
    CROSS JOIN sys.all_objects b
    CROSS JOIN (VALUES (1),(2),(3)) v(x)
)
INSERT INTO [dbo].[dim_customer]
(
    customer_id,
    customer_number,
    name,
    email,
    work_email,
    mobile_number,
    post_code,
    licence_plate,
    active,
    registration_date,
    birth_date,
    last_updated,
    credit_limit,
    order_count
)
SELECT
    n,
    CASE
        WHEN n % 50 = 0 THEN CONCAT('CUST-', RIGHT('000000' + CAST(n - 1 AS VARCHAR(6)), 6))
        WHEN n % 37 = 0 THEN NULL
        WHEN n % 41 = 0 THEN '   '
        ELSE CONCAT('CUST-', RIGHT('000000' + CAST(n AS VARCHAR(6)), 6))
    END,
    CASE
        WHEN n % 43 = 0 THEN NULL
        WHEN n % 47 = 0 THEN '   '
        ELSE CONCAT('Customer ', n)
    END,
    CASE
        WHEN n % 29 = 0 THEN CONCAT('customer', n, '@')
        WHEN n % 31 = 0 THEN CONCAT('customer', n, '.example.com')
        WHEN n % 53 = 0 THEN NULL
        ELSE CONCAT('customer', n, '@example.nl')
    END,
    CASE
        WHEN n % 23 = 0 THEN CONCAT('employee', n, '@example')
        WHEN n % 61 = 0 THEN CONCAT('employee', n, 'example.nl')
        ELSE CONCAT('employee', n, '@company.nl')
    END,
    CASE
        WHEN n % 19 = 0 THEN CONCAT('06', RIGHT('00000000' + CAST(n AS VARCHAR(8)), 8))
        WHEN n % 27 = 0 THEN '061234567'
        WHEN n % 59 = 0 THEN NULL
        ELSE CONCAT('0', RIGHT('000000000' + CAST(n AS VARCHAR(9)), 9))
    END,
    CASE
        WHEN n % 17 = 0 THEN CONCAT(RIGHT('000000' + CAST(n AS VARCHAR(6)), 6), '123')
        WHEN n % 33 = 0 THEN CONCAT(RIGHT('000000' + CAST(n AS VARCHAR(6)), 6), 'A')
        WHEN n % 71 = 0 THEN NULL
        ELSE CONCAT(RIGHT('000000' + CAST(1000 + n AS VARCHAR(6)), 6), CHAR(65 + (n % 26)), CHAR(65 + ((n + 5) % 26)))
    END,
    CASE
        WHEN n % 13 = 0 THEN CONCAT('A', CHAR(65 + (n % 26)), '-', RIGHT('00' + CAST(n % 100 AS VARCHAR(2)), 2), '-', RIGHT('00' + CAST((n + 7) % 100 AS VARCHAR(2)), 2))
        WHEN n % 21 = 0 THEN CONCAT('AA', RIGHT('000000' + CAST(n AS VARCHAR(6)), 6))
        WHEN n % 67 = 0 THEN NULL
        ELSE CONCAT(CHAR(65 + (n % 26)), CHAR(65 + ((n + 3) % 26)), '-', RIGHT('00' + CAST(n % 100 AS VARCHAR(2)), 2), '-', RIGHT('00' + CAST((n + 7) % 100 AS VARCHAR(2)), 2))
    END,
    CASE WHEN n % 25 = 0 THEN NULL WHEN n % 2 = 0 THEN 1 ELSE 0 END,
    DATEADD(DAY, -(n % 120), CAST('2026-09-01' AS DATE)),
CASE
    WHEN n % 41 = 0 THEN CAST('1850-01-01' AS DATE)
    WHEN n % 47 = 0 THEN DATEADD(DAY, 30, CAST(GETDATE() AS DATE))
    WHEN n % 53 = 0 THEN NULL
    ELSE DATEADD(
        DAY,
        -(8000 + (n % 3000)),
        CAST(GETDATE() AS DATE)
    )
END,
    CASE
        WHEN n % 17 = 0 THEN DATEADD(HOUR, -72, SYSDATETIME())
        WHEN n % 29 = 0 THEN DATEADD(HOUR, -30, SYSDATETIME())
        ELSE DATEADD(MINUTE, -(n % 180), SYSDATETIME())
    END,
    CASE
        WHEN n % 31 = 0 THEN CAST(-1000.00 AS DECIMAL(18,2))
        WHEN n % 43 = 0 THEN CAST(1500000.00 AS DECIMAL(18,2))
        WHEN n % 59 = 0 THEN NULL
        ELSE CAST(5000.00 + ((n * 137) % 950000) AS DECIMAL(18,2))
    END,
    CASE WHEN n % 37 = 0 THEN NULL ELSE n % 25 END
FROM Numbers;
