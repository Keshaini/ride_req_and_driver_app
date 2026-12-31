# Architecture, state and cache strategy

## Layers (Flutter app, `mobile/lib`)

| Folder | Role |
|---|---|
| `core/` | API client (token, 6 second timeout, error mapping), error type, configuration, fare and format helpers |
| `models/` | `Trip`, `TripStatus`, `StatusEvent`, `AppUser`, `TripDraft`, `PendingRequest` |
| `services/` | `AuthService`, `TripService` (one method per endpoint), `LocalStore` (on-device storage) |
| `state/` | `AuthState`, `BookingState`, `TripTracker`, `TripListState` |
| `screens/` | Login, request, review, trip status, history, driver, dispatcher demo |
| `widgets/` | Status chip, timeline, trip card, trip list, error banner |

State management is `provider` with `ChangeNotifier`. Each state class has one job:

- `AuthState`: who is signed in, and restoring the session after a restart.
- `BookingState`: the safe confirm and retry logic and the saved pending request.
- `TripTracker`: follows one trip for the passenger, polls it and sends cancel.
- `TripListState`: a self-refreshing list used by the driver, dispatcher and history screens, and the runner for actions on one trip.

## Mock API (`api/`)

Express with a JSON file (`api/data/db.json`) that is written after every change. The data model is `User`, `Trip`, `DriverAssignment` and `StatusEvent`, with the request ID, pickup and drop-off labels, estimate, actor, timestamps and a version number. The contract is in `api/docs/API.md`.

## Source of truth

The server is the source of truth for trips and for every permission decision. The app never decides on its own whether an action is allowed. When the server refuses an action, the error carries the real trip, and the screen shows the server's message and the real status.

## What is cached on the phone

Only two things are stored, with `shared_preferences`:

1. **The session** (token and user), so the app opens signed in after a restart.
2. **The pending booking request** (request ID and details, one per user), so a retry after a lost response reuses the same ID.

Trips are **not** cached. After a restart the app asks the server (`GET /me/active-trip`, `GET /me/trips`). The saved request is removed as soon as the outcome is known.

## Timing

| Item | Value |
|---|---|
| Request timeout | 6 seconds. After that the outcome is "unknown" |
| Passenger trip screen refresh | every 3 seconds while the trip is active |
| Driver and dispatcher list refresh | every 4 seconds |
| Passenger active-trip card refresh | every 5 seconds |

A late older answer is ignored: a refresh is accepted only if its version is not lower than the one on screen.

## Error handling

| Situation | What the app does |
|---|---|
| Empty or invalid input | Field messages in the form; the server validates again and returns field errors |
| Timeout, lost connection, server error on booking | Keep the request ID, show a clear message and a Retry button |
| 401 | Sign out and show the login screen |
| 403 (wrong role or not the assigned driver) | Show the server's message and reload the real status |
| 409 (conflict or cancel after "In progress") | Show the server's message and replace the trip with the real one |
| Refresh fails | Keep the last known data and show a notice |

## Privacy and security (prototype level)

- Fictional data only. 
No GPS and no payments.