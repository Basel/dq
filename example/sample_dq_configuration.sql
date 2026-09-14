/*
    Sample DQ configuration for testing the DQ engine.

    Source tables used by the original examples:
        dbo.dim_customer
        dbo.fct_sales

    To demonstrate more of the rule engine, this script pretends these tables
    also contain additional columns such as:
        dim_customer.birth_date
        dim_customer.last_updated
        dim_customer.credit_limit
        dim_customer.order_count
        fct_sales.purchase_date
        fct_sales.shipment_date
        fct_sales.quantity
        fct_sales.unit_price
        fct_sales.total_amount
        fct_sales.last_updated

    severity_code: Low=1, Medium=2, High=3, Critical=4
    significance: 1-5
    thresholds: 0-1 (1.00 = 100%)
*/
SET XACT_ABORT ON;
BEGIN TRANSACTION;

/* --------------------------------------------------------------------------
   1. Make sure all rules used by this sample exist.
   -------------------------------------------------------------------------- */
INSERT INTO dq.dq_rule (rule_code,name,rule_type,description,significance)
SELECT v.rule_code,v.name,v.rule_type,v.description,v.significance
FROM (VALUES
 ('COMPLETENESS','Completeness','COMPLETENESS','Checks that required values are populated.',5),
 ('UNIQUENESS','Uniqueness','UNIQUENESS','Checks that values are not duplicated.',5),
 ('VALID_EMAIL','Valid email','VALIDITY','Checks basic email syntax.',4),
 ('VALID_SUFFIX','Valid suffix','VALIDITY','Checks that a value ends with a configured suffix.',4),
 ('VALID_PATTERN','Valid pattern','VALIDITY','Checks a value against a configured pattern.',4),
 ('VALID_ALLOWED_VALUES','Allowed values','VALIDITY','Checks that values belong to a configured list.',4),
 ('VALID_PRECISION','Decimal precision','VALIDITY','Checks numeric values and maximum decimal places.',4),
 ('VALID_RANGE','Valid range','VALIDITY','Checks numeric values are within a configured range.',4),
 ('VALID_DATE_RANGE','Valid date range','VALIDITY','Checks dates are within a configured date range.',4),
 ('FRESHNESS','Freshness','TIMELINESS','Checks that timestamps are recent enough.',4),
 ('CROSS_COLUMN','Cross-column comparison','CONSISTENCY','Compares two columns in the same table.',5),
 ('CROSS_TABLE','Cross-table comparison','CONSISTENCY','Compares columns across tables using a key relationship.',5),
 ('REFERENTIAL_INTEGRITY','Referential integrity','CONSISTENCY','Checks that values exist in a referenced table and column.',5),
 ('VOLUME','Volume','COMPLETENESS','Checks table row count against configured limits.',3)
) v(rule_code,name,rule_type,description,significance)
WHERE NOT EXISTS (SELECT 1 FROM dq.dq_rule r WHERE r.rule_code=v.rule_code);

DECLARE
 @r_comp INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='COMPLETENESS'),
 @r_uniq INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='UNIQUENESS'),
 @r_email INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='VALID_EMAIL'),
 @r_suffix INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='VALID_SUFFIX'),
 @r_pattern INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='VALID_PATTERN'),
 @r_allowed INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='VALID_ALLOWED_VALUES'),
 @r_precision INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='VALID_PRECISION'),
 @r_range INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='VALID_RANGE'),
 @r_date_range INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='VALID_DATE_RANGE'),
 @r_freshness INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='FRESHNESS'),
 @r_cross_column INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='CROSS_COLUMN'),
 @r_cross_table INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='CROSS_TABLE'),
 @r_ref INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='REFERENTIAL_INTEGRITY'),
 @r_volume INT=(SELECT rule_id FROM dq.dq_rule WHERE rule_code='VOLUME');

DECLARE @M TABLE(k VARCHAR(100),check_id INT);
DECLARE @N TABLE(check_id INT);

/* Helper pattern: every INSERT captures its generated check_id. */

/* --------------------------------------------------------------------------
   DIM_CUSTOMER - original examples
   -------------------------------------------------------------------------- */
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_comp,'dbo','dim_customer','name',1,'Critical',SYSDATETIME(),SYSDATETIME(),4); INSERT @M VALUES('name_comp',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_email,'dbo','dim_customer','email',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('email_valid',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_comp,'dbo','dim_customer','customer_number',1,'Critical',SYSDATETIME(),SYSDATETIME(),4); INSERT @M VALUES('custnum_comp',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_uniq,'dbo','dim_customer','customer_number',1,'Critical',SYSDATETIME(),SYSDATETIME(),4); INSERT @M VALUES('custnum_uniq',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_email,'dbo','dim_customer','work_email',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('work_email_valid',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_suffix,'dbo','dim_customer','work_email',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('work_email_nl',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_pattern,'dbo','dim_customer','mobile_number',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('mobile_pattern',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_pattern,'dbo','dim_customer','post_code',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('postcode_pattern',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,severity_code,created_at,updated_at) OUTPUT inserted.check_id INTO @N VALUES(@r_pattern,'dbo','dim_customer','licence_plate',1,'High',3,SYSDATETIME(),SYSDATETIME()); INSERT @M VALUES('plate_pattern',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_allowed,'dbo','dim_customer','active',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('active_allowed',(SELECT check_id FROM @N)); DELETE @N;

/* Additional DIM_CUSTOMER examples */
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_date_range,'dbo','dim_customer','birth_date',1,'Medium',SYSDATETIME(),SYSDATETIME(),2); INSERT @M VALUES('birth_date_range',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_freshness,'dbo','dim_customer','last_updated',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('customer_freshness',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_range,'dbo','dim_customer','credit_limit',1,'Medium',SYSDATETIME(),SYSDATETIME(),2); INSERT @M VALUES('credit_limit_range',(SELECT check_id FROM @N)); DELETE @N;

/* --------------------------------------------------------------------------
   FCT_SALES - original examples
   -------------------------------------------------------------------------- */
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_comp,'dbo','fct_sales','customer_number',1,'Critical',SYSDATETIME(),SYSDATETIME(),4); INSERT @M VALUES('sales_custnum_comp',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_precision,'dbo','fct_sales','amount',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('amount_precision',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_range,'dbo','fct_sales','amount',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('amount_range',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_pattern,'dbo','fct_sales','refer_code',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('refer_pattern',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_ref,'dbo','fct_sales','customer_id',1,'Critical',SYSDATETIME(),SYSDATETIME(),4); INSERT @M VALUES('customer_ref',(SELECT check_id FROM @N)); DELETE @N;

/* Additional FCT_SALES examples */
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_date_range,'dbo','fct_sales','purchase_date',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('purchase_date_range',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_freshness,'dbo','fct_sales','last_updated',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('sales_freshness',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_allowed,'dbo','fct_sales','status',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('sales_status_allowed',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_range,'dbo','fct_sales','quantity',1,'Medium',SYSDATETIME(),SYSDATETIME(),2); INSERT @M VALUES('quantity_range',(SELECT check_id FROM @N)); DELETE @N;
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_precision,'dbo','fct_sales','unit_price',1,'Medium',SYSDATETIME(),SYSDATETIME(),2); INSERT @M VALUES('unit_price_precision',(SELECT check_id FROM @N)); DELETE @N;

/* Same-table business relationship: quantity * unit_price should equal total_amount.
   The current CROSS_COLUMN rule compares two columns directly, so this example
   uses a simple relationship that is directly expressible: shipment_date >= purchase_date. */
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_cross_column,'dbo','fct_sales','purchase_date',1,'High',SYSDATETIME(),SYSDATETIME(),3); INSERT @M VALUES('purchase_before_shipment',(SELECT check_id FROM @N)); DELETE @N;

/* --------------------------------------------------------------------------
   CROSS-TABLE examples
   -------------------------------------------------------------------------- */
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_cross_table,'dbo','dim_customer','registration_date',1,'Critical',SYSDATETIME(),SYSDATETIME(),4); INSERT @M VALUES('registration_purchase',(SELECT check_id FROM @N)); DELETE @N;

/* --------------------------------------------------------------------------
   TABLE-LEVEL example
   -------------------------------------------------------------------------- */
INSERT dq.dq_check(rule_id,schema_name,table_name,column_name,active,severity,created_at,updated_at,severity_code) OUTPUT inserted.check_id INTO @N VALUES(@r_volume,'dbo','fct_sales','',1,'Medium',SYSDATETIME(),SYSDATETIME(),2); INSERT @M VALUES('sales_volume',(SELECT check_id FROM @N)); DELETE @N;

/* --------------------------------------------------------------------------
   Parameters
   -------------------------------------------------------------------------- */
INSERT dq.dq_check_parameters SELECT check_id,'SUFFIX','.nl' FROM @M WHERE k='work_email_nl';
INSERT dq.dq_check_parameters SELECT check_id,'PATTERN','0999999999' FROM @M WHERE k='mobile_pattern';
INSERT dq.dq_check_parameters SELECT check_id,'PATTERN','9999AA' FROM @M WHERE k='postcode_pattern';
INSERT dq.dq_check_parameters SELECT check_id,'PATTERN','AA-99-99' FROM @M WHERE k='plate_pattern';
INSERT dq.dq_check_parameters SELECT check_id,'ALLOWED_VALUES','0|1' FROM @M WHERE k='active_allowed';
INSERT dq.dq_check_parameters SELECT check_id,'DECIMAL_PLACES','2' FROM @M WHERE k='amount_precision';
INSERT dq.dq_check_parameters SELECT check_id,'MIN_VALUE','0' FROM @M WHERE k='amount_range';
INSERT dq.dq_check_parameters SELECT check_id,'MAX_VALUE','3000' FROM @M WHERE k='amount_range';
INSERT dq.dq_check_parameters SELECT check_id,'MIN_DATE','1900-01-01' FROM @M WHERE k='birth_date_range';
INSERT dq.dq_check_parameters SELECT check_id,'MAX_DATE','GETDATE' FROM @M WHERE k='birth_date_range';
INSERT dq.dq_check_parameters SELECT check_id,'MAX_AGE','24' FROM @M WHERE k='customer_freshness';
INSERT dq.dq_check_parameters SELECT check_id,'TIME_UNIT','HOUR' FROM @M WHERE k='customer_freshness';
INSERT dq.dq_check_parameters SELECT check_id,'MIN_VALUE','0' FROM @M WHERE k='credit_limit_range';
INSERT dq.dq_check_parameters SELECT check_id,'MAX_VALUE','1000000' FROM @M WHERE k='credit_limit_range';
INSERT dq.dq_check_parameters SELECT check_id,'MIN_DATE','2000-01-01' FROM @M WHERE k='purchase_date_range';
INSERT dq.dq_check_parameters SELECT check_id,'MAX_DATE','GETDATE' FROM @M WHERE k='purchase_date_range';
INSERT dq.dq_check_parameters SELECT check_id,'MAX_AGE','24' FROM @M WHERE k='sales_freshness';
INSERT dq.dq_check_parameters SELECT check_id,'TIME_UNIT','HOUR' FROM @M WHERE k='sales_freshness';
INSERT dq.dq_check_parameters SELECT check_id,'ALLOWED_VALUES','NEW|PAID|SHIPPED|CANCELLED' FROM @M WHERE k='sales_status_allowed';
INSERT dq.dq_check_parameters SELECT check_id,'MIN_VALUE','1' FROM @M WHERE k='quantity_range';
INSERT dq.dq_check_parameters SELECT check_id,'MAX_VALUE','10000' FROM @M WHERE k='quantity_range';
INSERT dq.dq_check_parameters SELECT check_id,'DECIMAL_PLACES','2' FROM @M WHERE k='unit_price_precision';
INSERT dq.dq_check_parameters SELECT check_id,'COLUMN_A','purchase_date' FROM @M WHERE k='purchase_before_shipment';
INSERT dq.dq_check_parameters SELECT check_id,'COLUMN_B','shipment_date' FROM @M WHERE k='purchase_before_shipment';
INSERT dq.dq_check_parameters SELECT check_id,'OPERATOR','<=' FROM @M WHERE k='purchase_before_shipment';
INSERT dq.dq_check_parameters SELECT check_id,'TARGET_SCHEMA','dbo' FROM @M WHERE k='registration_purchase';
INSERT dq.dq_check_parameters SELECT check_id,'TARGET_TABLE','fct_sales' FROM @M WHERE k='registration_purchase';
INSERT dq.dq_check_parameters SELECT check_id,'TARGET_COLUMN','purchase_date' FROM @M WHERE k='registration_purchase';
INSERT dq.dq_check_parameters SELECT check_id,'SOURCE_KEY_COLUMN','customer_id' FROM @M WHERE k='registration_purchase';
INSERT dq.dq_check_parameters SELECT check_id,'TARGET_KEY_COLUMN','customer_id' FROM @M WHERE k='registration_purchase';
INSERT dq.dq_check_parameters SELECT check_id,'OPERATOR','<=' FROM @M WHERE k='registration_purchase';
INSERT dq.dq_check_parameters SELECT check_id,'MIN_ROWS','1' FROM @M WHERE k='sales_volume';
INSERT dq.dq_check_parameters SELECT check_id,'MAX_ROWS','10000000' FROM @M WHERE k='sales_volume';
INSERT dq.dq_check_parameters SELECT check_id,'PATTERN','999999' FROM @M WHERE k='refer_pattern';
INSERT dq.dq_check_parameters SELECT check_id,'REF_SCHEMA','dbo' FROM @M WHERE k='customer_ref';
INSERT dq.dq_check_parameters SELECT check_id,'REF_TABLE','dim_customer' FROM @M WHERE k='customer_ref';
INSERT dq.dq_check_parameters SELECT check_id,'REF_COLUMN','customer_id' FROM @M WHERE k='customer_ref';

/* --------------------------------------------------------------------------
   Thresholds
   -------------------------------------------------------------------------- */
/* Strict checks: any failing row makes the check fail. */
INSERT dq.dq_threshold(check_id,warning_threshold,failure_threshold)
SELECT check_id,1.00,1.00
FROM @M
WHERE k IN(
    'name_comp','custnum_comp','custnum_uniq','sales_custnum_comp',
    'amount_precision','amount_range','customer_ref','registration_purchase',
    'purchase_before_shipment'
);

/* Standard validity checks: >=95% passes, 90%-94% warns, below 90% fails. */
INSERT dq.dq_threshold(check_id,warning_threshold,failure_threshold)
SELECT check_id,0.95,0.90
FROM @M
WHERE k IN(
    'email_valid','work_email_valid','work_email_nl','mobile_pattern',
    'postcode_pattern','plate_pattern','active_allowed','birth_date_range',
    'customer_freshness','credit_limit_range','purchase_date_range',
    'sales_freshness','sales_status_allowed','quantity_range',
    'unit_price_precision','refer_pattern'
);

/* Volume is a table-level PASS/FAIL check, so use 1.00/1.00. */
INSERT dq.dq_threshold(check_id,warning_threshold,failure_threshold)
SELECT check_id,1.00,1.00 FROM @M WHERE k='sales_volume';

COMMIT TRANSACTION;

/* Show the configured checks so the sample can be reviewed immediately. */
SELECT c.check_id,r.rule_code,c.schema_name,c.table_name,c.column_name,c.severity,c.severity_code,r.significance,
       t.warning_threshold,t.failure_threshold
FROM dq.dq_check c
JOIN dq.dq_rule r ON c.rule_id=r.rule_id
LEFT JOIN dq.dq_threshold t ON c.check_id=t.check_id
WHERE c.table_name IN('dim_customer','fct_sales')
ORDER BY c.table_name,c.check_id;
