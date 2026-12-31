# Test evidence

## How to run the automated tests

```bash
cd api && npm test            # 16 API tests (node:test)
cd mobile && flutter test     # Flutter unit tests
```

Manual tests were run on: **[device, for example Pixel 8 emulator API 35 / Samsung A52 Android 14]**.
Fixture data was reset with `npm run reset` before each manual test. The fixture-service state was captured with `GET /admin/state`.

## Acceptance criteria

### AC1. Double tap and retry after a timeout lead to at most one trip

| Test ID | Type | Preconditions | Action / input | Expected result | Actual result | Pass / fail |
|---|---|---|---|---|---|---|
| API-T03 | Automated | Reset data, passenger1 signed in | Send `POST /trips` twice at the same time with the same request ID | Same trip returned, one trip in the service | 16 of 16 API tests passed | Pass |
| API-T04 | Automated | Fault `timeoutAfterCommit` on | Send `POST /trips`, client gives up after 200 ms, retry with the same ID | Trip committed once, retry returns the original trip, one trip in the service | 16 of 16 API tests passed | Pass |
| API-T05 | Automated | One trip created with an ID | Reuse the ID with a different distance | 409 `IDEMPOTENCY_MISMATCH`, still one trip | 16 of 16 API tests passed | Pass |
| APP-U1 | Automated (Flutter) | Mock client | Call confirm twice without waiting | Only one request is sent | [paste result of `flutter test`] | [Pass / fail] |
| APP-U2 | Automated (Flutter) | Mock client loses the first response | Confirm, then Retry | Both requests carry the same ID, saved request cleared after success | [paste result] | [Pass / fail] |
| MAN-01 | Manual | Reset data, fault `{"timeoutAfterCommit": true, "delayMs": 15000}`, passenger1 signed in | Book a 5 km trip, wait for the retry message, tap Retry | Retry message shown, then the trip screen with fare 200, `GET /admin/state` shows exactly one trip | [fill in] | [Pass / fail] |
| MAN-02 | Manual | Reset data, passenger1 signed in | Double tap Confirm quickly | One trip is created | [fill in] | [Pass / fail] |

### AC2. Wrong driver and wrong role are rejected

| Test ID | Type | Preconditions | Action / input | Expected result | Actual result | Pass / fail |
|---|---|---|---|---|---|---|
| API-T06 | Automated | A requested, unassigned trip | driver1 sends IN_PROGRESS | 403 `NOT_ASSIGNED_DRIVER`, trip stays REQUESTED | 16 of 16 API tests passed | Pass |
| API-T07 | Automated | Trip assigned to driver1, driver2 available | driver2 sends IN_PROGRESS | 403 `NOT_ASSIGNED_DRIVER` | 16 of 16 API tests passed | Pass |
| API-T08 | Automated | Trip assigned | passenger1 sends IN_PROGRESS and COMPLETED | 403 `ROLE_FORBIDDEN`, trip stays ASSIGNED | 16 of 16 API tests passed | Pass |
| API-T14 | Automated | passenger1 has a trip | passenger2 reads it | 403 | 16 of 16 API tests passed | Pass |
| MAN-03 | Manual | Trip assigned to driver1 | Use PowerShell to send IN_PROGRESS as driver2 | 403 and the app state does not change | [fill in] | [Pass / fail] |

### AC3. Killing and reopening the app restores the active trip from the service

| Test ID | Type | Preconditions | Action / input | Expected result | Actual result | Pass / fail |
|---|---|---|---|---|---|---|
| API-T12 | Automated | Assigned trip | Start a second server on the same data file, read `/me/active-trip` | Same trip, status ASSIGNED | 16 of 16 API tests passed | Pass |
| APP-U3 | Automated (Flutter) | Unconfirmed request saved | Create a new `BookingState` (simulated restart) | Pending request is loaded with the same ID | [paste result] | [Pass / fail] |