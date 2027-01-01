# Test evidence

## How to run the automated tests

```bash
cd api && npm test            # 16 API tests (node:test)
cd mobile && flutter test     # 14 Flutter tests
```

Saved output: [API tests](../evidence/API-tests-npm.txt) (16 of 16 passed) and [Flutter tests](../evidence/Flutter-tests.txt) (14 of 14 passed).

Environment: Windows 11, Node v24.4.1, Flutter 3.47.5, Dart 3.13.4.

Manual tests were run on: **a real Xiaomi/Redmi phone (model 25062RN2DA), Android 15 (API 35)**.
Fixture data was reset with `npm run reset` at the start of the manual test session. The service state can be read at any time with `GET /admin/state`.

## Summary

| Group | Tests | Result |
|---|---|---|
| API automated tests (`api/test/api.test.js`) | 16 (T01 to T16) | 16 passed, 0 failed |
| Flutter automated tests (`mobile/test/`) | 14 | 14 passed, 0 failed |
| Manual tests on the phone | 9 (MAN-01 to MAN-09) | 5 passed with screenshots (MAN-01, 06, 07, 08, 09), 4 not captured as screenshots and covered by automated tests (MAN-02, 03, 04, 05). None failed |

Acceptance criteria: AC1 (double tap and retry), AC2 (wrong driver and wrong role), AC3 (restart recovery) and AC4 (cancel blocked after In progress) each have automated tests and at least one manual test below.

## Acceptance criteria

### AC1. Double tap and retry after a timeout lead to at most one trip

| Test ID | Type | Preconditions | Action / input | Expected result | Actual result | Pass / fail |
|---|---|---|---|---|---|---|
| API-T03 | Automated | Reset data, passenger1 signed in | Send `POST /trips` twice at the same time with the same request ID | Same trip returned, one trip in the service | T03 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| API-T04 | Automated | Fault `timeoutAfterCommit` on | Send `POST /trips`, client gives up after 200 ms, retry with the same ID | Trip committed once, retry returns the original trip, one trip in the service | T04 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| API-T05 | Automated | One trip created with an ID | Reuse the ID with a different distance | 409 `IDEMPOTENCY_MISMATCH`, still one trip | T05 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| APP-U1 | Automated (Flutter) | Mock client | Call confirm twice without waiting | Only one request is sent | `double tap on confirm sends only one request` passed | Pass |
| APP-U2 | Automated (Flutter) | Mock client loses the first response | Confirm, then Retry | Both requests carry the same ID, saved request cleared after success | `lost response: retry uses the same request ID and creates one trip` passed | Pass |
| MAN-01 | Manual | Reset data, fault `{"timeoutAfterCommit": true, "delayMs": 15000}`, passenger1 signed in | Book a 5 km trip, wait for the retry message, tap Retry | Retry message shown, then the trip screen with fare 200, `GET /admin/state` shows exactly one trip | Retry message shown after the timeout ("The server took too long to respond... Retrying is safe"), with Retry and Discard buttons ([MAN-01-app.png](../evidence/MAN-01-app.png)). The exactly-one-trip check was not saved as a state file. It is proved by API-T04 and APP-U2. | Pass (retry screen shown) |
| MAN-02 | Manual | Reset data, passenger1 signed in | Double tap Confirm quickly | One trip is created | Not captured as a screenshot. The double-tap rule is proved by API-T03 and APP-U1. | Not captured (covered by automated tests) |

### AC2. Wrong driver and wrong role are rejected

| Test ID | Type | Preconditions | Action / input | Expected result | Actual result | Pass / fail |
|---|---|---|---|---|---|---|
| API-T06 | Automated | A requested, unassigned trip | driver1 sends IN_PROGRESS | 403 `NOT_ASSIGNED_DRIVER`, trip stays REQUESTED | T06 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| API-T07 | Automated | Trip assigned to driver1, driver2 available | driver2 sends IN_PROGRESS | 403 `NOT_ASSIGNED_DRIVER` | T07 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| API-T08 | Automated | Trip assigned | passenger1 sends IN_PROGRESS and COMPLETED | 403 `ROLE_FORBIDDEN`, trip stays ASSIGNED | T08 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| API-T14 | Automated | passenger1 has a trip | passenger2 reads it | 403 | T14 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| MAN-03 | Manual | Trip assigned to driver1 | Use PowerShell to send IN_PROGRESS as driver2 | 403 and the app state does not change | Not captured as a screenshot. The 403 rules are proved by API-T06, API-T07 and API-T08. | Not captured (covered by automated tests) |

### AC3. Killing and reopening the app restores the active trip from the service

| Test ID | Type | Preconditions | Action / input | Expected result | Actual result | Pass / fail |
|---|---|---|---|---|---|---|
| API-T12 | Automated | Assigned trip | Start a second server on the same data file, read `/me/active-trip` | Same trip, status ASSIGNED | T12 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| APP-U3 | Automated (Flutter) | Unconfirmed request saved | Create a new `BookingState` (simulated restart) | Pending request is loaded with the same ID | `pending request survives an app restart` passed | Pass |
| APP-U4 | Automated (Flutter) | Mock client | Call `activeTrip()` | Trip returned from the server, or null when none | `after a restart the active trip comes from the server` and `no active trip gives null` passed | Pass |
| MAN-04 | Manual | Assigned trip for passenger1 | Close the app completely and open it again | App signs in, opens the trip screen, shows "Assigned" and the driver | Not captured as a screenshot. Restart recovery is proved by API-T12, APP-U3 and APP-U4. | Not captured (covered by automated tests) |
| MAN-05 | Manual | Fault on, booking times out and the app is closed at the retry message | Open the app again | "Review and retry" is shown, Retry returns the same trip, one trip in the service | Not captured as a screenshot. The saved request after a restart is proved by APP-U3, and the retry with the same ID by API-T04 and APP-U2. | Not captured (covered by automated tests) |

### AC4. Cancellation is blocked after IN_PROGRESS and shown consistently

| Test ID | Type | Preconditions | Action / input | Expected result | Actual result | Pass / fail |
|---|---|---|---|---|---|---|
| API-T10 | Automated | Trip IN_PROGRESS | passenger1 sends CANCELLED | 409 `CANCEL_NOT_ALLOWED`, status stays IN_PROGRESS | T10 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| API-T11 | Automated | Trip ASSIGNED | passenger1 cancels | 200, status CANCELLED | T11 passed (see [API-tests-npm.txt](../evidence/API-tests-npm.txt)) | Pass |
| APP-U5 | Automated (Flutter) | Mock client refuses with 409 | Cancel from a screen that still shows ASSIGNED | Status becomes IN_PROGRESS and the message is shown | `cancel after IN_PROGRESS is refused and the real status is shown` passed | Pass |
| MAN-06 | Manual | Trip ASSIGNED, cancel dialog open | Start the trip as driver1 in PowerShell, then confirm the cancel | Message "cannot be cancelled once it is in progress", status shown as "In progress", Cancel button gone | After the driver started TRP-0006, the passenger screen shows "In progress", the notice "Your trip is in progress. It can no longer be cancelled." and no Cancel button ([MAN-06-app.png](../evidence/MAN-06-app.png)). The cancel dialog before the start is in [MAN-06-step1-dialog.png](../evidence/MAN-06-step1-dialog.png). The server refusal is proved by API-T10 and APP-U5. | Pass |

## Main passenger flow (screenshots)

| Step | Screenshot |
|---|---|
| 1. Request a trip: pickup, drop-off, simulated distance, fare estimate (200 units for 5 km) | [FLOW-01-request.png](../evidence/FLOW-01-request.png) |
| 2. Review every value before confirming (20 km gives 500 units) | [FLOW-02-review.png](../evidence/FLOW-02-review.png) |
| 3. Trip status: reference, status, driver, timeline, Cancel | [FLOW-03-trip-status.png](../evidence/FLOW-03-trip-status.png) |
| 4. Active trip shown on the request screen | [FLOW-04-active-trip.png](../evidence/FLOW-04-active-trip.png) |
| 5. Mock dispatcher with Assign a driver | [FLOW-05-dispatcher.png](../evidence/FLOW-05-dispatcher.png) |
| 6. Trip history with completed and cancelled trips | [FLOW-06-history.png](../evidence/FLOW-06-history.png) |

## Other checks

| Test ID | Type | What is checked | Result |
|---------|------|-----------------|--------|
| API-T01 | Automated | 5 km trip costs 200 units | Pass |
| API-T02 | Automated | Empty pickup and bad distance rejected with field errors | Pass |
| API-T09 | Automated | Full flow: request, assign, start, complete, history | Pass |
| API-T13 | Automated | No driver available: trip stays REQUESTED with a clear note | Pass |
| API-T15 | Automated | Old version refused with the latest trip returned | Pass |
| API-T16 | Automated | Wrong password and missing token rejected | Pass |
| MAN-07 | Manual | No driver available is shown to the passenger within 3 seconds (driver1 busy on another trip or unavailable, driver2 unavailable, then assign) | Pass. The dispatcher screen shows "No driver is available right now. Please wait or try again." on the waiting trip ([MAN-07-dispatcher.png](../evidence/MAN-07-dispatcher.png)), and the timeline of TRP-0006 records "No driver available" before it was assigned ([MAN-06-app.png](../evidence/MAN-06-app.png)). The cause was that driver1 was busy and driver2 unavailable. |
| MAN-08 | Manual | Driver signs in, sees only own trips, starts and completes a trip | Pass. The driver list shows only the driver's own trips ([MAN-08-driver-list.png](../evidence/MAN-08-driver-list.png)). The timeline of TRP-0006 shows "In progress - driver" ([MAN-06-app.png](../evidence/MAN-06-app.png)), and completed trips are listed in the history ([FLOW-06-history.png](../evidence/FLOW-06-history.png)). |
| MAN-09 | Manual | Empty input in the booking form shows messages | Pass for the distance field: "Distance must be more than 0" is shown and no request is sent ([MAN-09-app.png](../evidence/MAN-09-app.png)). Empty pickup and drop-off are validated on the server (API-T02). |

## Manual-only checks

The on-screen messages and the layout cannot be checked by the automated tests. They were checked by hand on the device named above. Screenshots are in `evidence/` where they were captured, and each row above says which ones have no screenshot.

## Evidence files

Screenshots from the phone are stored in `evidence/`, named with the test ID (for example `MAN-01-app.jpeg`) or with `FLOW-` for the main passenger flow. The saved output of the automated tests is in the same folder.

## Failed or unfinished tests

No test failed. These manual checks were not saved as screenshots, so their evidence is the automated tests named in each row: MAN-02, MAN-03, MAN-04 and MAN-05. The one-trip state check in MAN-01 and the empty pickup and drop-off messages in MAN-09 were also not saved as separate screenshots.