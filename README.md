# SQL Server Data Quality Engine

A configurable, metadata-driven data quality engine for SQL Server. The engine runs reusable DQ rules against configured tables and columns, stores detailed results, calculates a weighted overall data quality score, and can capture individual data-quality issues.

## Supported data quality checks

The product currently supports the following checks.

### 1. Completeness
Checks whether a column contains a value for every record.

- Detects `NULL` values.
- Can treat blank/whitespace strings as missing.
- Parameter: `TREAT_BLANK_AS_NULL`.
- Typical use: required customer name, customer number, dates, IDs.

### 2. Uniqueness
Checks whether values in a column occur only once.

- Detects duplicate values.
- Can treat `NULL` as a failure or allow it.
- Parameter: `TREAT_NULL_AS_FAILURE`.
- Typical use: customer number, invoice number, account number.

### 3. Valid Range
Checks whether numeric values fall within a configured minimum and maximum.

- Inclusive boundaries.
- Non-numeric values fail.
- Parameters: `MIN_VALUE`, `MAX_VALUE`.
- Example: amount between 0 and 3000.

### 4. Valid Date Range
Checks whether dates fall within a configured date range.

- Inclusive boundaries.
- Invalid dates fail.
- Parameters: `MIN_DATE`, `MAX_DATE`.
- Example: a transaction date must fall within the expected reporting period.

### 5. Valid Allowed Values
Checks whether a column contains only values from a configured list.

- Supports multiple allowed values.
- Parameter: `ALLOWED_VALUES` using a pipe-delimited list.
- Examples: `0|1`, `Active|Inactive`, country codes, statuses.

### 6. Valid Precision
Checks numeric values for a maximum number of decimal places.

- Verifies that values are numeric.
- Configurable decimal precision.
- Parameter: `DECIMAL_PLACES`.
- Example: an amount must have no more than 2 decimal places.

### 7. Valid Email
Checks basic email syntax.

- Requires a basic email-style structure.
- Rejects empty values and spaces.
- Does **not** verify that the mailbox actually exists.
- Useful for customer, employee or supplier email fields.

### 8. Valid Format
Checks against built-in formats currently supported by the rule.

Current built-in formats:

- `EMAIL`
- `NL_POSTCODE`

The Dutch postcode format accepts both `1234 AB` and `1234AB`.

### 9. Valid Pattern
Checks a value against a configurable fixed pattern.

Pattern characters:

- `9` = digit
- `A` = letter
- `X` = letter or digit
- Any other character = literal character

Examples:

- `9999AA` → postcode-style value
- `AA-99-99` → licence-plate-style value
- `999999` → six-digit reference code
- `0999999999` → 10-digit number beginning with `0`

Parameter: `PATTERN`.

### 10. Valid Suffix
Checks whether values end with a configured suffix.

- Case-insensitive.
- Generic and reusable for domains, identifiers, file names, codes, etc.
- Parameter: `SUFFIX`.
- Example: `.nl` accepts `john@company.nl` and rejects `john@company.com`.

### 11. Freshness
Checks whether date/time values are recent enough.

- Configurable maximum age.
- Supported units: `MINUTE`, `HOUR`, `DAY`, `WEEK`.
- Parameters: `MAX_AGE`, `TIME_UNIT`.
- Example: every row must have been updated within the last 24 hours.

### 12. Cross-Column Validation
Compares two columns within the same table.

Supported operators:

- `=`
- `<>`
- `<`
- `<=`
- `>`
- `>=`

Examples:

- `start_date <= end_date`
- `minimum_amount <= maximum_amount`
- two related fields must contain matching values.

### 13. Cross-Table Validation
Compares a source-table column with a target-table column through a configurable key relationship.

Supported operators:

- `=`
- `<>`
- `<`
- `<=`
- `>`
- `>=`

The rule supports multiple target rows per source key. A source row must have a matching target key and the configured comparison must hold for all matching target rows.

Examples:

- `dim_customer.registration_date <= fct_sales.purchase_date`
- A transaction value must agree with a related table value.
- A fact-table value must satisfy a business rule against a dimension/reference table.

### 14. Referential Integrity
Checks whether values exist in a referenced table/column.

- Configurable reference schema, table and column.
- Useful even when a physical foreign-key constraint does not exist.
- Example: `fct_sales.customer_id` must exist in `dim_customer.customer_id`.

### 15. Accuracy
Checks whether a target value agrees with a configured trusted source.

- Joins source and target data using configured key columns.
- Supports optional numeric tolerance.
- Parameters include source schema/table, source key, source value, target key and `TOLERANCE`.
- Example: imported customer or financial values must match a trusted source system.

### 16. Consistency
Checks whether corresponding values are consistent between two datasets/tables.

- Joins records using configurable source and target keys.
- Compares configured columns.
- Useful for bronze/silver, staging/warehouse or replicated data comparisons.

### 17. Volume
Checks whether a table contains an expected number of rows.

- Supports minimum row count.
- Supports maximum row count.
- Can use either boundary or both.
- Parameters: `MIN_ROWS`, `MAX_ROWS`.
- Examples: detect unexpectedly empty tables or unusually large/small loads.

### 18. Schema Drift
Checks whether the actual table structure matches an expected schema.

- Checks expected column names.
- Checks expected data types.
- Detects unexpected additional columns.
- Parameter: `EXPECTED_SCHEMA`.
- Useful for detecting upstream source changes before they break downstream processing.

## Issue capture

The engine can capture individual records behind failed checks in `dq_issue`, rather than storing only an aggregate quality percentage.

Currently supported issue capture includes:

- Completeness failures
- Uniqueness failures
- Email format failures
- Dutch postcode format failures

The issue framework can be extended to additional rules.

## DQ dimensions covered

| Dimension | Current capabilities |
|---|---|
| **Completeness** | Required/non-blank values |
| **Uniqueness** | Duplicate detection and NULL handling |
| **Validity** | Range, date range, allowed values, precision, email, format, pattern, suffix |
| **Consistency** | Cross-column, cross-table and dataset comparisons |
| **Accuracy** | Trusted-source comparison with optional tolerance |
| **Timeliness** | Freshness / maximum age |
| **Integrity** | Referential integrity and cross-table relationships |
| **Volume** | Minimum/maximum row counts |
| **Structural quality** | Schema drift detection |

## Weighted overall DQ score

Every check has a business importance through **severity** and **significance**.

Severity mapping:

- Low = 1
- Medium = 2
- High = 3
- Critical = 4

Significance ranges from 1 to 5.

The check weight is:

`q_weight = severity_code × significance`

The overall adjusted DQ score is a weighted average:

`Adjusted DQ = SUM(quality_percentage × q_weight) / SUM(q_weight)`

Quality percentages use a 0–1 ratio:

- `1.00` = 100%
- `0.95` = 95%
- `0.80` = 80%

## Thresholds

Each check can have configurable warning and failure thresholds.

- Quality >= warning threshold → `PASS`
- Quality >= failure threshold → `WARNING`
- Quality < failure threshold → `FAIL`

## Rule catalogue

| Rule code | Capability |
|---|---|
| `COMPLETENESS` | Required/non-blank values |
| `UNIQUENESS` | Duplicate detection |
| `VALID_RANGE` | Numeric range |
| `VALID_DATE_RANGE` | Date range |
| `VALID_ALLOWED_VALUES` | Allowed-value list |
| `VALID_PRECISION` | Numeric validity and decimal precision |
| `VALID_EMAIL` | Basic email syntax |
| `VALID_FORMAT` | Built-in formats such as email and NL postcode |
| `VALID_PATTERN` | Configurable character pattern |
| `VALID_SUFFIX` | Configurable suffix |
| `FRESHNESS` | Maximum data age |
| `CROSS_COLUMN` | Comparison between columns in one table |
| `CROSS_TABLE` | Comparison between tables using a key relationship |
| `REFERENTIAL_INTEGRITY` | Reference existence |
| `ACCURACY` | Trusted-source comparison |
| `CONSISTENCY` | Cross-dataset value consistency |
| `VOLUME` | Row-count boundaries |
| `SCHEMA_DRIFT` | Expected-vs-actual schema |

## Execution flow

1. Define reusable rules in `dq_rule`.
2. Configure checks in `dq_check`.
3. Configure rule parameters in `dq_check_parameters`.
4. Configure thresholds in `dq_threshold`.
5. Run the master DQ procedure.
6. Store check results in `dq_result`.
7. Optionally capture individual issues in `dq_issue`.
8. Calculate the weighted overall DQ score in `fct_overall`.

The engine is metadata-driven: rules are reusable and checks are configured as data rather than hard-coded for individual source tables.

## Historical DQ data and trend analysis

Every execution is stored separately, including its execution metadata, individual check results and overall DQ score. Therefore, running the master procedure on a recurring basis automatically creates a historical DQ dataset that can be analyzed over time.

The current implementation does not yet provide a dedicated built-in trend reporting or dashboard layer. However, the historical data required for trend analysis is already persisted in the DQ result tables and can be queried or connected to reporting tools.

## Current limitations / future extensions

The current implementation does not yet provide:

- Composite/multi-column uniqueness
- Arbitrary conditional business rules with complex boolean logic
- Statistical distribution and anomaly detection
- Full external verification of email addresses or other real-world entities
- Issue capture for every rule type
- Multiple alternative patterns inside a single `VALID_PATTERN` check
- A dedicated built-in historical DQ trend reporting/dashboard layer
