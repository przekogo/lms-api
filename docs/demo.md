Development reader cards: `000001` (Anna Nowak) and `000002` (Jan Kowalski).
Fresh databases load them automatically. For an existing development database, run
`docker compose run --rm setup bin/rails db:seed` after migration. Existing cards are left unchanged.
