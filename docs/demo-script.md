# Demo script (3 to 5 minutes)

Record the phone (or emulator) and the computer screen together. Speak slowly and say what you are doing.

## Before recording

1. `cd api`, then `npm run reset`, then `npm start`.
2. Open `http://localhost:3000/admin/state` in a browser tab to show the service state.
3. Open PowerShell with the helper commands ready (the `Login` and `Api` functions from the instructions).
4. Start the app and sign out so the login screen is shown.

## Part 1. Successful flow (about 1 minute)

1. Sign in as `passenger1`.
2. Enter pickup "Fort Station", drop-off "Galle Face Green", distance 5 km. Point out the fare estimate of 200.
3. Show the review screen and confirm. Show the trip reference and the "Requested" status.
4. In PowerShell, assign the trip as the dispatcher. The app changes to "Assigned" by itself and shows the driver.
5. Show `/admin/state` in the browser.

## Part 2. Lost response and retry (about 1 minute)

1. Turn the fault on: `POST /admin/faults` with `{"timeoutAfterCommit": true, "delayMs": 15000}`.
2. Book another trip and confirm. Double tap the button to show it does not send twice.
3. Wait for the retry message and say that the server has already saved the trip.
4. Tap Retry. Show that the same trip appears.
5. Refresh `/admin/state` and show that there is exactly one new trip.

## Part 3. Rejected actions (about 1 minute)

1. Wrong driver: make driver2 available, then send IN_PROGRESS as driver2 in PowerShell. Show the 403 error.
2. Passenger cancel after the trip starts: open the Cancel dialog, start the trip as driver1 in PowerShell, then confirm the cancel. Show the message and the "In progress" status.

## Part 4. Driver mode and no driver available (about 1 minute)

1. Set driver1 unavailable and assign a new trip. Show the "No driver is available" message on the passenger screen.
2. Make driver1 available again and assign. Sign in as `driver1` in the app, start and complete the trip.

## Part 5. Restart (about 30 seconds)

1. As `passenger1` with an assigned trip, close the app completely and open it again.
2. Show that it signs in, opens the trip screen and shows the real status from the server.
3. Open the history screen to show completed and cancelled trips.

## Finish

Say which device you tested on, and mention any known limitation.