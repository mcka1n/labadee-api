# Labadee Events API

Labadee - Events API takes its name from a port/beach located on the northern
coast of Haiti.

I started this small project while I was visiting this beautiful beach in Haiti,
I got inspired by the warm blue waters, the hundreds of *events* and tours near
the beach and of course by the friendly people from the flea markets.

The maintained local stack uses Rails 8.1.4.1, Ruby 3.4.13, Mongoid 9.1.3,
and MongoDB 8.0.34. MongoDB is the only database; Active Record and unused
Rails storage, frontend, and SQL-backed job/cache systems are not enabled.

## Run locally with Docker Compose

Start Docker Desktop, then generate private local credentials:

```sh
bin/configure
```

This uses the Ruby already installed on macOS. If Ruby is unavailable, use:

```sh
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/app" -w /app ruby:3.4.13-slim ruby bin/configure
```

The command creates `.env` with a random `SECRET_KEY_BASE` and `SEED_PASSWORD`.
It refuses to overwrite an existing file. Keep `.env` private; it is excluded
from Git and Docker images. `.env.example` describes the available settings.

```sh
docker compose build app
docker compose run --rm app bin/setup
docker compose up -d app
```

The API listens on `http://127.0.0.1:3000`. MongoDB is available only inside
Compose. Its named `mongo_8_0` volume is separate from any installed Homebrew
MongoDB database. Development and tests use separate databases.

`bin/setup` checks dependencies, creates Mongoid indexes, and runs repeatable
local seeds. The seeded email defaults to `developer@example.test`; its password
is the `SEED_PASSWORD` in `.env`. Repeating setup preserves the existing user's
password and token. Seeds refuse to run in production. Sign in with the seeded
credentials to retrieve the token; no client key is needed.

Stop services with `docker compose down`. This keeps the named database volume.
After editing source code, run `docker compose up -d --build app` to rebuild it.

## Use the API

Open [the interactive API reference](http://127.0.0.1:3000/docs) after starting
Compose. It documents every supported endpoint and lets you try requests against
your running server. The [API guide](docs/api.md) includes complete examples,
field definitions, error responses, and migration instructions. The
[OpenAPI specification](docs/openapi.yaml) is also served at `/openapi.yaml`.

Register with `POST /v1/users`, or sign in with an existing account:

```sh
export LABADEE_URL=http://127.0.0.1:3000
curl --fail-with-body "$LABADEE_URL/v1/users/sign_in" \
  -H 'Content-Type: application/json' \
  --data '{"user":{"email":"person@example.test","password":"example-password-42"}}'
```

The response contains `success`, `auth_token`, and `email`. Set `LABADEE_TOKEN`
to the returned `auth_token` in your local shell, then send it on every event
and attendee request:

```sh
curl --fail-with-body "$LABADEE_URL/v1/events" \
  -H "Authorization: Bearer $LABADEE_TOKEN"
```

Each user has one token. Sign-in returns the same token; it does not expire.
Registration and sign-in are public. Resource requests require the Bearer header;
client keys, query tokens, and cookies do not authenticate. Existing user tokens
continue to work when moved from the URL into that header. This is a breaking
change for clients still sending `key` or `token` query parameters.

| Method | Path | Purpose |
| --- | --- | --- |
| POST | `/v1/users` | Register; returns `201` with token and email. |
| POST | `/v1/users/sign_in` | Sign in; returns `200` with token, email, and success. |
| GET / POST | `/v1/events` | List events / create an event (`200`). |
| GET / PUT / PATCH / DELETE | `/v1/events/:id` | Read / update / delete an event (`204` on delete). |
| GET / POST | `/v1/events/:event_id/attendees` | List attendees / join an event (`200`). |
| GET | `/v1/events/:event_id/attendees/:id` | Read an event's attendance record. |

All authenticated users can read events and attendees. Only event owners can
update or delete their events. IDs are strings, coordinates use
`[longitude, latitude]`, and validation errors are keyed by field. Event and
attendee creation preserve the existing v1 `200` success status.

The supported API does not include attendee update/delete, a users index,
pagination, or a token revocation endpoint. Other inherited HTML and Devise
routes are not supported API contracts. The root's old `/sign_in` redirect is
not a health endpoint.

## Verification

```sh
docker compose run --rm app bin/check
docker compose run --rm app bundle-audit check --update
docker compose run --rm app brakeman --no-pager --exit-on-warn --exit-on-error
```

`bin/check` runs Minitest against MongoDB, checks Zeitwerk, and verifies eager
loading and MongoDB connectivity under production configuration with the
isolated test database. Test cleanup refuses databases whose names do not end
in `_test`. No actual email or external geocoding is used in tests.

CI uses the same pinned Docker images and checks on `ubuntu-22.04`. This runner's
current 6.8 kernel avoids MongoDB 8.0.34's incompatibility with newer hosted-runner
kernels. Reevaluate the runner pin when updating MongoDB. Dependabot checks Ruby,
Docker, and Actions dependencies monthly; a scheduled CI run also refreshes the
security audit monthly. These workflows become active when pushed to GitHub.

Indexes and seeds can be rerun independently:

```sh
docker compose run --rm app bin/rails db:mongoid:create_indexes
docker compose run --rm app bin/rails db:seed
```

For native Ruby execution, use `.ruby-version`, install the locked Bundler,
and set `SECRET_KEY_BASE`, `MONGODB_URI`, and `MONGODB_TEST_URI`. Native database
URIs must reference different development and test databases. Compose supplies
these URIs automatically. Deployment hosting, TLS, and production operations
remain outside this local setup.

## Working with coding agents

Project guidance lives in [AGENTS.md](AGENTS.md). See the
[agent development guide](docs/agent-development.md) for task briefs, review
boundaries, and isolated verification commands.

## Upgrade history and recovery

The [execution record](docs/upgrade/README.md) documents the tested Rails, Ruby,
Mongoid, and database transitions, original defects, and compatibility decisions.
The original revision is tagged `upgrade/original-rails-5.0`; passing Rails
checkpoints are tagged `upgrade/rails-VERSION` and Ruby transitions have matching
`upgrade/ruby-VERSION` tags.

To inspect an earlier passing checkpoint, first save any local edits, check out
its tag, and use that revision's `compose.upgrade.yml`:

```sh
git switch --detach upgrade/rails-6.1.7.10
docker compose -p labadee-upgrade -f compose.upgrade.yml build app
docker compose -p labadee-upgrade -f compose.upgrade.yml run --rm app bin/rails test
```

Return with `git switch upgrade/rails-8.1`. Each checkpoint uses its matching
runtime and a separate database volume per server version. Do not attach a new
MongoDB major version to an old version's data directory. Existing laptop
MongoDB data was not modified; the upgraded development database starts fresh.
