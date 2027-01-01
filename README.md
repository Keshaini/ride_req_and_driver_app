# Ride Request and Driver Trip App

A Flutter mobile prototype with passenger, driver and mock dispatcher views, backed by a local mock REST API. Built for the Neirah Tech Solution candidate assessment (APP-02).

All data is fictional. There are no real payments, no GPS and no real customer information.

## Demonstration video

Screen recording of the app on a real Android phone, including the lost-response failure scenario

Link : "https://drive.google.com/file/d/1ZsfbzzTd_ANk42EYgsKtnxkwBnMzgO48/view?usp=sharing"

## What it does

- **Passenger:** Signs in, enters pickup and drop-off labels and a simulated distance, they see a fare estimate, reviews every value and then confirms
- **Safe booking:** A client request ID is created and saved on the phone before sending. Repeated taps are ignored while a request is pending and a retry after a lost response reuses the same ID, so only one trip is ever created
- **Trip status:** Requested, Assigned, In progress, Completed and Cancelled with a reference, a timeline and the assigned driver. The screen polls the server. A clear message is shown when no driver is available
- **Cancel rules:** A passenger can cancel before the driver starts but not after the trip status goes to "In progress". The server enforces this
- **Driver mode:** A driver sees only their assigned trips and can start, complete only their own trip. The server checks the assignment and the allowed change
- **Restart and history:** The active trip is loaded from the server after an app restart and completed and cancelled trips are shown as history.
- **Mock dispatcher (demo only):** sign in as `dispatcher1` to assign drivers inside the app.

## Repository structure

| Folder | Contents |
|--------|----------|
| `api/` | Node.js and Express mock API, seed data, automated tests, API contract (`api/docs/API.md`) |
| `mobile/` | Flutter app |
| `docs/` | State-flow diagram, architecture and cache strategy, test evidence, demo script |
| `evidence/` | Screenshots of the app, the fixture-service state and the demo video link |

## Versions

| Tool | Version |
|------|---------|
| Flutter | 3.47.5 (stable) |
| Dart | 3.13.4 |
| Node.js | v24.4.1 |
| Express | 5.3.0 |
| jsonwebtoken | 9.0.3 |
| Flutter packages | `mobile/pubspec.yaml` (http, provider, shared_preferences, uuid) |

Tested on: Redmi 25062RN2DA, a real phone, Android 15 (API 35), with Flutter 3.47.5, Dart 3.13.4 and Node v24.4.1 on Windows 11.

## Setup

### 1. Start the mock API

```bash
cd api
npm install
npm start
```

The API listens on `http://localhost:3000`.
On the first start it creates its data file (api/data/db.json) from api/data/seed.json

### 2. Run the app

```bash
cd mobile
flutter pub get
flutter run
```

- **Android emulator:** the app reaches the API at `http://10.0.2.2:3000` (the default).
- **Real phone with USB debugging:**
  ```bash
  adb reverse tcp:3000 tcp:3000
  flutter run --dart-define=API_BASE_URL=http://localhost:3000
  ```
- adb reverse link works only while the cable is connected. Run it again after you reconnect the phone 

- **Real phone over Wi-Fi:** use the computer's address, for example `--dart-define=API_BASE_URL=http://192.168.1.10:3000`. The phone and the computer must be on the same network and the firewall must allow Node.js.

### 3. Build the APK

```bash
cd mobile
flutter build apk --dart-define=API_BASE_URL=http://<computer-address>:3000
```

The file is created at `mobile/build/app/outputs/flutter-apk/app-release.apk`. For an emulator, build without the `--dart-define` option.

Local HTTP is allowed on Android (`usesCleartextTraffic`).

## Sample credentials

All passwords are `Passw0rd!`.

| Username | Role | Notes |
|----------|------|-------|
| `passenger1`, `passenger2` | Passenger | |
| `driver1` | Driver | Available |
| `driver2` | Driver | Unavailable by default |
| `dispatcher1` | Mock dispatcher | Assigns drivers |

## Fare rule (fictional)

`fare = 100 + 20 x simulated km`. A fixed 5 km trip costs 200 units.

## Seed data and reset

Seed data is in `api/data/seed.json`. To reset the demonstration environment:

```bash
cd api
npm run reset
```

This also clears all trips and fault settings.

## Reproducing the failure cases

Full commands are in `api/README.md`. In short:

- **Lost response after the server commits:** `POST /admin/faults` with `{"timeoutAfterCommit": true, "delayMs": 15000}`, then confirm a booking in the app. After about 6 seconds the app shows the retry message. Tap Retry, and `GET /admin/state` shows exactly one trip.
- **Driver unavailable:** `POST /admin/drivers/u_d1/availability` with `{"available": false}`, then assign from the dispatcher screen.
- **Evidence:** `GET /admin/state` shows the whole service state.

## Tests

```bash
cd api && npm test           
cd mobile && flutter test     
```

The results for every acceptance criterion are in [docs/test-evidence.md] - (docs/test-evidence.md)

## Documentation

- State flow and navigation
- Architecture, state and cache strategy
- Mock API contract
- Test evidence
- Demo script

## Assumptions

- The server is the source of truth. Every permission and status check runs on the server and the app only shows the result.
- A passenger may have more than one active trip. The home screen shows the latest one.
- The mock dispatcher assigns drivers on request. There is no automatic assignment.
- Distance is entered as a simulated number. It is not calculated from locations.

## Known limitations

- Fixture passwords are stored in plain text and the JWT secret is a demo value. This is acceptable only for fictional data.
- The session token is stored with `shared_preferences`, which is not encrypted. A real app would use secure storage.
- The `/admin/*` endpoints have no authentication and exist only for the local demo.
- The JSON-file store is single-process.
- Updates use polling (3 to 5 seconds), not push events.
- Widget and integration tests of the screens are not included. The screens were checked by hand on device.
- The phone reaches the API through adb reverse (cable) or the computer's Wi-Fi address, so the computer must be running the API during use

## AI and tool assistance

 Structure of the mock API of this project were written with the help of Claude (an AI assistant by Anthropic). I developed the Flutter app, the tests and the documents. I reviewed the code, ran the tests, tested the app on a real android phone and can explain, change any part of it.