-- Database backfill script: db-backfill-job.sql
-- Performs throttled batch migration of sensitive plaintext customer data

-- Configures local session parameter
SET lock_timeout = '2000'; -- 2 seconds lock timeout

DO $$
DECLARE
  v_batch_size INT := 1000;
  v_rows_updated INT;
  v_total_updated INT := 0;
BEGIN
  RAISE NOTICE 'Starting throttled database data migration...';

  LOOP
    -- Update a batch of rows that have not yet been encrypted
    UPDATE customer_profiles
    SET encrypted_email = pgp_sym_encrypt(email, current_setting('app.encryption_key', true))
    WHERE encrypted_email IS NULL
      AND id IN (
        SELECT id 
        FROM customer_profiles
        WHERE encrypted_email IS NULL
        LIMIT v_batch_size
        FOR UPDATE SKIP LOCKED
      );

    GET DIAGNOSTICS v_rows_updated = ROW_COUNT;
    v_total_updated := v_total_updated + v_rows_updated;

    -- Logging batch details
    RAISE NOTICE 'Batch complete. Rows updated: %. Total updated: %', v_rows_updated, v_total_updated;

    -- Exit loop when no more rows match
    EXIT WHEN v_rows_updated = 0;

    -- Throttling wait to prevent CPU exhaustion on PostgreSQL primary instance
    PERFORM pg_sleep(0.1); -- 100ms pause
  END LOOP;

  RAISE NOTICE 'Migration job finished. Total rows processed: %', v_total_updated;
END $$;
