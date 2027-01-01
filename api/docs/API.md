# Mock API contract

Base URL: `http://localhost:3000` (Android emulator: `http://10.0.2.2:3000`).
All bodies are JSON. All data is fictional.

Authenticated endpoints need the header `Authorization: Bearer <token>` (token from `POST /auth/login`).

## Status model

`REQUESTED` -> `ASSIGNED` -> `IN_PROGRESS` -> `COMPLETED`
`REQUESTED` or `ASSIGNED` -> `CANCELLED` (passenger only, before the driver starts)

| Change | Who | Allowed from |
|--------|-----|--------------|
| Assign (dispatcher) | dispatcher | REQUESTED |
| IN_PROGRESS | the assigned driver only | ASSIGNED |
| COMPLETED | the assigned driver only | IN_PROGRESS |
| CANCELLED | the passenger who owns the trip | REQUESTED, ASSIGNED |

Fare rule (fictional): `100 + 20 x distanceKm` (5 km = 200 units).

## Endpoints

| Method and path | Role | Purpose |
|-----------------|------|---------|
| `POST /auth/login` | any | Body `{username, password}`. Returns `{token, user}` |
| `POST /trips` | passenger | Create a trip. Idempotent on `clientRequestId` |
| `GET /trips/{id}` | owner, assigned driver, dispatcher | One trip with timeline |
| `GET /me/active-trip` | any signed-in user | Returns `{trip}` or `{trip: null}` |
| `GET /me/trips?scope=history\|active` | any signed-in user | List own trips (drivers: assigned trips) |
| `PATCH /trips/{id}/status` | passenger or driver | Body `{status, expectedVersion?}` |
| `POST /dispatch/assign` | dispatcher | Body `{tripId, driverId?}`. Without `driverId` it picks a free available driver |
| `POST /admin/reset` | demo | Restore seed data |
| `POST /admin/faults` | demo | Body `{timeoutAfterCommit: true\|false\|n, delayMs}` |
| `POST /admin/drivers/{id}/availability` | demo | Body `{available: true\|false}` |
| `GET /admin/state` | demo | Whole service state, for evidence |
| `GET /health` | none | Liveness check |

### POST /trips

Request:

```json
{
  "clientRequestId": "6f1c0c1e-...-uuid",
  "pickupLabel": "Fort Station",
  "dropoffLabel": "Galle Face Green",
  "distanceKm": 5
}
```

- `201` the trip was created.
- `200` plus header `Idempotent-Replayed: true`: the same `clientRequestId` was already used, so the original trip is returned and nothing new is created.
- `409 IDEMPOTENCY_MISMATCH`: same ID but different details.
- `400 VALIDATION_ERROR`: includes `fieldErrors` for each bad field.

### Trip object

```json
{
  "id": "uuid",
  "reference": "TRP-0001",
  "clientRequestId": "uuid",
  "passengerId": "u_p1",
  "pickupLabel": "Fort Station",
  "dropoffLabel": "Galle Face Green",
  "distanceKm": 5,
  "fareEstimate": 200,
  "status": "ASSIGNED",
  "dispatchNote": null,
  "version": 2,
  "createdAt": "ISO time",
  "updatedAt": "ISO time",
  "driver": { "id": "u_d1", "name": "Driver Ruwan" },
  "timeline": [
    { "id": "uuid", "tripId": "uuid", "fromStatus": null, "toStatus": "REQUESTED", "actorId": "u_p1", "actorRole": "passenger", "note": "Trip requested", "at": "ISO time" }
  ]
}
```

## Error format

```json
{ "error": { "code": "CANCEL_NOT_ALLOWED", "message": "A trip cannot be cancelled once it is in progress." }, "trip": { } }
```

`trip` is included on conflict errors so the app can refresh the real status.

| HTTP | Code | Meaning |
|------|------|---------|
| 400 | `VALIDATION_ERROR` | Bad or empty input |
| 400 | `INVALID_STATUS`, `STATUS_NOT_SETTABLE`, `INVALID_JSON` | Bad request |
| 401 | `UNAUTHENTICATED`, `INVALID_CREDENTIALS` | Not signed in or wrong credentials |
| 403 | `ROLE_FORBIDDEN` | The role may not do this (for example passenger starting a trip) |
| 403 | `NOT_ASSIGNED_DRIVER` | The driver is not assigned to this trip |
| 403 | `NOT_TRIP_OWNER`, `NOT_TRIP_PARTICIPANT` | Someone else's trip |
| 404 | `TRIP_NOT_FOUND`, `DRIVER_NOT_FOUND` | Missing item |
| 409 | `CANCEL_NOT_ALLOWED` | Cancel after IN_PROGRESS (or after completion) |
| 409 | `INVALID_TRANSITION` | Status change not allowed from the current status |
| 409 | `VERSION_CONFLICT` | `expectedVersion` is old |
| 409 | `NO_DRIVER_AVAILABLE`, `DRIVER_UNAVAILABLE` | Dispatcher could not assign |
| 409 | `IDEMPOTENCY_MISMATCH` | Request ID reused with different details |

## Fixture users (all passwords: `Passw0rd!`)

| Username | Role | Notes |
|----------|------|-------|
| `passenger1` | passenger | Nimali Perera |
| `passenger2` | passenger | Kasun Silva |
| `driver1` | driver | available |
| `driver2` | driver | unavailable by default |
| `dispatcher1` | dispatcher | mock dispatcher |
