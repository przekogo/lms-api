# Library API implementation brief

This is the agreed design, not a report of implemented features. The staff API tracks physical copies. A book describes a catalog entry, not an item that can be lent. No authentication, reader management, real mail transport or deployment infrastructure is in scope. Do not expose the demo publicly.

## Domain and invariants

```mermaid
erDiagram
  AUTHOR ||--o{ BOOK : writes
  BOOK ||--o{ BOOK_COPY : owns
  BOOK_COPY ||--o{ LOAN : records
  READER ||--o{ LOAN : borrows
  LOAN ||--o{ LOAN_REMINDER : triggers
```

Use bigint keys, required foreign keys and non-null required attributes. Validate inputs in Rails and enforce integrity in PostgreSQL. Keep `structure.sql` under version control.

- Author names need not be unique. Each book has exactly one author. A unique expression index pairs author ID with the lowercased title after collapsing whitespace and trimming. Preserve the display title. Retirement never releases this identity. A second edition requires an explicit model change.
- Copies and readers have separate, unique, externally supplied six-digit string identifiers. Preserve leading zeros. Never reuse serial numbers. Readers have a full name and a trimmed, lowercased email with case-insensitive uniqueness. History references current reader data, not snapshots.
- A loan records `borrowed_at`, `due_on` and nullable `returned_at`. Reject returns before borrowing. A partial unique index on copy ID where `returned_at IS NULL` allows at most one open loan. No reader quota. Overdue loans stay open.
- `LoanPolicy` sets the due date once, 30 calendar days after the local borrowing date. Use UTC timestamps, ISO 8601 responses and local calendar dates in the configured library zone (default `Europe/Warsaw`). A loan becomes overdue the day after its due date.
- A copy is retired if `retired_at` is set, borrowed if it has an open loan, otherwise available. No persisted status. A book may have zero copies or only retired copies. It remains listed until explicitly retired.

## Writes and concurrency

Rails API-only. Keep HTTP parsing and exception mapping in versioned controllers. Models enforce business rules. Plain Ruby operations with `call` own multi-record transactions and locking. Inject replaceable dependencies through constructors where useful. Simple writes such as author creation need no operation. Avoid lifecycle callbacks for cross-record writes, generic base classes, repositories and event buses.

`Book.available_copies_count` buys a cheap catalog read at the cost of serializing writes per title. It must equal the number of non-retired copies without an open loan. Enforce non-negativity in SQL. Never use this projection to decide whether a specific copy can be lent.

| Operation | Atomic effect |
| --- | --- |
| `Catalog::CreateBook` | Create the title with zero or one copy. An invalid copy rolls back both writes. |
| `Catalog::AddCopy` | Require an active book, create a copy and increment availability. |
| `Circulation::BorrowCopy` | Require an active book and available copy, create a loan and decrement availability. |
| `Circulation::ReturnCopy` | Close the specified loan once and increment availability once. Replays return the original result, even after another loan starts. |
| `Catalog::RetireCopy` | Reject open loans. Retire once and decrement availability once. |
| `Catalog::RetireBook` | Reject any open loan. Retire all remaining copies and the book together, setting availability to zero. |

Lock affected rows in order: book, copies in ascending ID order, loans, reminders. Re-read state under lock, not from cached associations. Repeated retirement is a no-op. No restoration or hard deletion. Keep history and authors. `catalog:check_availability` reports drift; `catalog:reconcile_availability` recomputes under the same book lock. No scheduled repair masking bugs.

## HTTP contract

Run `docker compose up` and open `http://127.0.0.1:8080` (override with `DOCS_PORT`). Select `GET /up`, **Try it out**, then **Execute**. Expect 200 with an empty body. The loopback-only demo proxies requests on the same origin; the API does not enable cross-origin access.

Prefix `/api/v1`. Keep `docs/openapi.yaml` in sync with each slice. Reject unknown fields and filters. Use plain Ruby serializers over preloaded data and composable query objects for nontrivial reads only.

| Method and path | Contract |
| --- | --- |
| `GET /authors`, `POST /authors` | Partial name search; create by name. |
| `GET /books`, `POST /books` | Filter by `author_id` and partial `title`; create with `title`, `author_id` and optional `copy.serial_number`. Include author and available count. |
| `GET /books/:id`, `DELETE /books/:id` | Inspect or retire a title. |
| `POST /books/:id/copies` | Supply `serial_number`. |
| `GET /book_copies` | Filter by `book_id` and `status`. Include serial, title, author and status, not reader data. |
| `GET /book_copies/:serial_number` | Include book and complete loan history newest first, with loan IDs, dates and reader details. |
| `DELETE /book_copies/:serial_number` | Retire one copy. |
| `POST /book_copies/:serial_number/loans` | Supply `card_number`. Return loan ID, serial, card number and dates. |
| `PUT /loans/:id/return` | Empty body. Server timestamps the return. Never target the latest loan by serial. |

Lists exclude retired records; detail routes include them. Combine filters, match text case-insensitively and order by ID. Offset pagination defaults to 25, maximum 100. Wrap resources in `data`; lists add `meta` with `page`, `per_page`, `total_count`. Never paginate embedded history.

Use 200 for reads and returns, 201 for creates, 204 for retirement. Errors contain `errors` entries with stable `code`, English `message` and optional `field`. Use 400 for malformed structure, 404 for missing resources, 409 for uniqueness or state conflicts, 422 for invalid values and sanitized 500 for unexpected failures. Distinguish `book_already_exists` from `book_retired`.

## Reminders

Solid Queue runs `ScanLoanRemindersJob` at 08:00 and 16:00 local time. `ReminderPolicy` maps `upcoming_due` to three days before and `due_today` to the due date. Select open loans in batches using a partial index on `due_on`. No scheduling during borrowing.

Find or create a reminder unique on `(loan_id, kind)` only when eligible. Enqueue all eligible unsent reminders, including previous records missed between commit and enqueue. The queue database is separate; these writes are not atomic.

`DeliverLoanReminderJob` locks the loan then reminder, checks `sent_at`, open status and local date again, calls Action Mailer `deliver_now` and records success. Log recipient, subject, title, serial and due date only in demo delivery. Retry transient errors with bounded backoff. Surface unexpected failures. Skip stale work, including retries on later days.

Delivery is best-effort within the target day. A later scan can recover a failed enqueue that same day. Scans never backfill a missed day. If the mail provider accepts a message before the transaction commits, a worker crash can leave sent_at unset and a retry can send a duplicate. Reconsider holding locks across delivery before adding network transport. `reminders:dispatch` uses the same scanner as scheduled runs.

## Delivery and verification

- Pin compatible stable versions and commit the lockfile. One multi-stage Dockerfile with development and non-root production targets. `docker compose up` needs no manual setup. Healthy PostgreSQL precedes one-shot database setup, then web and worker. Serve Swagger UI separately with local-only API access. `/up` checks liveness; `/ready` checks database readiness.
- Seed demo data atomically once. Preserve changes across restarts. Include readers, empty and unavailable titles, several copies, history, overdue loans and both reminder cases. Document demo cards, reset and dispatch. Log request IDs and operational outcomes without production reader data.
- Use RSpec, deterministic FactoryBot data, Rails time helpers and real PostgreSQL. Test business behavior first. Cover constraints bypassing Rails, rollback, replay after reborrowing, DST and date boundaries, delayed deliveries, retry and deterministic availability sequences. Validate requests and responses against OpenAPI and check query growth for N+1 regressions.
- Exercise competing borrows, different copies, double returns, retirement versus borrowing or adding, duplicate titles and competing deliveries. Use committed setup, separate connections, explicit synchronization, timeouts, propagated thread errors and isolated cleanup. No timing sleeps.
- Docker-backed `bin/test`, `bin/lint`, `bin/security`, `bin/smoke` and `bin/check`. RuboCop with Rails and RSpec, Brakeman, bundler-audit, SimpleCov minimum 95% lines and 90% branches including unloaded app files. Smoke-test the live HTTP lifecycle from author creation through retirement. No GitHub Actions.
- Deliver tested vertical slices: bootstrap, catalog, circulation, retirement and reconciliation, reminders, contract UI, integration checks and documentation. Keep commits focused. Replace this brief with `docs/architecture.md` and a short English README reflecting verified behavior and limitations.
