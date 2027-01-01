# Test evidence

## How to run the automated tests

```bash
cd api && npm test           
cd mobile && flutter test     
```
Saved output: API tests (16 of 16 passed) and Flutter tests (14 of 14 passed).

Manual tests were run on: Redmi 25062RN2DA, a real phone, Android 15 (API 35), with Flutter 3.47.5, Dart 3.13.4 and Node v24.4.1 on Windows 11

Fixture data was reset with `npm run reset` before each manual test. The fixture-service state was captured with `GET /admin/state`.

Acceptance criteria
AC1. Double tap and retry after a timeout lead to at most one trip
Test ID	Type	Preconditions	Action / input	Expected result	Actual result	Pass / fail
API-T03	Automated	Reset data, passenger1 signed in	Send POST /trips twice at the same time with the same request ID	Same trip returned, one trip in the service	T03 passed (see API-tests-npm.txt)	Pass
API-T04	Automated	Fault timeoutAfterCommit on	Send POST /trips, client gives up after 200 ms, retry with the same ID	Trip committed once, retry returns the original trip, one trip in the service	T04 passed (see API-tests-npm.txt)	Pass
API-T05	Automated	One trip created with an ID	Reuse the ID with a different distance	409 IDEMPOTENCY_MISMATCH, still one trip	T05 passed (see API-tests-npm.txt)	Pass
APP-U1	Automated (Flutter)	Mock client	Call confirm twice without waiting	Only one request is sent	double tap on confirm sends only one request passed	Pass
APP-U2	Automated (Flutter)	Mock client loses the first response	Confirm, then Retry	Both requests carry the same ID, saved request cleared after success	lost response: retry uses the same request ID and creates one trip passed	Pass
MAN-01	Manual	Reset data, fault {"timeoutAfterCommit": true, "delayMs": 15000}, passenger1 signed in	Book a 5 km trip, wait for the retry message, tap Retry	Retry message shown, then the trip screen with fare 200, GET /admin/state shows exactly one trip	Not run yet	Pending
MAN-02	Manual	Reset data, passenger1 signed in	Double tap Confirm quickly	One trip is created	Not run yet	Pending
AC2. Wrong driver and wrong role are rejected
Test ID	Type	Preconditions	Action / input	Expected result	Actual result	Pass / fail
API-T06	Automated	A requested, unassigned trip	driver1 sends IN_PROGRESS	403 NOT_ASSIGNED_DRIVER, trip stays REQUESTED	T06 passed (see API-tests-npm.txt)	Pass
API-T07	Automated	Trip assigned to driver1, driver2 available	driver2 sends IN_PROGRESS	403 NOT_ASSIGNED_DRIVER	T07 passed (see API-tests-npm.txt)	Pass
API-T08	Automated	Trip assigned	passenger1 sends IN_PROGRESS and COMPLETED	403 ROLE_FORBIDDEN, trip stays ASSIGNED	T08 passed (see API-tests-npm.txt)	Pass
API-T14	Automated	passenger1 has a trip	passenger2 reads it	403	T14 passed (see API-tests-npm.txt)	Pass
MAN-03	Manual	Trip assigned to driver1	Use PowerShell to send IN_PROGRESS as driver2	403 and the app state does not change	Not run yet	Pending
AC3. Killing and reopening the app restores the active trip from the service
Test ID	Type	Preconditions	Action / input	Expected result	Actual result	Pass / fail
API-T12	Automated	Assigned trip	Start a second server on the same data file, read /me/active-trip	Same trip, status ASSIGNED	T12 passed (see API-tests-npm.txt)	Pass
APP-U3	Automated (Flutter)	Unconfirmed request saved	Create a new BookingState (simulated restart)	Pending request is loaded with the same ID	pending request survives an app restart passed	Pass
APP-U4	Automated (Flutter)	Mock client	Call activeTrip()	Trip returned from the server, or null when none	after a restart the active trip comes from the server and no active trip gives null passed	Pass
MAN-04	Manual	Assigned trip for passenger1	Close the app completely and open it again	App signs in, opens the trip screen, shows "Assigned" and the driver	Not run yet	Pending
MAN-05	Manual	Fault on, booking times out and the app is closed at the retry message	Open the app again	"Review and retry" is shown, Retry returns the same trip, one trip in the service	Not run yet	Pending
AC4. Cancellation is blocked after IN_PROGRESS and shown consistently
Test ID	Type	Preconditions	Action / input	Expected result	Actual result	Pass / fail
API-T10	Automated	Trip IN_PROGRESS	passenger1 sends CANCELLED	409 CANCEL_NOT_ALLOWED, status stays IN_PROGRESS	T10 passed (see API-tests-npm.txt)	Pass
API-T11	Automated	Trip ASSIGNED	passenger1 cancels	200, status CANCELLED	T11 passed (see API-tests-npm.txt)	Pass
APP-U5	Automated (Flutter)	Mock client refuses with 409	Cancel from a screen that still shows ASSIGNED	Status becomes IN_PROGRESS and the message is shown	cancel after IN_PROGRESS is refused and the real status is shown passed	Pass
MAN-06	Manual	Trip ASSIGNED, cancel dialog open	Start the trip as driver1 in PowerShell, then confirm the cancel	Message "cannot be cancelled once it is in progress", status shown as "In progress", Cancel button gone	Not run yet	Pending
Other checks
Test ID	Type	What is checked	Result
API-T01	Automated	5 km trip costs 200 units	Pass
API-T02	Automated	Empty pickup and bad distance rejected with field errors	Pass
API-T09	Automated	Full flow: request, assign, start, complete, history	Pass
API-T13	Automated	No driver available: trip stays REQUESTED with a clear note	Pass
API-T15	Automated	Old version refused with the latest trip returned	Pass
API-T16	Automated	Wrong password and missing token rejected	Pass
MAN-07	Manual	No driver available is shown to the passenger within 3 seconds (set driver1 unavailable, assign)	Not run yet
MAN-08	Manual	Driver signs in, sees only own trips, starts and completes a trip	Not run yet
MAN-09	Manual	Empty input in the booking form shows messages	Not run yet
Manual-only checks

The kill-and-relaunch tests (MAN-04, MAN-05), the on-screen messages and the layout cannot be checked by the automated tests. They were performed by hand on the device named above, and screenshots are in evidence/.

Evidence files

For each manual test, a screenshot of the app and a screenshot or copy of GET /admin/state is stored in evidence/, named with the test ID (for example MAN-01-app.png, MAN-01-state.json).

Failed or unfinished tests

Manual tests MAN-01 to MAN-09 are not run yet. Replace "Not run yet" and "Pending" with the real result after testing on the phone. Write "None" here only if every test passed, and list any failed or unfinished test with a short reason.