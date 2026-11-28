-- View contract tests

DO $$
DECLARE
    actual_count INTEGER;
    actual_total NUMERIC(10, 2);
BEGIN
    SELECT COUNT(*)
    INTO actual_count
    FROM active_user_order_summary;

    IF actual_count <> 6 THEN
        RAISE EXCEPTION 'Expected 6 active users in summary, found %', actual_count;
    END IF;

    SELECT order_count, total_order_amount
    INTO actual_count, actual_total
    FROM active_user_order_summary
    WHERE user_id = 1;

    IF actual_count <> 2 OR actual_total <> 195.50 THEN
        RAISE EXCEPTION
            'Unexpected summary for user 1: order_count=%, total=%',
            actual_count,
            actual_total;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM active_user_order_summary
    WHERE order_count = 0;

    IF actual_count <> 1 THEN
        RAISE EXCEPTION 'Expected 1 active user without orders, found %', actual_count;
    END IF;
END
$$;

DO $$
DECLARE
    actual_count INTEGER;
    actual_timestamped_count INTEGER;
    actual_missing_count INTEGER;
    actual_total NUMERIC(10, 2);
    actual_average NUMERIC(10, 2);
    actual_timestamp_coverage NUMERIC(5, 2);
BEGIN
    SELECT COUNT(*)
    INTO actual_count
    FROM payment_status_summary;

    IF actual_count <> 4 THEN
        RAISE EXCEPTION
            'Expected 4 payment status summary rows, found %', actual_count;
    END IF;

    SELECT
        payment_count,
        total_payment_amount,
        average_payment_amount,
        timestamped_payment_count,
        missing_paid_at_count,
        timestamp_coverage_percent
    INTO
        actual_count,
        actual_total,
        actual_average,
        actual_timestamped_count,
        actual_missing_count,
        actual_timestamp_coverage
    FROM payment_status_summary
    WHERE payment_status = 'SUCCESS';

    IF actual_count <> 5
        OR actual_total <> 480.50
        OR actual_average <> 96.10
        OR actual_timestamped_count <> 5
        OR actual_missing_count <> 0
        OR actual_timestamp_coverage <> 100.00 THEN
        RAISE EXCEPTION
            'Unexpected SUCCESS payment summary: count=%, total=%, average=%, timestamped=%, missing=%, coverage=%',
            actual_count,
            actual_total,
            actual_average,
            actual_timestamped_count,
            actual_missing_count,
            actual_timestamp_coverage;
    END IF;

    SELECT
        payment_count,
        timestamped_payment_count,
        missing_paid_at_count,
        timestamp_coverage_percent
    INTO
        actual_count,
        actual_timestamped_count,
        actual_missing_count,
        actual_timestamp_coverage
    FROM payment_status_summary
    WHERE payment_status = 'PENDING';

    IF actual_count <> 1
        OR actual_timestamped_count <> 0
        OR actual_missing_count <> 1
        OR actual_timestamp_coverage <> 0.00 THEN
        RAISE EXCEPTION
            'Unexpected PENDING payment summary: count=%, timestamped=%, missing=%, coverage=%',
            actual_count,
            actual_timestamped_count,
            actual_missing_count,
            actual_timestamp_coverage;
    END IF;

    SELECT
        payment_count,
        total_payment_amount,
        timestamped_payment_count,
        missing_paid_at_count
    INTO
        actual_count,
        actual_total,
        actual_timestamped_count,
        actual_missing_count
    FROM payment_status_summary
    WHERE payment_status = 'REFUNDED';

    IF actual_count <> 1
        OR actual_total <> 60.00
        OR actual_timestamped_count <> 1
        OR actual_missing_count <> 0 THEN
        RAISE EXCEPTION
            'Unexpected REFUNDED payment summary: count=%, total=%, timestamped=%, missing=%',
            actual_count,
            actual_total,
            actual_timestamped_count,
            actual_missing_count;
    END IF;

    SELECT payment_count, timestamped_payment_count, missing_paid_at_count
    INTO actual_count, actual_timestamped_count, actual_missing_count
    FROM payment_status_summary
    WHERE payment_status = 'FAILED';

    IF actual_count <> 1
        OR actual_timestamped_count <> 0
        OR actual_missing_count <> 1 THEN
        RAISE EXCEPTION
            'Unexpected FAILED payment summary: count=%, timestamped=%, missing=%',
            actual_count,
            actual_timestamped_count,
            actual_missing_count;
    END IF;
END
$$;

DO $$
DECLARE
    actual_count INTEGER;
    actual_with_payment_count INTEGER;
    actual_successful_payment_count INTEGER;
    actual_without_payment_count INTEGER;
    actual_total NUMERIC(10, 2);
    actual_payment_coverage NUMERIC(5, 2);
    actual_successful_coverage NUMERIC(5, 2);
BEGIN
    SELECT COUNT(*)
    INTO actual_count
    FROM order_status_payment_summary;

    IF actual_count <> 4 THEN
        RAISE EXCEPTION
            'Expected 4 order status payment summary rows, found %',
            actual_count;
    END IF;

    SELECT
        order_count,
        total_order_amount,
        orders_with_payment_count,
        orders_with_successful_payment_count,
        orders_without_payment_count,
        payment_coverage_percent,
        successful_payment_coverage_percent
    INTO
        actual_count,
        actual_total,
        actual_with_payment_count,
        actual_successful_payment_count,
        actual_without_payment_count,
        actual_payment_coverage,
        actual_successful_coverage
    FROM order_status_payment_summary
    WHERE order_status = 'PAID';

    IF actual_count <> 4
        OR actual_total <> 365.50
        OR actual_with_payment_count <> 3
        OR actual_successful_payment_count <> 3
        OR actual_without_payment_count <> 1
        OR actual_payment_coverage <> 75.00
        OR actual_successful_coverage <> 75.00 THEN
        RAISE EXCEPTION
            'Unexpected PAID summary: orders=%, total=%, with_payment=%, successful=%, without_payment=%, payment_coverage=%, successful_coverage=%',
            actual_count,
            actual_total,
            actual_with_payment_count,
            actual_successful_payment_count,
            actual_without_payment_count,
            actual_payment_coverage,
            actual_successful_coverage;
    END IF;

    SELECT
        order_count,
        total_order_amount,
        orders_with_successful_payment_count,
        payment_coverage_percent,
        successful_payment_coverage_percent
    INTO
        actual_count,
        actual_total,
        actual_successful_payment_count,
        actual_payment_coverage,
        actual_successful_coverage
    FROM order_status_payment_summary
    WHERE order_status = 'NEW';

    IF actual_count <> 2
        OR actual_total <> 85.89
        OR actual_successful_payment_count <> 0
        OR actual_payment_coverage <> 100.00
        OR actual_successful_coverage <> 0.00 THEN
        RAISE EXCEPTION
            'Unexpected NEW summary: orders=%, total=%, successful=%, payment_coverage=%, successful_coverage=%',
            actual_count,
            actual_total,
            actual_successful_payment_count,
            actual_payment_coverage,
            actual_successful_coverage;
    END IF;
END
$$;

DO $$
DECLARE
    actual_count INTEGER;
    actual_active_count INTEGER;
    actual_primary_count INTEGER;
    actual_missing_count INTEGER;
    actual_coverage NUMERIC(5, 2);
BEGIN
    SELECT COUNT(*)
    INTO actual_count
    FROM primary_address_coverage_summary;

    IF actual_count <> 4 THEN
        RAISE EXCEPTION
            'Expected 4 primary address coverage summary rows, found %',
            actual_count;
    END IF;

    SELECT
        active_user_count,
        primary_address_count,
        users_without_primary_address_count,
        primary_address_coverage_percent
    INTO
        actual_active_count,
        actual_primary_count,
        actual_missing_count,
        actual_coverage
    FROM primary_address_coverage_summary
    WHERE country = 'Hungary';

    IF actual_active_count <> 2
        OR actual_primary_count <> 1
        OR actual_missing_count <> 1
        OR actual_coverage <> 50.00 THEN
        RAISE EXCEPTION
            'Unexpected Hungary address coverage: active=%, primary=%, missing=%, coverage=%',
            actual_active_count,
            actual_primary_count,
            actual_missing_count,
            actual_coverage;
    END IF;

    SELECT
        active_user_count,
        primary_address_count,
        users_without_primary_address_count,
        primary_address_coverage_percent
    INTO
        actual_active_count,
        actual_primary_count,
        actual_missing_count,
        actual_coverage
    FROM primary_address_coverage_summary
    WHERE country = 'USA';

    IF actual_active_count <> 2
        OR actual_primary_count <> 2
        OR actual_missing_count <> 0
        OR actual_coverage <> 100.00 THEN
        RAISE EXCEPTION
            'Unexpected USA address coverage: active=%, primary=%, missing=%, coverage=%',
            actual_active_count,
            actual_primary_count,
            actual_missing_count,
            actual_coverage;
    END IF;
END
$$;

DO $$
DECLARE
    actual_count INTEGER;
    actual_active_count INTEGER;
    actual_order_count INTEGER;
    actual_without_orders_count INTEGER;
    actual_total NUMERIC(10, 2);
    actual_coverage NUMERIC(5, 2);
BEGIN
    SELECT COUNT(*)
    INTO actual_count
    FROM country_user_order_summary;

    IF actual_count <> 4 THEN
        RAISE EXCEPTION
            'Expected 4 country user order summary rows, found %',
            actual_count;
    END IF;

    SELECT
        user_count,
        active_user_count,
        order_count,
        total_order_amount,
        order_coverage_percent
    INTO
        actual_count,
        actual_active_count,
        actual_order_count,
        actual_total,
        actual_coverage
    FROM country_user_order_summary
    WHERE country = 'USA';

    IF actual_count <> 2
        OR actual_active_count <> 2
        OR actual_order_count <> 3
        OR actual_total <> 175.50
        OR actual_coverage <> 100.00 THEN
        RAISE EXCEPTION
            'Unexpected USA country summary: users=%, active=%, orders=%, total=%, coverage=%',
            actual_count,
            actual_active_count,
            actual_order_count,
            actual_total,
            actual_coverage;
    END IF;

    SELECT active_user_count, users_without_orders_count, order_coverage_percent
    INTO actual_active_count, actual_without_orders_count, actual_coverage
    FROM country_user_order_summary
    WHERE country = 'Canada';

    IF actual_active_count <> 2
        OR actual_without_orders_count <> 1
        OR actual_coverage <> 50.00 THEN
        RAISE EXCEPTION
            'Unexpected Canada country summary: active=%, without_orders=%, coverage=%',
            actual_active_count,
            actual_without_orders_count,
            actual_coverage;
    END IF;
END
$$;

DO $$
DECLARE
    actual_count INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO actual_count
    FROM order_payment_validation;

    IF actual_count <> 9 THEN
        RAISE EXCEPTION 'Expected 9 validation rows, found %', actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM order_payment_validation
    WHERE qa_status = 'CONSISTENT';

    IF actual_count <> 6 THEN
        RAISE EXCEPTION 'Expected 6 consistent rows, found %', actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM order_payment_validation
    WHERE qa_status = 'MISSING_ORDER';

    IF actual_count <> 1 THEN
        RAISE EXCEPTION 'Expected 1 missing order result, found %', actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM order_payment_validation
    WHERE qa_status = 'MISSING_USER';

    IF actual_count <> 1 THEN
        RAISE EXCEPTION 'Expected 1 missing user result, found %', actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM order_payment_validation
    WHERE qa_status = 'AMOUNT_MISMATCH';

    IF actual_count <> 1 THEN
        RAISE EXCEPTION 'Expected 1 amount mismatch result, found %', actual_count;
    END IF;

    SELECT COUNT(*)
    INTO actual_count
    FROM order_payment_validation
    WHERE qa_status = 'ORDER_NOT_MARKED_PAID';

    IF actual_count <> 0 THEN
        RAISE EXCEPTION
            'Expected no order status mismatch results, found %',
            actual_count;
    END IF;
END
$$;

DO $$
DECLARE
    actual_count INTEGER;
    actual_missing_count INTEGER;
    actual_refunded_count INTEGER;
    actual_total NUMERIC(10, 2);
    actual_average NUMERIC(10, 2);
    actual_successful_total NUMERIC(10, 2);
    actual_refunded_total NUMERIC(10, 2);
    actual_unsettled_total NUMERIC(10, 2);
    actual_timestamped_count INTEGER;
    actual_timestamp_coverage NUMERIC(5, 2);
    actual_success_rate NUMERIC(5, 2);
    actual_successful_amount_percent NUMERIC(5, 2);
BEGIN
    SELECT COUNT(*)
    INTO actual_count
    FROM payment_method_summary;

    IF actual_count <> 3 THEN
        RAISE EXCEPTION
            'Expected 3 payment method summary rows, found %',
            actual_count;
    END IF;

    SELECT
        payment_count,
        successful_payment_rate_percent,
        total_payment_amount,
        average_payment_amount,
        successful_payment_amount,
        successful_payment_amount_percent,
        refunded_count,
        refunded_payment_amount,
        timestamped_payment_count,
        timestamp_coverage_percent
    INTO
        actual_count,
        actual_success_rate,
        actual_total,
        actual_average,
        actual_successful_total,
        actual_successful_amount_percent,
        actual_refunded_count,
        actual_refunded_total,
        actual_timestamped_count,
        actual_timestamp_coverage
    FROM payment_method_summary
    WHERE payment_method = 'CARD';

    IF actual_count <> 6
        OR actual_success_rate <> 66.67
        OR actual_total <> 515.40
        OR actual_average <> 85.90
        OR actual_successful_total <> 405.50
        OR actual_successful_amount_percent <> 78.68
        OR actual_refunded_count <> 1
        OR actual_refunded_total <> 60.00
        OR actual_timestamped_count <> 5
        OR actual_timestamp_coverage <> 83.33 THEN
        RAISE EXCEPTION
            'Unexpected CARD payment summary: count=%, success_rate=%, total=%, average=%, successful_total=%, successful_amount_percent=%, refunded_count=%, refunded_total=%, timestamped=%, coverage=%',
            actual_count,
            actual_success_rate,
            actual_total,
            actual_average,
            actual_successful_total,
            actual_successful_amount_percent,
            actual_refunded_count,
            actual_refunded_total,
            actual_timestamped_count,
            actual_timestamp_coverage;
    END IF;

    SELECT
        pending_count,
        successful_payment_rate_percent,
        successful_payment_amount_percent,
        unsettled_payment_amount,
        missing_paid_at_count,
        timestamp_coverage_percent
    INTO
        actual_count,
        actual_success_rate,
        actual_successful_amount_percent,
        actual_unsettled_total,
        actual_missing_count,
        actual_timestamp_coverage
    FROM payment_method_summary
    WHERE payment_method = 'BANK_TRANSFER';

    IF actual_count <> 1
        OR actual_success_rate <> 0.00
        OR actual_successful_amount_percent <> 0.00
        OR actual_unsettled_total <> 35.99
        OR actual_missing_count <> 1
        OR actual_timestamp_coverage <> 0.00 THEN
        RAISE EXCEPTION
            'Unexpected BANK_TRANSFER payment summary: pending=%, success_rate=%, successful_amount_percent=%, unsettled_total=%, missing_paid_at=%, coverage=%',
            actual_count,
            actual_success_rate,
            actual_successful_amount_percent,
            actual_unsettled_total,
            actual_missing_count,
            actual_timestamp_coverage;
    END IF;
END
$$;

-- A zero method total has no amount percentage, even with successful payments.
BEGIN;

DELETE FROM payments WHERE payment_method = 'PAYPAL';
INSERT INTO payments (id, order_id, payment_method, status, amount, paid_at) VALUES
    (301, 2, 'PAYPAL', 'SUCCESS', 10.00, '2026-02-01 16:50:00'),
    (302, 2, 'PAYPAL', 'REFUNDED', -10.00, NULL);

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM payment_method_summary
        WHERE payment_method = 'PAYPAL'
          AND payment_count = 2 AND success_count = 1 AND refunded_count = 1
          AND total_payment_amount = 0.00 AND average_payment_amount = 0.00
          AND successful_payment_amount = 10.00
          AND refunded_payment_amount = -10.00
          AND unsettled_payment_amount = 0.00
          AND successful_payment_rate_percent = 50.00
          AND successful_payment_amount_percent IS NULL
          AND timestamped_payment_count = 1 AND missing_paid_at_count = 1
          AND timestamp_coverage_percent = 50.00
    ) THEN
        RAISE EXCEPTION 'Zero method total must preserve counts and leave amount share undefined';
    END IF;
END
$$;

UPDATE payments SET amount = 10.00 WHERE id = 302;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM payment_method_summary
        WHERE payment_method = 'PAYPAL'
          AND payment_count = 2 AND total_payment_amount = 20.00
          AND average_payment_amount = 10.00
          AND successful_payment_amount_percent = 50.00
          AND successful_payment_rate_percent = 50.00
          AND timestamp_coverage_percent = 50.00
    ) THEN
        RAISE EXCEPTION 'A nonzero method total must restore the successful amount share';
    END IF;
END
$$;

ROLLBACK;
