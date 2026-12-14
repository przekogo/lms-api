# Library architecture

## Domain and invariants

```mermaid
erDiagram
  AUTHOR ||--o{ BOOK : writes
  BOOK ||--o{ BOOK_COPY : owns
  BOOK_COPY ||--o{ LOAN : records
  READER ||--o{ LOAN : borrows
  LOAN ||--o{ LOAN_REMINDER : triggers
```

PostgreSQL enforces foreign keys, required columns, checks and unique indexes. See [structure.sql](../db/structure.sql) for the exact constraints. Rails validates input and maps failures to the [HTTP contract](openapi.yaml).

- Author names need not be unique. Each book has exactly one author. A unique expression index pairs author ID with the lowercased title after collapsing whitespace and trimming. Preserve the display title. Retirement never releases this identity. A second edition requires an explicit model change.
- Copies and readers have separate, unique, externally supplied six-digit string identifiers. Preserve leading zeros. Never reuse serial numbers. Readers have a full name and a trimmed, lowercased email with case-insensitive uniqueness. History references current reader data, not snapshots.
- A loan records `borrowed_at`, `due_on` and nullable `returned_at`. Reject returns before borrowing. A partial unique index on copy ID where `returned_at IS NULL` allows at most one open loan. No reader quota. Overdue loans stay open.
- `LoanPolicy` sets the due date once, 30 calendar days after the local borrowing date. Use UTC timestamps, ISO 8601 responses and local calendar dates in the configured library zone (default `Europe/Warsaw`). A loan becomes overdue the day after its due date.
- A copy is retired if `retired_at` is set, borrowed if it has an open loan, otherwise available. No persisted status. A book may have zero copies or only retired copies. It remains listed until explicitly retired.

## Writes and concurrency

Versioned controllers parse HTTP input and serialize preloaded associations. Lists use offset pagination (25 by default, capped at 100). Copy details include the entire loan history. Reads of retired records require detail routes.

Catalog and circulation operations own transactions. `Book.available_copies_count` buys a cheap catalog read at the cost of serializing writes per title. It must equal the number of non-retired copies without an open loan. Enforce non-negativity in SQL. Never use this projection to decide whether a specific copy can be lent.

| Operation | Atomic effect |
| --- | --- |
| `Catalog::CreateBook` | Create the title with zero or one copy. An invalid copy rolls back both writes. |
| `Catalog::AddCopy` | Require an active book, create a copy and increment availability. |
| `Circulation::BorrowCopy` | Require an active book and available copy, create a loan and decrement availability. |
| `Circulation::ReturnCopy` | Close the specified loan once and increment availability once. Replays return the original result, even after another loan starts. |
| `Catalog::RetireCopy` | Reject open loans. Retire once and decrement availability once. |
| `Catalog::RetireBook` | Reject any open loan. Retire all remaining copies and the book together, setting availability to zero. |

Lock affected rows in order: book, copies in ascending ID order, loans, reminders. Re-read state under lock, not from cached associations. Repeated retirement is a no-op. No restoration or hard deletion. Keep history and authors. `catalog:check_availability` reports drift; `catalog:reconcile_availability` recomputes under the same book lock. No scheduled repair masking bugs.

## Reminders

Solid Queue runs `ScanLoanRemindersJob` at 08:00 and 16:00 local time. `ReminderPolicy` maps `upcoming_due` to three days before and `due_today` to the due date. Select open loans in batches using a partial index on `due_on`. No scheduling during borrowing.

Each batch locks open loans in ID order and rechecks eligibility. One bulk insert skips existing `(loan_id, kind)` pairs. One read collects pending pairs, including previously failed enqueues. Locks are released before enqueueing individual jobs. The queue database is separate; these writes are not atomic.

`DeliverLoanReminderJob` locks the loan then reminder, checks `sent_at`, open status and local date again, calls Action Mailer `deliver_now` and records success. Log recipient, subject, title, serial and due date only in demo delivery. I/O errors, timeouts and deadlocks get up to four delivery attempts with polynomial backoff. Surface unexpected failures. Skip stale work, including retries on later days.

Delivery is best-effort within the target day. A later scan can recover a failed enqueue that same day. Scans never backfill a missed day. If the mail provider accepts a message before the transaction commits, a worker crash can leave `sent_at` unset and a retry can send a duplicate. Reconsider holding locks across delivery before adding network transport. `reminders:dispatch` uses the same scanner as scheduled runs.

## Operations and extension points

Run `docker compose exec web bin/rails catalog:check_availability` to log each mismatched book ID and both counts. Investigate the writer, then run `docker compose exec web bin/rails catalog:reconcile_availability` and repeat the check. Repair recomputes each candidate after acquiring its lock so a concurrent return is preserved.

Change `LoanPolicy` for new borrowing periods. Existing loans retain their stored dates. New reminder kinds require matching changes to `ReminderPolicy`, the SQL kind constraint and mail content. For real delivery, replace the production mailer guard and configure a transport with provider-side idempotency keyed by loan and kind.

The production image runs as a non-root user and excludes demo seeds. Development logs contain reminder payloads. Production refuses delivery and leaves reminders pending. Deployment also needs staff access controls, protected databases, secrets, TLS, log filtering, backups and alerts for queue failures and count drift.
