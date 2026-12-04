-- Database schema contract tests

DO $$
DECLARE
    actual_count INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO actual_count
    FROM column_schema_contract_report;

    IF actual_count <> 28 THEN
        RAISE EXCEPTION 'Expected 28 column contracts, found %', actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM column_schema_contract_report
    WHERE contract_status <> 'MATCH';

    IF actual_count <> 0 THEN
        RAISE EXCEPTION
            'Expected every column contract to match, found % deviations',
            actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM primary_key_contract_report;

    IF actual_count <> 4 THEN
        RAISE EXCEPTION 'Expected 4 primary key contracts, found %', actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM primary_key_contract_report
    WHERE contract_status <> 'MATCH';

    IF actual_count <> 0 THEN
        RAISE EXCEPTION
            'Expected every primary key contract to match, found % deviations',
            actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM index_contract_report;

    IF actual_count <> 4 THEN
        RAISE EXCEPTION 'Expected 4 index contracts, found %', actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM index_contract_report
    WHERE contract_status <> 'MATCH';

    IF actual_count <> 0 THEN
        RAISE EXCEPTION
            'Expected every index contract to match, found % deviations',
            actual_count;
    END IF;
END
$$;

-- Constraints on different tables may have the same name in one schema.
BEGIN;

ALTER TABLE addresses
    ADD CONSTRAINT users_pkey FOREIGN KEY (user_id) REFERENCES users (id) NOT VALID;

DO $$
BEGIN
    IF (SELECT COUNT(*) FROM primary_key_contract_report) <> 4
        OR EXISTS (
            SELECT 1
            FROM primary_key_contract_report
            WHERE contract_status <> 'MATCH'
        )
    THEN
        RAISE EXCEPTION 'A foreign key on another table altered the primary key report';
    END IF;
END
$$;

ROLLBACK;

-- A partial index cannot satisfy a contract requiring full table coverage.
BEGIN;

DO $$
DECLARE
    index_contract RECORD;
BEGIN
    FOR index_contract IN
        SELECT * FROM (VALUES
            ('users_email_idx', 'users', 'email'),
            ('addresses_user_id_idx', 'addresses', 'user_id'),
            ('orders_user_id_idx', 'orders', 'user_id'),
            ('payments_order_id_idx', 'payments', 'order_id')
        ) AS contracts(index_name, table_name, column_name)
    LOOP
        EXECUTE FORMAT('DROP INDEX %I', index_contract.index_name);
        EXECUTE FORMAT(
            'CREATE INDEX %I ON %I (%I) WHERE %I IS NOT NULL',
            index_contract.index_name, index_contract.table_name,
            index_contract.column_name, index_contract.column_name
        );

        IF NOT EXISTS (
            SELECT 1 FROM index_contract_report
            WHERE index_name = index_contract.index_name
              AND contract_status = 'INDEX_DEFINITION_MISMATCH'
        ) THEN
            RAISE EXCEPTION 'Partial index % passed the full index contract',
                index_contract.index_name;
        END IF;

        EXECUTE FORMAT('DROP INDEX %I', index_contract.index_name);
        EXECUTE FORMAT(
            'CREATE INDEX %I ON %I (%I)',
            index_contract.index_name, index_contract.table_name,
            index_contract.column_name
        );

        IF NOT EXISTS (
            SELECT 1 FROM index_contract_report
            WHERE index_name = index_contract.index_name
              AND contract_status = 'MATCH'
        ) THEN
            RAISE EXCEPTION 'Restored full index % failed its contract',
                index_contract.index_name;
        END IF;

        EXECUTE FORMAT('DROP INDEX %I', index_contract.index_name);
        EXECUTE FORMAT(
            'CREATE INDEX %I ON %I USING hash (%I)',
            index_contract.index_name, index_contract.table_name,
            index_contract.column_name
        );

        IF NOT EXISTS (
            SELECT 1 FROM index_contract_report
            WHERE index_name = index_contract.index_name
              AND contract_status = 'INDEX_DEFINITION_MISMATCH'
        ) THEN
            RAISE EXCEPTION 'Hash index % passed the B-tree index contract',
                index_contract.index_name;
        END IF;
    END LOOP;
END
$$;

ROLLBACK;

-- Expression keys must remain visible even though they have no table attribute.
BEGIN;
DROP INDEX users_email_idx;
CREATE INDEX users_email_idx ON users (email, LOWER(email));

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM index_contract_report
        WHERE index_name = 'users_email_idx'
          AND contract_status = 'INDEX_DEFINITION_MISMATCH'
    ) THEN
        RAISE EXCEPTION 'Mixed expression index passed the column index contract';
    END IF;
END
$$;

DROP INDEX users_email_idx;
CREATE INDEX users_email_idx ON users (LOWER(email));

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM index_contract_report
        WHERE index_name = 'users_email_idx'
          AND contract_status = 'INDEX_DEFINITION_MISMATCH'
    ) THEN
        RAISE EXCEPTION 'Expression index was not classified as a definition mismatch';
    END IF;
END
$$;

DROP INDEX users_email_idx;
CREATE INDEX users_email_idx ON users (email);
CREATE INDEX users_lower_email_idx ON users (LOWER(email));

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM index_contract_report
        WHERE index_name = 'users_lower_email_idx'
          AND contract_status = 'UNEXPECTED_INDEX'
    ) THEN
        RAISE EXCEPTION 'Unexpected expression index disappeared from the report';
    END IF;

    IF (SELECT COUNT(*) FROM index_contract_report
        WHERE contract_status = 'MATCH') <> 4 THEN
        RAISE EXCEPTION 'Expression index changed unrelated column contracts';
    END IF;
END
$$;

ROLLBACK;

-- A missing index and a unique replacement are distinct schema deviations.
BEGIN;

DROP INDEX orders_user_id_idx;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM index_contract_report
        WHERE index_name = 'orders_user_id_idx'
          AND contract_status = 'MISSING_INDEX'
    ) THEN
        RAISE EXCEPTION 'Missing order index was not reported';
    END IF;
END
$$;

-- The fixture has two orders for user 1. Remove one within this transaction.
DELETE FROM orders WHERE id = 2;
CREATE UNIQUE INDEX orders_user_id_idx ON orders (user_id);

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM index_contract_report
        WHERE index_name = 'orders_user_id_idx'
          AND expected_is_unique = FALSE
          AND actual_is_unique = TRUE
          AND contract_status = 'INDEX_DEFINITION_MISMATCH'
    ) THEN
        RAISE EXCEPTION 'Unique replacement passed the non-unique index contract';
    END IF;
END
$$;

ROLLBACK;

-- Both relaxing required columns and tightening optional columns are drift.
BEGIN;

DO $$
DECLARE
    scenario RECORD;
BEGIN
    FOR scenario IN
        SELECT * FROM (VALUES
            ('users', 'first_name', 'NO', 'YES', 'DROP', 'SET'),
            ('addresses', 'postal_code', 'YES', 'NO', 'SET', 'DROP')
        ) AS cases(table_name, column_name, expected_nullable, changed_nullable,
                   change_action, restore_action)
    LOOP
        EXECUTE FORMAT('ALTER TABLE %I ALTER COLUMN %I %s NOT NULL',
            scenario.table_name, scenario.column_name, scenario.change_action);

        IF NOT EXISTS (
            SELECT 1 FROM column_schema_contract_report report
            WHERE report.table_name = scenario.table_name
              AND report.column_name = scenario.column_name
              AND expected_is_nullable = scenario.expected_nullable
              AND actual_is_nullable = scenario.changed_nullable
              AND contract_status = 'NULLABILITY_MISMATCH'
        ) OR (SELECT COUNT(*) FROM column_schema_contract_report
              WHERE contract_status = 'MATCH') <> 27
          OR (SELECT COUNT(*) FROM column_schema_contract_report) <> 28 THEN
            RAISE EXCEPTION 'Nullability drift was not isolated to %.%',
                scenario.table_name, scenario.column_name;
        END IF;

        EXECUTE FORMAT('ALTER TABLE %I ALTER COLUMN %I %s NOT NULL',
            scenario.table_name, scenario.column_name, scenario.restore_action);

        IF (SELECT COUNT(*) FROM column_schema_contract_report
            WHERE contract_status = 'MATCH') <> 28 THEN
            RAISE EXCEPTION 'Restored nullability did not recover all column contracts';
        END IF;
    END LOOP;
END
$$;

ROLLBACK;

-- Extra and renamed columns must not disappear from the schema report.
BEGIN;

ALTER TABLE users ADD COLUMN qa_contract_probe TEXT;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM column_schema_contract_report
        WHERE table_name = 'users' AND column_name = 'qa_contract_probe'
          AND expected_data_type IS NULL AND actual_data_type = 'text'
          AND contract_status = 'UNEXPECTED_COLUMN'
    ) OR (SELECT COUNT(*) FROM column_schema_contract_report) <> 29
      OR (SELECT COUNT(*) FROM column_schema_contract_report
          WHERE contract_status = 'MATCH') <> 28 THEN
        RAISE EXCEPTION 'Extra column was not isolated from the expected schema';
    END IF;
END
$$;

ALTER TABLE users DROP COLUMN qa_contract_probe;
ALTER TABLE users RENAME COLUMN first_name TO qa_renamed_first_name;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM column_schema_contract_report
        WHERE table_name = 'users' AND column_name = 'first_name'
          AND actual_data_type IS NULL AND contract_status = 'MISSING_COLUMN'
    ) OR NOT EXISTS (
        SELECT 1 FROM column_schema_contract_report
        WHERE table_name = 'users' AND column_name = 'qa_renamed_first_name'
          AND expected_data_type IS NULL AND contract_status = 'UNEXPECTED_COLUMN'
    ) OR (SELECT COUNT(*) FROM column_schema_contract_report) <> 29
      OR (SELECT COUNT(*) FROM column_schema_contract_report
          WHERE contract_status = 'MATCH') <> 27 THEN
        RAISE EXCEPTION 'Renamed column must produce one missing and one unexpected row';
    END IF;
END
$$;

ALTER TABLE users RENAME COLUMN qa_renamed_first_name TO first_name;

DO $$
BEGIN
    IF (SELECT COUNT(*) FROM column_schema_contract_report) <> 28
       OR (SELECT COUNT(*) FROM column_schema_contract_report
           WHERE contract_status = 'MATCH') <> 28 THEN
        RAISE EXCEPTION 'Restored column name did not recover the schema baseline';
    END IF;
END
$$;

ROLLBACK;

-- Each missing primary key must remain visible without changing other tables.
BEGIN;

DO $$
DECLARE
    target_table TEXT;
BEGIN
    FOREACH target_table IN ARRAY ARRAY['users', 'addresses', 'orders', 'payments']
    LOOP
        EXECUTE FORMAT('ALTER TABLE %I DROP CONSTRAINT %I',
            target_table, target_table || '_pkey');

        IF NOT EXISTS (
            SELECT 1 FROM primary_key_contract_report report
            WHERE report.table_name = target_table
              AND expected_column_name = 'id' AND actual_column_name IS NULL
              AND contract_status = 'MISSING_PRIMARY_KEY'
        ) OR (SELECT COUNT(*) FROM primary_key_contract_report) <> 4
          OR (SELECT COUNT(*) FROM primary_key_contract_report
              WHERE contract_status = 'MATCH') <> 3 THEN
            RAISE EXCEPTION 'Missing primary key was not isolated to %', target_table;
        END IF;

        EXECUTE FORMAT('ALTER TABLE %I ADD CONSTRAINT %I PRIMARY KEY (id)',
            target_table, target_table || '_pkey');

        IF (SELECT COUNT(*) FROM primary_key_contract_report) <> 4
           OR (SELECT COUNT(*) FROM primary_key_contract_report
               WHERE contract_status = 'MATCH') <> 4 THEN
            RAISE EXCEPTION 'Restored primary key did not recover all table contracts';
        END IF;
    END LOOP;
END
$$;

ROLLBACK;

-- A composite replacement changes both key membership and the id position.
BEGIN;

ALTER TABLE payments DROP CONSTRAINT payments_pkey;
ALTER TABLE payments ADD CONSTRAINT payments_pkey PRIMARY KEY (order_id, id);

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM primary_key_contract_report
        WHERE table_name = 'payments'
          AND expected_column_name = 'id' AND actual_column_name = 'id'
          AND expected_ordinal_position = 1 AND actual_ordinal_position = 2
          AND contract_status = 'PRIMARY_KEY_MISMATCH'
    ) OR NOT EXISTS (
        SELECT 1 FROM primary_key_contract_report
        WHERE table_name = 'payments'
          AND expected_column_name IS NULL AND actual_column_name = 'order_id'
          AND actual_ordinal_position = 1
          AND contract_status = 'UNEXPECTED_PRIMARY_KEY'
    ) OR (SELECT COUNT(*) FROM primary_key_contract_report) <> 5
      OR (SELECT COUNT(*) FROM primary_key_contract_report
          WHERE contract_status = 'MATCH') <> 3 THEN
        RAISE EXCEPTION 'Composite key drift must expose the extra column and reordered id';
    END IF;
END
$$;

ALTER TABLE payments DROP CONSTRAINT payments_pkey;
ALTER TABLE payments ADD CONSTRAINT payments_pkey PRIMARY KEY (id);

DO $$
BEGIN
    IF (SELECT COUNT(*) FROM primary_key_contract_report) <> 4
       OR (SELECT COUNT(*) FROM primary_key_contract_report
           WHERE contract_status = 'MATCH') <> 4 THEN
        RAISE EXCEPTION 'Restoring the single-column key did not recover all key contracts';
    END IF;
END
$$;

ROLLBACK;
