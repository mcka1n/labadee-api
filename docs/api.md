# Labadee v1 API

The API exchanges JSON over HTTP. Local Compose runs at
`http://127.0.0.1:3000`; use HTTPS when deployed. Set `Content-Type:
application/json` for JSON request bodies. IDs are 24-character hexadecimal
strings. Times use ISO 8601 strings with a timezone, such as
`2026-12-09T18:00:00Z`.

The running server provides an [interactive reference](http://127.0.0.1:3000/docs)
at `/docs` and a downloadable [OpenAPI specification](openapi.yaml) at
`/openapi.yaml`. Replace the host when using another environment. Try it out
sends real requests to that server, including updates and deletes.

## Authentication

Each user has one opaque Bearer token with no expiration. Register or sign in
to retrieve it. Repeated sign-ins return the same token; they do not invalidate
other clients. A token grants access as its user, so store it like a password
and send it only to your API server over HTTPS outside local development.
Do not put it in URLs or commit it to source control.

Registration and sign-in do not require a token or a client key. Every supported
event and attendee request requires:

```http
Authorization: Bearer <auth_token>
```

A missing, malformed, or unrecognized token returns `401` with
`{"message":"Invalid token"}` and `WWW-Authenticate: Bearer realm="Labadee API"`.
Cookies, request bodies, and `key`/`token` query parameters do not authenticate.
Tokens do not expire on sign-out or password changes. There is no public token
rotation endpoint. An operator can explicitly replace a compromised token in
the Rails console using `user.assign_fresh_token!`; the old token immediately
stops authenticating. The user must sign in again to retrieve the replacement.

### Register

```sh
export LABADEE_URL=http://127.0.0.1:3000
curl --fail-with-body "$LABADEE_URL/v1/users" \
  -H 'Content-Type: application/json' \
  --data '{"user":{"email":"person@example.test","password":"example-password-42"}}'
```

Success: `201 Created` with `Cache-Control: no-store`:

```json
{
  "auth_token": "example-token-replace-with-the-value-from-registration",
  "email": "person@example.test"
}
```

Email must be valid and unique, ignoring case. Passwords must contain 6–128
characters. Only `email` and `password` are accepted in the `user` object; token
assignment is handled by the server. Invalid values return `422`, for example:

```json
{"email":["has already been taken"],"password":["is too short (minimum is 6 characters)"]}
```

A missing, empty, or malformed `user` object returns `400` with
`{"message":"Missing required parameter: user"}`.

### Sign in

```sh
curl --fail-with-body "$LABADEE_URL/v1/users/sign_in" \
  -H 'Content-Type: application/json' \
  --data '{"user":{"email":"person@example.test","password":"example-password-42"}}'
```

Success: `200 OK` with `Cache-Control: no-store`:

```json
{
  "success": true,
  "auth_token": "example-token-replace-with-the-value-from-sign-in",
  "email": "person@example.test"
}
```

Unknown emails and incorrect passwords return the same `401` response:

```json
{"success":false,"message":"Error with your login or password"}
```

A missing, empty, or malformed `user` object returns `422`:

```json
{"success":false,"message":"missing user parameter"}
```

Set `LABADEE_TOKEN` to the actual `auth_token` in your local shell. The examples
below expand that variable into the Authorization header. In Swagger UI, paste
the token alone into **Authorize**; it supplies the `Bearer` prefix. The page
keeps authorization in memory and clears it on reload.

### Migrating an existing client

1. Remove the `key` and `token` query parameters from every request.
2. Send your existing user token in `Authorization: Bearer <token>` instead.
3. Register or sign in without a client key. Read the same `auth_token` response
   field as before and keep it for subsequent requests.

Existing tokens remain valid; users without a stored token receive one on their
next successful sign-in. No database backfill is required. Existing `Client`
records are retained but no longer grant API access, and local setup no longer
creates a client key. Existing `.env` files can keep `SEED_CLIENT_NAME`; the
setting is unused.

## Events

Every event response contains these fields:

| Field | Type | Behavior |
| --- | --- | --- |
| `id` | string | Server-assigned event ID; read only. |
| `user_id` | string | Owner's ID, taken from the Bearer token; read only. |
| `name` | string | Required, nonblank, and unique across all events. |
| `description` | string or null | Optional description. |
| `address`, `zip`, `country` | string or null | Optional location fields. Address changes may trigger geocoding. |
| `start_date`, `end_date` | ISO 8601 string or null | Optional event times. |
| `category` | string or null | Optional category; no fixed list. |
| `coordinates` | number array or null | `[longitude, latitude]`. Geocoding may replace supplied coordinates. |
| `rank` | number or null | Defaults to `0.0`. |
| `hide` | boolean or null | Defaults to `false`; metadata only, not an access restriction. |
| `attendees` | array | Nested attendance records; read only. |
| `created_at`, `updated_at` | ISO 8601 string | Server timestamps; read only. |

### List and read

```sh
curl --fail-with-body "$LABADEE_URL/v1/events" \
  -H "Authorization: Bearer $LABADEE_TOKEN"
```

Returns `200` with an array of event objects, or `[]`. All authenticated users
can read all events and their attendees, including other users' events and
events marked `hide: true`. There is no pagination, search, or filtering.

`GET /v1/events/:id` returns `200` with one event object:

```json
{
  "id": "507f1f77bcf86cd799439011",
  "user_id": "507f191e810c19729de860ea",
  "name": "Beach gathering",
  "description": "Meet by the water",
  "address": null,
  "zip": null,
  "country": null,
  "start_date": "2026-12-09T18:00:00Z",
  "end_date": null,
  "category": null,
  "coordinates": null,
  "rank": 0.0,
  "hide": false,
  "attendees": [],
  "created_at": "2026-12-09T12:00:00Z",
  "updated_at": "2026-12-09T12:00:00Z"
}
```

A missing or malformed ID returns `404` with `{}`.

### Create

```sh
curl --fail-with-body "$LABADEE_URL/v1/events" \
  -H "Authorization: Bearer $LABADEE_TOKEN" \
  -H 'Content-Type: application/json' \
  --data '{"event":{"name":"Beach gathering","description":"Meet by the water","start_date":"2026-12-09T18:00:00Z"}}'
```

Returns `200` with the created event. The authenticated user becomes the owner.
Only writable fields from the table are accepted; supplied IDs, ownership,
timestamps, and attendees are ignored. Validation failures return `422` with
field-keyed errors, such as `{"name":["can't be blank"]}` or
`{"name":["has already been taken"]}`.

### Update and delete

Set `EVENT_ID` to a returned event ID, then update fields with `PATCH` or `PUT`:

```sh
curl --fail-with-body -X PATCH "$LABADEE_URL/v1/events/$EVENT_ID" \
  -H "Authorization: Bearer $LABADEE_TOKEN" \
  -H 'Content-Type: application/json' \
  --data '{"event":{"description":"Meet at the north entrance"}}'
```

Both methods update only supplied fields and return `200` with the event.
Validation failures return `422` and leave saved values unchanged. A missing,
empty, or malformed `event` object on create/update returns `400` with
`{"message":"Missing required parameter: event"}`.

```sh
curl --fail-with-body -X DELETE "$LABADEE_URL/v1/events/$EVENT_ID" \
  -H "Authorization: Bearer $LABADEE_TOKEN"
```

Delete returns `204 No Content` and removes the event's attendance records.
Only the owner can update or delete an event. Another authenticated user receives
`403` with `{"message":"Forbidden"}`. Missing or malformed event IDs return
`404` with `{}`.

## Attendees

Join an event as the authenticated user; no request body is needed:

```sh
curl --fail-with-body -X POST "$LABADEE_URL/v1/events/$EVENT_ID/attendees" \
  -H "Authorization: Bearer $LABADEE_TOKEN"
```

Returns `200` with an attendance record:

```json
{
  "id": "507f1f77bcf86cd799439012",
  "user_id": "507f191e810c19729de860ea",
  "event_id": "507f1f77bcf86cd799439011",
  "status": null,
  "created_at": "2026-12-09T12:05:00Z",
  "updated_at": "2026-12-09T12:05:00Z"
}
```

`id`, `user_id`, and `event_id` are strings; timestamps use ISO 8601. `status` is
an optional string and is `null` for API-created records. Body parameters cannot
change the user, event, or status. A user can join only once; duplicates return
`422` with `{"event_id":["has already been taken"]}`.

| Request | Success | Missing or malformed record |
| --- | --- | --- |
| `GET /v1/events/:event_id/attendees` | `200` with an array, possibly `[]`. | `404` with `[]` if the event is missing. |
| `GET /v1/events/:event_id/attendees/:id` | `200` with one attendance record. | `404` with `{}`; also applies when the attendee belongs to another event. |
| `POST /v1/events/:event_id/attendees` | `200` with the new attendance record. | `404` with `{}` if the event is missing. |

All authenticated users can list and read attendance. Attendee update and delete
are not supported API operations.

## Maintaining the reference

[openapi.yaml](openapi.yaml) describes the supported v1 routes, request schemas,
response fields, status codes, and Bearer authentication. Update it alongside
controller changes and this guide. Integration tests check the actual API behavior
and that documented operations resolve to implemented controller actions.

The viewer is a small HTML page using Swagger UI 5.36.0 from a CDN, pinned with
integrity hashes. It adds no Rails gems or frontend build system. The viewer
needs internet access to load its assets; the YAML specification and this guide
remain available without them. Remote schema validation is disabled. See the
[Swagger UI installation guide](https://swagger.io/docs/open-source-tools/swagger-ui/usage/installation/)
and [Bearer authentication reference](https://swagger.io/docs/specification/v3_0/authentication/bearer-authentication/).
