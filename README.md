# Library API

Rails 8.1 staff API for lending physical books. **Local demo only.** Anyone with access can change the catalog and read borrower details. Use fictional data.

## Quick start

With Docker Engine, current BuildKit and Compose v2, run `docker compose up -d --build`.
Open [Swagger UI](http://127.0.0.1:8080) and execute `GET /ready`. Expect 200 once PostgreSQL is ready.
The API also listens on <http://127.0.0.1:3000>. Set `DOCS_PORT` and `WEB_PORT` before starting to change ports.

Use card `000001` (Anna Nowak) or `000002` (Jan Kowalski). Keep leading zeros.

On a fresh development database, Compose loads the demo in one transaction.
Use the copy details endpoint to inspect the loan history.

| Title | Serial | State on setup day |
| --- | --- | --- |
| Eden | — | No copies |
| Solaris | 100001 | Available, one past return |
| Solaris | 100002 | Overdue since yesterday |
| A Wizard of Earthsea | 100003 | Due today |
| A Wizard of Earthsea | 100004 | Due in three days |

## Borrow and return

In Swagger UI, select **Try it out**, fill in the values and select **Execute**.
All paths below start with `/api/v1`.

1. List `GET /book_copies?status=available`. Find Solaris, serial `100001`.
2. Send `POST /book_copies/100001/loans` with `{"card_number":"000002"}`. Save `data.id` from the 201 response.
3. Repeat the request to see a 409 conflict. Inspect `GET /book_copies/100001` for loan history.
4. Send `PUT /loans/{id}/return` with the saved loan ID and no body. A replay keeps the original return time.

## Reminders

The worker scans at 08:00 and 16:00 in the library time zone (Europe/Warsaw by default).
Run `docker compose exec web bin/rails reminders:dispatch` on setup day.
The command logs both reminders locally. It skips reminders already sent by
the worker or a previous dispatch. No email leaves the demo.

## Restart and reset

Restart with `docker compose down` followed by `docker compose up -d`.
The volume retains edits and original due dates. To retry a failed seed or
add missing demo cards after migration, run `docker compose run --rm setup bin/rails db:seed`.
Existing cards keep their edits. Any existing author prevents catalog seeding.

**This deletes all local catalog, reader, loan and queue data for this Compose project.**
To start over with fresh dates, run `docker compose down -v` followed by
`docker compose up -d --build`.

## Checks

Run `bin/check` from the repository root with Docker, a POSIX shell and curl.
It runs these gates in order and stops on failure.

- `bin/lint` runs RuboCop.
- `bin/security` runs Brakeman and updates the bundler-audit advisory database. Network access required.
- `bin/test` runs RSpec on PostgreSQL, including OpenAPI contracts, race and query-count tests. SimpleCov requires 95% lines and 90% branches. Open `coverage/index.html` for details.
- `bin/smoke` checks the production image, exercises the live API through Swagger’s proxy, verifies the worker, stops PostgreSQL and checks restart persistence. It removes its isolated Compose project and volume.

See [architecture](docs/architecture.md) for consistency rules, repairs and reminder guarantees.
There is no authentication, real mail transport or deployment configuration.
Before public use, add authorization, TLS, managed secrets, log redaction, backups and monitoring.
