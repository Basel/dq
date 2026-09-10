/*
    Sample DQ configuration for testing the DQ engine.

    Example source tables:
        dbo.dim_customer
        dbo.fct_sales

    This script populates only the DQ configuration tables:
        dq.dq_rule
        dq.dq_check
        dq.dq_check_parameters
        dq.dq_threshold

    Run the DQ table creation scripts first.

    Notes:
    - severity_code is the numeric translation of severity:
          Low = 1, Medium = 2, High = 3, Critical = 4
    - significance ranges from 1 to 5.
    - quality thresholds use the 0-1 scale (1.00 = 100%).
    - The current VALID_PATTERN engine uses:
          9 = digit, A = letter, X = letter or digit
      and treats all other characters as literals.
*/

SET XACT_ABORT ON;
BEGIN TRANSACTION;

/* ============================================================
   1. RULE CATALOGUE
   ============================================================ */

INSERT INTO dq.dq_rule
    (rule_code, name, rule_type, description, significance)
SELECT v.rule_code, v.name, v.rule_type, v.description, v.significance
FROM (VALUES
    ('COMPLETENESS', 'Completeness', 'COMPLETENESS', 'Checks that required values are populated.', 5),
    ('UNIQUENESS', 'Uniqueness', 'UNIQUENESS', 'Checks that values are not duplicated.', 5),
    ('VALID_EMAIL', 'Valid email', 'VALIDITY', 'Checks basic email syntax.', 4),
    ('VALID_PATTERN', 'Valid pattern', 'VALIDITY', 'Checks a value against a configured pattern.', 4),
    ('VALID_ALLOWED_VALUES', 'Allowed values', 'VALIDITY', 'Checks that values belong to a configured list.', 4),
    ('VALID_PRECISION', 'Decimal precision', 'VALIDITY', 'Checks numeric values and maximum decimal places.', 4),
    ('VALID_RANGE', 'Valid range', 'VALIDITY', 'Checks that numeric values are within a configured range.', 4),
    ('CROSS_COLUMN', 'Cross-column comparison', 'CONSISTENCY', 'Checks a relationship between two columns in the same table.', 5),
    ('REFERENTIAL_INTEGRITY', 'Referential integrity', 'CONSISTENCY', 'Checks that values exist in a referenced table and column.', 5)
) v(rule_code, name, rule_type, description, significance)
WHERE NOT EXISTS (
    SELECT 1
    FROM dq.dq_rule r
    WHERE r.rule_code = v.rule_code
);

/* Resolve rule IDs without relying on identity values. */
DECLARE
    @rule_completeness INT = (SELECT rule_id FROM dq.dq_rule WHERE rule_code = 'COMPLETENESS'),
    @rule_uniqueness INT = (SELECT rule_id FROM dq.dq_rule WHERE rule_code = 'UNIQUENESS'),
    @rule_valid_email INT = (SELECT rule_id FROM dq.dq_rule WHERE rule_code = 'VALID_EMAIL'),
    @rule_valid_pattern INT = (SELECT rule_id FROM dq.dq_rule WHERE rule_code = 'VALID_PATTERN'),
    @rule_allowed_values INT = (SELECT rule_id FROM dq.dq_rule WHERE rule_code = 'VALID_ALLOWED_VALUES'),
    @rule_precision INT = (SELECT rule_id FROM dq.dq_rule WHERE rule_code = 'VALID_PRECISION'),
    @rule_range INT = (SELECT rule_id FROM dq.dq_rule WHERE rule_code = 'VALID_RANGE'),
    @rule_cross_column INT = (SELECT rule_id FROM dq.dq_rule WHERE rule_code = 'CROSS_COLUMN'),
    @rule_referential INT = (SELECT rule_id FROM dq.dq_rule WHERE rule_code = 'REFERENTIAL_INTEGRITY');

/*
   Internal mapping used to connect each example check to its generated check_id.
   check_key is only used by this script and is not stored in the DQ model.
*/
DECLARE @CheckMap TABLE
(
    check_key VARCHAR(100) NOT NULL,
    check_id INT NOT NULL
);

/* ============================================================
   2. CHECKS FOR dbo.dim_customer
   ============================================================ */

DECLARE @new_check TABLE (check_id INT);

/* name: always filled in */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_completeness, 'dbo', 'dim_customer', 'name', 1, 'Critical', SYSDATETIME(), SYSDATETIME(), 4);
INSERT INTO @CheckMap VALUES ('customer_name_completeness', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* email: valid email */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_valid_email, 'dbo', 'dim_customer', 'email', 1, 'High', SYSDATETIME(), SYSDATETIME(), 3);
INSERT INTO @CheckMap VALUES ('customer_email_valid', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* customer_number: always filled */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_completeness, 'dbo', 'dim_customer', 'customer_number', 1, 'Critical', SYSDATETIME(), SYSDATETIME(), 4);
INSERT INTO @CheckMap VALUES ('customer_number_completeness', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* customer_number: no duplicates */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_uniqueness, 'dbo', 'dim_customer', 'customer_number', 1, 'Critical', SYSDATETIME(), SYSDATETIME(), 4);
INSERT INTO @CheckMap VALUES ('customer_number_uniqueness', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* work_email: must be a valid email first */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_valid_email, 'dbo', 'dim_customer', 'work_email', 1, 'High', SYSDATETIME(), SYSDATETIME(), 3);
INSERT INTO @CheckMap VALUES ('work_email_valid', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* mobile_number: exactly 10 digits and starts with 0 */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_valid_pattern, 'dbo', 'dim_customer', 'mobile_number', 1, 'High', SYSDATETIME(), SYSDATETIME(), 3);
INSERT INTO @CheckMap VALUES ('mobile_number_pattern', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* post_code: ####XX, no spaces */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_valid_pattern, 'dbo', 'dim_customer', 'post_code', 1, 'High', SYSDATETIME(), SYSDATETIME(), 3);
INSERT INTO @CheckMap VALUES ('post_code_pattern', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* licence_plate: example Dutch plate format AA-99-99.
   See the notes below: Dutch plates have multiple valid formats. */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_valid_pattern, 'dbo', 'dim_customer', 'licence_plate', 1, 'High', SYSDATETIME(), SYSDATETIME(), 3);
INSERT INTO @CheckMap VALUES ('licence_plate_pattern', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* active: only 0 or 1 */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_allowed_values, 'dbo', 'dim_customer', 'active', 1, 'High', SYSDATETIME(), SYSDATETIME(), 3);
INSERT INTO @CheckMap VALUES ('customer_active_allowed_values', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* ============================================================
   3. CHECKS FOR dbo.fct_sales
   ============================================================ */

/* customer_number: always filled */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_completeness, 'dbo', 'fct_sales', 'customer_number', 1, 'Critical', SYSDATETIME(), SYSDATETIME(), 4);
INSERT INTO @CheckMap VALUES ('sales_customer_number_completeness', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* amount: numeric and maximum 2 decimal places */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_precision, 'dbo', 'fct_sales', 'amount', 1, 'High', SYSDATETIME(), SYSDATETIME(), 3);
INSERT INTO @CheckMap VALUES ('sales_amount_precision', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* amount: never exceeds 3000 */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_range, 'dbo', 'fct_sales', 'amount', 1, 'High', SYSDATETIME(), SYSDATETIME(), 3);
INSERT INTO @CheckMap VALUES ('sales_amount_range', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* amount: numeric / no letters is already enforced by VALID_PRECISION above. */

/* refer_code: exactly 6 digits */
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_valid_pattern, 'dbo', 'fct_sales', 'refer_code', 1, 'High', SYSDATETIME(), SYSDATETIME(), 3);
INSERT INTO @CheckMap VALUES ('sales_refer_code_pattern', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/* ============================================================
   4. CROSS-TABLE CHECKS
   ============================================================ */

/*
   customer_id in fct_sales must exist in dim_customer.customer_id.
*/
INSERT INTO dq.dq_check
    (rule_id, schema_name, table_name, column_name, active, severity, created_at, updated_at, severity_code)
OUTPUT inserted.check_id INTO @new_check
VALUES
    (@rule_referential, 'dbo', 'fct_sales', 'customer_id', 1, 'Critical', SYSDATETIME(), SYSDATETIME(), 4);
INSERT INTO @CheckMap VALUES ('sales_customer_id_referential', (SELECT check_id FROM @new_check));
DELETE FROM @new_check;

/*
   registration_date in dim_customer must not be after purchase_date in fct_sales.

   IMPORTANT: the current CROSS_COLUMN rule compares two columns within
   the SAME table. It cannot currently express this cross-table date
   comparison. Therefore no dq_check is inserted for it here.

   This requirement should be added to the engine as a cross-table
   comparison/business-rule capability before configuring it.
*/

/* ============================================================
   5. CHECK PARAMETERS
   ============================================================ */

/* Mobile number: 0 + nine digits = 10 digits total */
INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'PATTERN', '0999999999'
FROM @CheckMap WHERE check_key = 'mobile_number_pattern';

/* Postcode: four digits + two uppercase letters, no spaces */
INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'PATTERN', '9999AA'
FROM @CheckMap WHERE check_key = 'post_code_pattern';

/* Dutch licence plate example: AA-99-99 */
INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'PATTERN', 'AA-99-99'
FROM @CheckMap WHERE check_key = 'licence_plate_pattern';

/* Active: only 0 or 1 */
INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'ALLOWED_VALUES', '0|1'
FROM @CheckMap WHERE check_key = 'customer_active_allowed_values';

/* Amount: numeric and at most 2 decimal places */
INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'DECIMAL_PLACES', '2'
FROM @CheckMap WHERE check_key = 'sales_amount_precision';

/* Amount: minimum 0 and maximum 3000.
   Change MIN_VALUE if negative sales/credits are valid in your model. */
INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'MIN_VALUE', '0'
FROM @CheckMap WHERE check_key = 'sales_amount_range';

INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'MAX_VALUE', '3000'
FROM @CheckMap WHERE check_key = 'sales_amount_range';

/* Refer code: exactly 6 digits */
INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'PATTERN', '999999'
FROM @CheckMap WHERE check_key = 'sales_refer_code_pattern';

/* Referential integrity: fct_sales.customer_id -> dim_customer.customer_id */
INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'REF_SCHEMA', 'dbo'
FROM @CheckMap WHERE check_key = 'sales_customer_id_referential';

INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'REF_TABLE', 'dim_customer'
FROM @CheckMap WHERE check_key = 'sales_customer_id_referential';

INSERT INTO dq.dq_check_parameters (check_id, parameter_name, parameter_value)
SELECT check_id, 'REF_COLUMN', 'customer_id'
FROM @CheckMap WHERE check_key = 'sales_customer_id_referential';

/* ============================================================
   6. THRESHOLDS
   ============================================================ */

/* For "always" / structural requirements, any failure is a FAIL. */
INSERT INTO dq.dq_threshold (check_id, warning_threshold, failure_threshold)
SELECT check_id, 1.00, 1.00
FROM @CheckMap
WHERE check_key IN
(
    'customer_name_completeness',
    'customer_number_completeness',
    'customer_number_uniqueness',
    'sales_customer_number_completeness',
    'sales_amount_precision',
    'sales_amount_range',
    'sales_customer_id_referential'
);

/* Format/validity checks: 95%+ is a warning, below 95% is a fail. */
INSERT INTO dq.dq_threshold (check_id, warning_threshold, failure_threshold)
SELECT check_id, 1.00, 0.95
FROM @CheckMap
WHERE check_key IN
(
    'customer_email_valid',
    'work_email_valid',
    'mobile_number_pattern',
    'post_code_pattern',
    'licence_plate_pattern',
    'customer_active_allowed_values',
    'sales_refer_code_pattern'
);

COMMIT TRANSACTION;

/*
   Review the generated configuration:
*/
SELECT
    c.check_id,
    r.rule_code,
    c.schema_name,
    c.table_name,
    c.column_name,
    c.severity,
    c.severity_code,
    r.significance,
    t.warning_threshold,
    t.failure_threshold
FROM dq.dq_check c
INNER JOIN dq.dq_rule r
    ON c.rule_id = r.rule_id
LEFT JOIN dq.dq_threshold t
    ON c.check_id = t.check_id
WHERE c.table_name IN ('dim_customer', 'fct_sales')
ORDER BY c.table_name, c.check_id;
