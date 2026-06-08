# Deliverable 4: Zero-Downtime Database Migration Strategy

Deploying database schema changes in banking applications presents significant risks. This document details NovaPay’s database migration framework, which uses the **Expand-Contract (Parallel Schema)** pattern to guarantee zero-downtime PostgreSQL 16 migrations.

---

## 1. The Expand-Contract Database Pattern

To deploy schema changes without taking the application offline, database modifications are split into three distinct, backward-compatible phases. 

### Step-by-Step Migration Phases
We illustrate the flow using a real-world scenario: migrating a plaintext `email` column in the `customer_profiles` table to a column named `encrypted_email` to satisfy RBI data encryption requirements.

```
+-------------------------------------------------------+
| PHASE 1: EXPAND                                       |
| - Create new column `encrypted_email` (nullable)       |
| - App V(N-1) continues writing to `email`             |
| - App V(N) is deployed, writes to both columns        |
+--------------------------+----------------------------+
                           |
                           v
+-------------------------------------------------------+
| PHASE 2: MIGRATE (Backfill)                           |
| - Run batch job to encrypt and copy old `email` data  |
| - Throttled updates to prevent database locks         |
+--------------------------+----------------------------+
                           |
                           v
+-------------------------------------------------------+
| PHASE 3: CONTRACT                                     |
| - App V(N) is running on 100% of traffic              |
| - Remove old `email` column                           |
| - Make `encrypted_email` NOT NULL                     |
+-------------------------------------------------------+
```

### 1. EXPAND Phase
*   **Action:** Add the new column `encrypted_email` as nullable alongside the existing `email` column.
*   **Application Behavior:** App version $V_{N-1}$ remains unaware of the new column and reads/writes to `email`. App version $V_N$ is deployed and writes to *both* `email` and `encrypted_email` to keep them in sync, but continues reading from `email`.
*   **Reversibility:** Low risk. If rolled back, the new column is dropped.

### 2. MIGRATE Phase
*   **Action:** Run a background batch data migration to copy and encrypt historical plaintext emails into the new `encrypted_email` column.
*   **Application Behavior:** App version $V_N$ begins reading from `encrypted_email` if populated, falling back to `email` if not.
*   **Throttling & Performance:** To prevent database locks, batch sizes are capped at 1000 rows with a 100ms sleep interval between batches, using `SKIP LOCKED` to prevent query blocking.

### 3. CONTRACT Phase
*   **Action:** Once all historical rows are backfilled and verified, and App $V_{N-1}$ is completely decommissioned, the old `email` column is dropped, and `encrypted_email` is modified to `NOT NULL`.
*   **Application Behavior:** App version $V_N$ reads and writes exclusively to `encrypted_email`.
*   **Reversibility:** Irreversible without restoring from backups. This phase requires formal Technology Risk Committee (TRC) approval.

---

## 2. Version Compatibility Matrix

The matrix below illustrates the compatibility between application versions and schema states during a migration cycle.

| Schema State | App Version $V_{N-1}$ (Reads/Writes) | App Version $V_N$ (Reads/Writes) | Compatibility Status |
| :--- | :---: | :---: | :---: |
| **Initial (V1.0)** | Reads/Writes `email` | *Not Deployed* | **Compatible** |
| **Expanded (V2.0)** | Reads/Writes `email` | Reads `email` / Writes both columns | **Compatible** |
| **Migrated (V2.1)** | Reads/Writes `email` | Reads `encrypted_email` / Writes both | **Compatible** (Backward Compatible) |
| **Contracted (V2.2)**| *Incompatible (Must be scaled to 0)* | Reads/Writes `encrypted_email` | **Compatible** (Forward Baseline) |

---

## 3. Database Migration Governance Framework

To prevent unauthorized or faulty database changes, schema migrations must follow a strict review and approval checklist:

### Pre-Migration DBA Checklist
- [ ] **Lock Timeout Configuration:** All migration sessions must set `SET lock_timeout = '2s'` to prevent blocking application queries.
- [ ] **No Table Locks:** Avoid operations that require `ACCESS EXCLUSIVE` locks on large tables (e.g., adding a default value to an existing column without `DEFAULT NULL` or concurrent indexing).
- [ ] **Concurrent Indexing:** All indexes must be created using `CREATE INDEX CONCURRENTLY`.
- [ ] **Idempotence Verification:** Scripts must be written to allow safe re-runs (e.g., `ADD COLUMN IF NOT EXISTS`).
- [ ] **Rollback Script:** A tested rollback SQL script must be attached to the change request.
- [ ] **DBA Dual-Signoff:** Requires approvals from both the Lead Database Administrator and CISO.

---

## 4. Online Schema Migration Tool: `pgroll`

NovaPay uses **`pgroll`** to manage schema migrations. `pgroll` automatically creates virtual schemas (views) to serve different application versions simultaneously, abstracting the complexity of the expand-contract pattern.

### `pgroll` Configuration Sample
Below is the configuration definition file used by `pgroll` to execute the transition:

```json
{
  "name": "V2.0_add_encrypted_email",
  "operations": [
    {
      "add_column": {
        "table": "customer_profiles",
        "name": "encrypted_email",
        "type": "bytea",
        "nullable": true
      }
    }
  ]
}
```

---

## 5. Throttled Data Backfill Script

Below is the SQL script used to backfill and encrypt the plaintext emails for 100M+ customer rows, using batches and lock throttling to maintain database responsiveness:

```sql
-- Throttled Backfill Script for customer_profiles
DO $$
DECLARE
  v_batch_size INT := 1000;
  v_rows_updated INT;
  v_total_updated INT := 0;
  v_lock_timeout VARCHAR := '2s';
BEGIN
  -- Set local session lock timeout to avoid blocking core application queries
  EXECUTE format('SET lock_timeout = %L', v_lock_timeout);

  LOOP
    -- Perform updates on a limited batch using SKIP LOCKED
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

    -- Exit loop when no more rows need to be migrated
    EXIT WHEN v_rows_updated = 0;

    -- Throttling pause to allow other transactions to execute
    PERFORM pg_sleep(0.1); -- 100ms pause
  END LOOP;

  RAISE NOTICE 'Throttled backfill complete. Total migrated rows: %', v_total_updated;
END $$;
```
