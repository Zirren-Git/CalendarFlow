# GTC proxy

A small Dart service that exposes the GTC class list and class schedules as JSON, and the Skola24 class list and timetables as JSON. It uses the shared `flow_gtc` and `flow_skola24` packages for upstream fetching, parsing, and validation, adds validation and timeouts at the HTTP boundary, and keeps a short in-memory cache.

The proxy never accepts an upstream URL. The only client-controlled upstream identifiers are a GTC class code, a Skola24 class guid, and a Skola24 personal ID. The GTC class code must satisfy `isValidGtcClassCode` from the shared `flow_gtc` package.

## Build and run

From `Flow/proxy`:

```sh
dart pub get
dart run bin/server.dart
```

The server listens on `0.0.0.0:8080` by default. For a production executable:

```sh
dart compile exe bin/server.dart -o gtc-proxy
./gtc-proxy
```

Run the checks with:

```sh
dart format --output=none --set-exit-if-changed .
dart analyze
dart test
```

## Configuration

| Variable | Default | Purpose |
| --- | --- | --- |
| `HOST` | `0.0.0.0` | Listen address. |
| `PORT` | `8080` | Listen port. |
| `ALLOWED_ORIGINS` | empty | Comma-separated exact browser origins, for example `https://app.example.com,https://admin.example.com`. `*` is accepted as an explicit opt-in. |
| `CACHE_TTL_SECONDS` | `300` | Fresh cache lifetime. |
| `CACHE_STALE_TTL_SECONDS` | `3600` | Maximum age of data that may be served when refresh fails. |
| `CACHE_STALE_RETRY_DELAY_SECONDS` | `30` | Minimum delay before retrying an upstream refresh after stale data is served. |
| `MAX_CACHE_ENTRIES` | `500` | Maximum number of cached class/schedule responses. |
| `MAX_CONCURRENT_REQUESTS` | `20` | Maximum simultaneous API requests handled by this process. |
| `RATE_LIMIT_PER_MINUTE` | `120` | Per-IP request limit over a sliding one-minute window. |
| `MAX_RATE_LIMIT_CLIENTS` | `10000` | Maximum number of client-IP buckets retained in memory. |
| `UPSTREAM_TIMEOUT_SECONDS` | `20` | Timeout for each upstream GTC request. |
| `SKOLA24_HOST` | `goteborgstekniskacollege.skola24.se` | Skola24 host whose schedules the proxy serves. |
| `SKOLA24_SCHOOL_NAME` | `Göteborgs Tekniska College` | Skola24 display name of the school. |
| `TRUST_PROXY_HEADERS` | `false` | Trust `X-Real-IP` and `X-Forwarded-For` for the rate-limit client IP. Requires at least one exact address in `TRUSTED_PROXY_ADDRESSES`. |
| `TRUSTED_PROXY_ADDRESSES` | empty | Comma-separated exact socket addresses of reverse proxies allowed to supply client-IP headers. |

Invalid numeric or boolean configuration fails at startup. `CACHE_STALE_TTL_SECONDS` must be at least `CACHE_TTL_SECONDS`.

With no `ALLOWED_ORIGINS` value, the proxy only grants CORS access to an origin matching its own scheme and authority. This is the safe default for same-origin deployment. Configured origins are matched exactly and must not include a path, query string, or fragment. The proxy never sends `Access-Control-Allow-Credentials`, including when `*` is explicitly selected.

By default, rate limiting uses the socket peer address and ignores `X-Real-IP` and `X-Forwarded-For`. Set `TRUST_PROXY_HEADERS=true` only when the proxy is reachable exclusively through trusted reverse proxies that overwrite those headers with the client address, and list their exact socket addresses in `TRUSTED_PROXY_ADDRESSES`. Headers from any other peer are ignored. In that mode, a valid `X-Real-IP` is preferred, followed by the first valid address in `X-Forwarded-For`; malformed or missing values fall back to the socket peer address.

The included Compose topology gives nginx the fixed address `172.29.240.2`, gives the proxy `172.29.240.3`, and trusts only nginx's address. The nginx configuration replaces both forwarded headers with `$remote_addr`, preventing clients from spoofing a different rate-limit bucket. Do not publish `gtc-proxy` directly or reuse this setting for an untrusted proxy chain.

## Docker

The image must be built with the `Flow` repository root as the context and `proxy/Dockerfile` as the Dockerfile. The context includes `proxy` and the path dependencies at `packages/gtc` and `packages/skola24`:

```sh
cd Flow
docker build --file proxy/Dockerfile --tag flow-gtc-proxy .
docker run --rm -p 8080:8080 \
  -e ALLOWED_ORIGINS=https://app.example.com \
  flow-gtc-proxy
```

To build the same proxy service through Compose, run this from `Flow`:

```sh
docker compose build gtc-proxy
```

The build stage compiles a native executable. The runtime stage contains only the executable and the minimal runtime libraries, and runs as the non-root user `proxy` (UID/GID `10001`). The runtime image does not depend on `wget`: its health check uses the compiled server's `--health-check` mode, which requests `http://127.0.0.1:8080/health` and exits nonzero when the server is unavailable or unhealthy.

## HTTP contract

All API responses use `application/json; charset=utf-8`.

### `GET /api/gtc/classes`

Returns the available GTC classes:

```json
{
  "classes": [
    {
      "code": "A123",
      "displayName": "Kurs A"
    }
  ]
}
```

### `GET /api/gtc/schedules/{class}`

Returns one class schedule. `{class}` must satisfy the canonical GTC class-code contract: 1–32 Unicode letters or numbers and no other characters.

```json
{
  "classCode": "A123",
  "items": [
    {
      "date": "2026-11-24T00:00:00.000",
      "activity": {
        "id": "activity-1",
        "title": "Prov",
        "type": "exam",
        "typeLabel": "Prov",
        "teacher": "Ada",
        "registrationTimestamp": null,
        "categories": ["Prov"],
        "combinedTypes": []
      }
    }
  ]
}
```

`type` is the stable `GtcActivityType` name. `typeLabel` is its Swedish display label. `categories` contains the primary label followed by any combined activity labels.

### `GET /api/skola24/classes`

Returns the classes offered by the configured Skola24 school:

```json
{
  "classes": [
    {
      "groupGuid": "ZTA1ZWE2YzYtMDI2YS1mNGMzLWFhZDEtODIwNjFjMjQ2OTZh",
      "groupName": "T1cs"
    }
  ]
}
```

### `GET /api/skola24/schedules/{groupGuid}`

Returns one week of a class timetable. The `week` and `year` query parameters are required and must be a valid ISO week number and a four-digit year.

```sh
curl "http://localhost:8080/api/skola24/schedules/ZTA1ZWE2YzYt...?week=48&year=2026"
```

```json
{
  "lessons": [
    {
      "guidId": "a1b2c3",
      "texts": ["Programmering 1", "SJK", "T13"],
      "name": "Programmering 1",
      "teacher": "SJK",
      "location": "T13",
      "dayOfWeekNumber": 1,
      "start": "2026-11-23T08:10:00.000",
      "end": "2026-11-23T11:30:00.000",
      "blockName": ""
    }
  ],
  "lastPublished": null,
  "validationMessages": []
}
```

### `GET /api/skola24/persons/{id}`

Returns one week of a person's timetable. The `week` and `year` query parameters are required, exactly as for the class route.

```sh
curl "http://localhost:8080/api/skola24/persons/T1cs?week=48&year=2026"
```

The response envelope is identical to the class route. The personal ID is encrypted into the upstream signature by the proxy, so the browser never learns the upstream selection format.

### `GET /health`

A liveness check that does not contact GTC:

```json
{
  "status": "ok",
  "service": "flow-gtc-proxy",
  "uptimeSeconds": 42
}
```

### CORS preflight

`OPTIONS` is supported for API routes and returns `204` with the allowed method and request-header metadata. As with normal CORS handling, the browser enforces the `Access-Control-Allow-Origin` header.

## Errors and resilience

Errors use a stable envelope and never include raw upstream HTML:

```json
{
  "error": {
    "code": "invalid_class_code",
    "message": "Class codes must contain 1 to 32 Unicode letters or numbers."
  }
}
```

| Status | Typical code | Meaning |
| --- | --- | --- |
| `400` | `invalid_class_code`, `invalid_week` | The class code or the ISO week failed validation. |
| `404` | `class_not_found`, `selection_not_found`, `not_found` | The class, selection, or route does not exist. |
| `429` | `rate_limit_exceeded` | The per-IP limit was reached. |
| `502` | `upstream_error`, `invalid_upstream_response` | GTC or Skola24 failed or returned unusable data. |
| `503` | `upstream_timeout`, `service_busy` | The upstream timed out or this process is at its concurrency limit. |

Successful API responses include `Age`, `X-Cache-Age`, and `X-Cache` (`MISS`, `HIT`, or `STALE`) headers. A fresh entry is returned for five minutes by default. Once expired, the proxy tries to refresh it. If the refresh fails and the entry is still inside the stale window, the cached response is returned with `X-Cache: STALE` and an HTTP `Warning: 110` header.

CORS and rate-limit headers are included on API responses so browser clients and operators can diagnose rejected requests.
