# State flow and navigation

The diagrams use Mermaid, which GitHub shows as pictures.

## 1. Trip status

```mermaid
stateDiagram-v2
    [*] --> REQUESTED: Passenger confirms the booking
    REQUESTED --> ASSIGNED: Dispatcher assigns an available driver
    REQUESTED --> CANCELLED: Passenger cancels
    ASSIGNED --> IN_PROGRESS: Assigned driver starts
    ASSIGNED --> CANCELLED: Passenger cancels
    IN_PROGRESS --> COMPLETED: Assigned driver completes
    COMPLETED --> [*]
    CANCELLED --> [*]
    note right of IN_PROGRESS
        Passenger cancel is refused
        with CANCEL_NOT_ALLOWED
    end note
```

| Change | Who may do it | Allowed from |
|---|---|---|
| Assign | Dispatcher | REQUESTED |
| IN_PROGRESS | The assigned driver only | ASSIGNED |
| COMPLETED | The assigned driver only | IN_PROGRESS |
| CANCELLED | The passenger who owns the trip | REQUESTED, ASSIGNED |

Every check runs on the server. When it refuses, it returns an error code and the real trip, and the app shows the message and the real status.

## 2. Safe booking and retry after a lost response

```mermaid
sequenceDiagram
    participant P as Passenger app
    participant L as Phone storage
    participant S as Mock API
    P->>L: Create request ID and save the request
    P->>S: POST /trips with the request ID
    S->>S: Commit the trip
    S--xP: Response lost (timeout)
    P->>P: Outcome unknown, keep the saved ID, show Retry
    P->>S: POST /trips with the SAME request ID
    S-->>P: 200, the original trip (Idempotent-Replayed)
    P->>L: Clear the saved request
```

Rules in the app (`BookingState`):

1. The request ID is created once and saved before sending.
2. Taps are ignored while a request is in flight.
3. A timeout, lost connection or server error keeps the saved ID, because the trip may exist.
4. A clear refusal (for example invalid input) clears the saved request, because nothing was created.
5. After an app restart, a saved request is loaded again and the Retry button is shown.

## 3. Restart recovery

```mermaid
flowchart TD
    A["App starts"] --> B{"Saved session?"}
    B -- "No" --> C["Login screen"]
    B -- "Yes" --> D["Role-based home"]
    D --> E["Passenger home"]
    E --> F["GET /me/active-trip"]
    F --> G{"Active trip?"}
    G -- "Yes" --> H["Open trip status screen<br/>real status from the server"]
    G -- "No" --> I["Show the booking form"]
    E --> J{"Saved pending request?"}
    J -- "Yes" --> K["Show Review and retry"]
```

## 4. Screens and navigation

```mermaid
flowchart TD
    L["Login"] -- "passenger" --> PH["Request a trip<br/>(active trip card)"]
    L -- "driver" --> DR["Driver: assigned trips<br/>Start and Complete"]
    L -- "dispatcher" --> DI["Dispatcher demo:<br/>Assign a driver"]
    PH --> RV["Review trip<br/>Confirm, Retry, Discard"]
    RV --> TS["Trip status<br/>timeline, Cancel"]
    PH --> TS
    PH --> HI["Trip history"]
```