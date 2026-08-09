# PGQ (Postgres Queue)

A lightweight Change Data Capture (CDC) and queuing system built natively in PostgreSQL using PL/pgSQL, triggers, and `FOR UPDATE SKIP LOCKED`.

---

## Architecture

All objects reside in the `pgq` schema.

- **`pgq.config`**: Stores table-to-topic trigger rules.
- **`pgq.queue`**: Pending event queue.
- **`pgq.queue_log`**: Audit history for released or reverted queue items.

### Data Model: `pgq.config`

| Column | Type | Constraints | Notes |
| :--- | :--- | :--- | :--- |
| `id` | `UUID` | Primary Key | Auto-generated UUIDv7. |
| `schema_table` | `VARCHAR` | NOT NULL | Target table (`schema.table`). |
| `topic` | `VARCHAR` | NOT NULL | Queue stream name. |
| `description` | `TEXT` | NULL | Setup metadata. |
| `is_insert` | `BOOLEAN` | Default `FALSE` | Track `INSERT` events. |
| `is_update` | `BOOLEAN` | Default `FALSE` | Track `UPDATE` events. |
| `is_delete` | `BOOLEAN` | Default `FALSE` | Track `DELETE` events. |
| `created_at` | `BIGINT` | NOT NULL | Creation epoch ms (immutable). |
| `created_by` | `VARCHAR` | NOT NULL | Postgres creator user. |
| `updated_at` | `BIGINT` | NOT NULL | Last update epoch ms. |
| `updated_by` | `VARCHAR` | NOT NULL | Postgres modifier user. |
| `deleted_at` | `BIGINT` | NULL | Soft-delete epoch ms. |
| `deleted_by` | `VARCHAR` | NULL | Postgres soft-deletion user. |

> Unique Constraint: `(schema_table, topic)`

---

## API Summary

- **`pgq.pgq_update()`**: Internal trigger function appending events (`INSERT`, `UPDATE`, `DELETE`) to `pgq.queue`. Merges `old`/`new` row state into a single `JSONB` column.
- **`pgq.pgq_create(...)`**: Configures monitoring rules in `pgq.config` and manages target table triggers.
- **`pgq.pgq_drop(...)`**: Soft-deletes configuration rules and removes associated triggers.
- **`pgq.pgq_assign(...)`**: Locks pending queue items using `SKIP LOCKED` and returns a generated `batch_id`.
- **`pgq.pgq_lookup(...)`**: Retrieves active queue records locked under a `batch_id`.
- **`pgq.pgq_unassign(...)`**: Unlocks items for a `batch_id` (`batch_id = NULL`) so they can be re-processed.
- **`pgq.pgq_release(...)`**: Archives consumed items to `pgq.queue_log` and removes them from `pgq.queue`.
- **`pgq.pgq_revert(...)`**: Archives item/batch as canceled and hard-deletes from `pgq.queue`.
- **`pgq.pgq_help()`**: Displays dynamic function signatures and documentation.

---

## Installation

Run the installation script against your PostgreSQL 13+ database:

## Quickstart

```sql
-- 1. Register a table topic
SELECT pgq.pgq_create('public.orders', 'order_events', true, true, false, 'Track orders');

-- 2. Lock a batch for processing (Worker)
SELECT pgq.pgq_assign('order_events', 50) AS batch_id;

-- 3. Read locked batch payload
SELECT * FROM pgq.pgq_lookup('YOUR_BATCH_ID'::uuid);

-- 4. Finish batch lifecycle
SELECT pgq.pgq_release('YOUR_BATCH_ID'::uuid);   -- Success: Archive & Purge
SELECT pgq.pgq_unassign('YOUR_BATCH_ID'::uuid);  -- Failed: Return to Queue
SELECT pgq.pgq_revert('YOUR_BATCH_ID'::uuid);    -- Cancel: Archive & Delete
```
