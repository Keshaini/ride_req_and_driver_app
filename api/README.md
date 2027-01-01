# Ride Request Mock API (APP-02)

Local mock REST API for the Ride Request and Driver Trip prototype. It uses fictional data only with no real payments, GPS or customer information.

## Requirements

- Node.js 20 or newer (tested on Node v24.4.1)
- Dependencies: `express` 5.3.0, `jsonwebtoken` 9.0.3 (see `package-lock.json`)

## Run

```bash
npm install
npm start          # http://localhost:3000
```

- Android emulator address: `http://10.0.2.2:3000`
- Physical device by cable: run `adb reverse tcp:3000 tcp:3000` and use `http://localhost:3000` in the app.
- Physical device over Wi-Fi: use your computer's LAN IP, on the same network and allow port 3000 in the firewall.
- Change the port with `PORT=4000 npm start`.

## Sample credentials

All passwords are `Passw0rd!`.

| Username | Role |
|----------|------|
| `passenger1`, `passenger2` | passenger |
| `driver1` (available), `driver2` (unavailable) | driver |
| `dispatcher1` | mock dispatcher |

## Reset the demonstration environment

```bash
npm run reset
```

This restores the seed data (`data/seed.json`) and clears all trips and faults. If the server is running the script asks it to reset itself. You can also call `POST /admin/reset`.

## Reproduce the failure cases

The examples use `curl` (macOS, Linux, Git Bash). PowerShell equivalents are given where they differ.

**Lost response after the server commits (acceptance criterion 1):**

```bash
# 1. Make the next trip creation commit, then delay its response for 15 seconds
curl -X POST localhost:3000/admin/faults -H "content-type: application/json" \
  -d '{"timeoutAfterCommit": true, "delayMs": 15000}'
# 2. The app sends POST /trips and times out after 6 s (the app timeout is below 15 s)
# 3. The app retries with the SAME clientRequestId and receives the original trip
curl localhost:3000/admin/state    # shows exactly one trip
```

PowerShell version of step 1:

```powershell
Invoke-RestMethod -Method Post -Uri http://localhost:3000/admin/faults -ContentType 'application/json' -Body '{"timeoutAfterCommit": true, "delayMs": 15000}'
```

Reset the data first, because a reset turns the fault off. The fault applies to one booking only. Check that it is on with `GET /admin/state` (`faults.timeoutAfterCommit` is `1`).

**Driver unavailable:**

```bash
curl -X POST localhost:3000/admin/drivers/u_d1/availability -H "content-type: application/json" -d '{"available": false}'
# POST /dispatch/assign now returns 409 NO_DRIVER_AVAILABLE and the trip stays REQUESTED
```

**Make a driver available:**

```bash
curl -X POST localhost:3000/admin/drivers/u_d2/availability -H "content-type: application/json" -d '{"available": true}'
```

`GET /admin/state` returns the whole service state (users, trips, assignments, status events, faults). captures the fixture-service state after each action for the test evidence.

## Run the tests

```bash
npm test
```

16 automated tests run against a temporary copy of the database. They cover:

| Acceptance criterion | Tests |
|----------------------|-------|
| 1. Double tap and retry after timeout lead to at most one trip | T03, T04, T05 |
| 2. Wrong driver and wrong role are rejected | T06, T07, T08 |
| 3. Active trip is restored from the service after a restart | T12 (server side; the app side must be shown manually) |
| 4. Cancellation is blocked after IN_PROGRESS | T10, T11 |

Other checks: fare calculation (T01), validation (T02), full trip flow (T09), no driver available (T13), privacy (T14), stale version (T15), sign-in (T16).

## Design notes

- **Server is the source of truth.** Every permission and transition check runs on the server, so the app buttons are only a convenience.
- **Idempotency:** `POST /trips` stores `(passenger, clientRequestId)` and returns the original trip on a replay.
- **Persistence:** state is written to `data/db.json` after every change and survives a server restart.
- **Versioning:** every trip has a `version`. A client can send `expectedVersion` and get `409 VERSION_CONFLICT` with the latest trip if it is stale.

## Assumptions and known limitations

- Fixture passwords are stored in plain text and the JWT secret is a demo value. This is acceptable for fictional data only. Set `JWT_SECRET` to use another value.
- `/admin/*` endpoints have no authentication and exist only for the local demo.
- The dispatcher is a mock: assignment is triggered with `POST /dispatch/assign`. If no `driverId` is given, the server picks the first driver who is available and not already on a trip. A `driverId` can be given to choose a driver.
- The JSON file store is single-process and not designed for concurrent servers.
- Distance is a number supplied by the app (simulated), not calculated from locations.