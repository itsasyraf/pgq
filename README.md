# PGQ (Postgres Queue)

**PGQ** is a high-performance, lightweight Change Data Capture (CDC) and queuing solution built natively in PostgreSQL using PL/pgSQL, event triggers, and `FOR UPDATE SKIP LOCKED` concurrency control.

---

## Features

- **Native Trigger-Based CDC**: Capture `INSERT`, `UPDATE`, and `DELETE` operations automatically across target tables.
- **Multi-Topic Per Target**: Multiple streams/topics can monitor the same target table with independent configurations.
- **Unified Payload**: Mutations are recorded with `old` and `new` row states merged into a single `JSONB` document (`{"old": ..., "new": ...}`).
- **High-Throughput Concurrency**: Consumes queues in batches using `FOR UPDATE SKIP LOCKED` without blocking writer transactions.
- **Audit Logging**: Completed (`pgq_release`) or canceled (`pgq_revert`) queue items are archived into `pgq.queue_log` with detailed remarks.
- **Time-Ordered UUIDs**: Natively powered by UUIDv7 for clustered indexing and chronologically sequential keys.

---

## Data Model

All PGQ objects reside inside the isolated `pgq` schema.

### `pgq.config`
Stores table-to-topic monitoring settings.

| Column | Type | Constraints | Description |
| :--- | :--- | :--- | :--- |
| `id` | `UUID` | Primary Key | UUIDv7 generated automatically. |
| `schema_table` | `VARCHAR` | NOT NULL | Target table (`schema.table`). |
| `topic` | `VARCHAR` | NOT NULL | Assigned queue stream/topic name. |
| `description` | `TEXT` | NULL | Optional metadata/notes. |
| `is_insert` | `BOOLEAN` | Default `FALSE` | Enable `INSERT` event monitoring. |
| `is_update` | `BOOLEAN` | Default `FALSE` | Enable `UPDATE` event monitoring. |
| `is_delete` | `BOOLEAN` | Default `FALSE` | Enable `DELETE` event monitoring. |
| `created_at` | `BIGINT` | Epoch ms | Record creation timestamp (immutable on update). |
| `created_by` | `VARCHAR` | `CURRENT_USER` | Creator role (immutable on update). |
| `updated_at` | `BIGINT` | Epoch ms | Last modification timestamp. |
| `updated_by` | `VARCHAR` | `CURRENT_USER` | Last modification database user. |
| `deleted_at` | `BIGINT` | NULL | Epoch ms timestamp when soft-deleted. |
| `deleted_by` | `VARCHAR` | NULL | User who performed soft deletion. |

> Unique Constraint: `(schema_table, topic)`

### `pgq.queue`
Active pending queue queue events.

| Column | Type | Description |
| :--- | :--- | :--- |
| `id` | `UUID` | Primary Key (UUIDv7). |
| `schema_table` | `VARCHAR` | Source table (`schema.table`). |
| `topic` | `VARCHAR` | Targeted topic stream. |
| `action` | `VARCHAR(10)` | `INSERT`, `UPDATE`, or `DELETE`. |
| `queue_remark` | `TEXT` | Lifecycle processing notes/status. |
| `data` | `JSONB` | JSON object containing `{"old": ..., "new": ...}` payloads. |
| `batch_id` | `UUID` | Assigned lock batch UUID (NULL if unassigned). |
| `created_at` | `BIGINT` | Epoch timestamp (ms). |
| `created_by` | `VARCHAR` | Database user that executed the target mutation. |

### `pgq.queue_log`
Historical audit log for released (consumed) or reverted (canceled) queue items.

---

## API Reference

### `pgq.pgq_create(...)`
Registers table event tracking in `pgq.config` and automatically attaches/refreshes event triggers on the target table.

```sql
SELECT pgq.pgq_create(
    p_schema_table => 'public.orders',
    p_topic        => 'order_sync',
    p_is_insert    => TRUE,
    p_is_update    => TRUE,
    p_is_delete    => FALSE,
    p_description  => 'Monitor orders for real-time inventory sync'
);
