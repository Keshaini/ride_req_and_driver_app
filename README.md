# Ride Request and Driver Trip App

A Flutter mobile prototype for passenger ride booking and driver trip handling with a local mock REST API. Built for the Neirah Tech Solution(APP-02). All data is fictional. There are no real payments or GPS.

## Features
- Passenger sign-in, trip request with pickup and drop-off labels, simulated distance, fare estimate and a review step before confirming
- Trip statuses: Requested, Assigned, In progress, Completed, Cancelled, with a reference, timeline and the assigned driver
- Driver mode: The assigned trips, start and complete only your own trip
- Safe retries: a client request ID prevents duplicate bookings after double taps or lost responses
- Active trip restored from the server after an app restart, plus trip history

## Project structure
- `api/` Node.js and Express mock API (`api/README.md` and `api/docs/API.md`)
- `mobile/` Flutter app
- `docs/` state flow, architecture and test evidence
- `evidence/` screenshots and the demo video link

## Tech stack and versions
- Flutter [version], Dart [version]
- Node.js [version], Express 5.3.0
- State management: Provider
- Local storage: shared_preferences

## Setup
1. Start the API:
   ```bash
   cd api
   npm install
   npm start
   ```
2. Run the app on an Android emulator:
   ```bash
   cd mobile
   flutter pub get
   flutter run
   ```
   The emulator reaches the API at `http://10.0.2.2:3000`.
3. Reset the demo data at any time with `npm run reset` inside `api/`.

## Sample credentials (password for all: `Passw0rd!`)
| Username | Role |
|---|---|
| passenger1, passenger2 | Passenger |
| driver1 (available), driver2 (unavailable) | Driver |
| dispatcher1 | Mock dispatcher |

## Fare rule (fictional)
Fare = 100 + 20 x simulated km (5 km = 200 units).

## Running the tests
- API: `cd api && npm test`
- App: `cd mobile && flutter test`

## Demonstration and evidence
- Demo video (3-5 minutes): [link]
- Test evidence table: `docs/test-evidence.md`
- State-flow diagram: `docs/state-flow.md`
- APK: [how to build: `flutter build apk`, or link]

## Design summary
TODO: short description of the state and cache strategy.

## Assumptions
- The server is the source of truth, and all permission checks run on the server.
- A mock dispatcher assigns drivers through `POST /dispatch/assign`.
- Cleartext HTTP is enabled on Android for the local demo only.

## Known limitations and unfinished items
TODO: list anything incomplete or failing, honestly.

## AI and tool assistance
TODO: state which parts were written with AI assistance (for example, the mock API structure) and that all code was reviewed and understood by me.