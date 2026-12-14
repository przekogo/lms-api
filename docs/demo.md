# Local demo

Run `docker compose up -d --build` and open <http://127.0.0.1:8080>.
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

Run `docker compose exec web bin/rails reminders:dispatch` on setup day.
The command logs both reminders locally. It skips reminders already sent by
the worker or a previous dispatch. No email leaves the demo.

Restart with `docker compose down` followed by `docker compose up -d`.
The volume retains edits and original due dates. To retry a failed seed or
add missing demo cards after migration, run `docker compose run --rm setup bin/rails db:seed`.
Existing cards keep their edits. Any existing author prevents catalog seeding.

## Reset

**This deletes all local catalog, reader, loan and queue data for this Compose project.**
To start over with fresh dates, run `docker compose down -v` followed by
`docker compose up -d --build`.

Run `bin/smoke` for an isolated HTTP lifecycle check. It creates and removes
its own Compose project and volume. The full `bin/check` includes this step.
