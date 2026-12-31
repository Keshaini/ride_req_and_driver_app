'use strict';

const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const express = require('express');
const jwt = require('jsonwebtoken');

const STATUS = Object.freeze({
  REQUESTED: 'REQUESTED',
  ASSIGNED: 'ASSIGNED',
  IN_PROGRESS: 'IN_PROGRESS',
  COMPLETED: 'COMPLETED',
  CANCELLED: 'CANCELLED',
});
const ACTIVE = [STATUS.REQUESTED, STATUS.ASSIGNED, STATUS.IN_PROGRESS];
const HISTORY = [STATUS.COMPLETED, STATUS.CANCELLED];

// Fictional fare rule: base 100 + 20 per simulated km (5 km = 200 units)
const FARE_BASE = 100;
const FARE_PER_KM = 20;
const MAX_DISTANCE_KM = 100;
const MAX_LABEL_LENGTH = 80;

// Fixture secret for the demo only. Override with the JWT_SECRET environment variable.
const JWT_SECRET = process.env.JWT_SECRET || 'demo-only-fixture-secret';

// ---------------------------------------------------------------------------
// Storage: one JSON file, written after every change
// ---------------------------------------------------------------------------
function createStore(dbPath, seedPath) {
  fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  let db;
  const load = () => {
    db = JSON.parse(fs.readFileSync(dbPath, 'utf8'));
  };
  const save = () => {
    const tmp = `${dbPath}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(db, null, 2));
    fs.renameSync(tmp, dbPath);
  };
  const reset = () => {
    fs.copyFileSync(seedPath, dbPath);
    load();
  };
  if (fs.existsSync(dbPath)) load();
  else reset();
  return {
    get db() {
      return db;
    },
    save,
    reset,
  };
}

function fail(res, status, code, message, extra = {}) {
  return res.status(status).json({ error: { code, message }, ...extra });
}

function createApp(options = {}) {
  const dbPath = options.dbPath || path.join(__dirname, 'data', 'db.json');
  const seedPath = options.seedPath || path.join(__dirname, 'data', 'seed.json');
  const store = createStore(dbPath, seedPath);
  const app = express();
  app.use(express.json());

  // DEV ONLY: lets the Flutter web build (Chrome) call this API during development.
  // The Android app does not need it.
  app.use((req, res, next) => {
    res.set({
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
      'Access-Control-Allow-Methods': 'GET, POST, PATCH, OPTIONS',
      'Access-Control-Expose-Headers': 'Idempotent-Replayed',
    });
    if (req.method === 'OPTIONS') return res.sendStatus(204);
    return next();
  });

  // ---- helpers ------------------------------------------------------------
  const now = () => new Date().toISOString();
  const findTrip = (id) => store.db.trips.find((t) => t.id === id);
  const assignmentFor = (tripId) => store.db.assignments.find((a) => a.tripId === tripId);
  const publicUser = ({ password, ...rest }) => rest;

  const tripView = (trip) => {
    const { db } = store;
    const assignment = assignmentFor(trip.id);
    const driver = assignment ? db.users.find((u) => u.id === assignment.driverId) : null;
    return {
      ...trip,
      driver: driver ? { id: driver.id, name: driver.name } : null,
      timeline: db.statusEvents.filter((e) => e.tripId === trip.id),
    };
  };

  const addEvent = (trip, { fromStatus, toStatus, actor, note }) => {
    store.db.statusEvents.push({
      id: crypto.randomUUID(),
      tripId: trip.id,
      fromStatus,
      toStatus,
      actorId: actor.id,
      actorRole: actor.role,
      note: note || null,
      at: now(),
    });
  };

  const canView = (user, trip) => {
    if (user.role === 'dispatcher') return true;
    if (user.role === 'passenger') return trip.passengerId === user.id;
    if (user.role === 'driver') {
      const a = assignmentFor(trip.id);
      return Boolean(a && a.driverId === user.id);
    }
    return false;
  };

  const tripsFor = (user) => {
    const { db } = store;
    if (user.role === 'passenger') return db.trips.filter((t) => t.passengerId === user.id);
    if (user.role === 'driver') {
      const ids = db.assignments.filter((a) => a.driverId === user.id).map((a) => a.tripId);
      return db.trips.filter((t) => ids.includes(t.id));
    }
    return db.trips.slice();
  };

  // ---- auth middleware ----------------------------------------------------
  const auth = (req, res, next) => {
    const header = req.get('authorization') || '';
    const token = header.startsWith('Bearer ') ? header.slice(7) : null;
    if (!token) return fail(res, 401, 'UNAUTHENTICATED', 'Please sign in.');
    try {
      const payload = jwt.verify(token, JWT_SECRET);
      const user = store.db.users.find((u) => u.id === payload.sub);
      if (!user) return fail(res, 401, 'UNAUTHENTICATED', 'Unknown user.');
      req.user = user;
      return next();
    } catch (_) {
      return fail(res, 401, 'UNAUTHENTICATED', 'Your session is invalid or expired.');
    }
  };

  const requireRole = (...roles) => (req, res, next) => {
    if (!roles.includes(req.user.role)) {
      return fail(res, 403, 'ROLE_FORBIDDEN', `This action is not allowed for the ${req.user.role} role.`);
    }
    return next();
  };

  // ---- public ---------------------------------------------------------------
  app.get('/health', (req, res) => res.json({ ok: true }));

  app.post('/auth/login', (req, res) => {
    const { username, password } = req.body || {};
    const user = store.db.users.find((u) => u.username === username && u.password === password);
    if (!user) return fail(res, 401, 'INVALID_CREDENTIALS', 'Incorrect username or password.');
    const token = jwt.sign({ sub: user.id, role: user.role }, JWT_SECRET, { expiresIn: '12h' });
    return res.json({ token, user: publicUser(user) });
  });

  // ---- passenger: create trip (idempotent) ----------------------------------
  app.post('/trips', auth, requireRole('passenger'), (req, res) => {
    const { clientRequestId, pickupLabel, dropoffLabel, distanceKm } = req.body || {};

    const fieldErrors = {};
    if (typeof clientRequestId !== 'string' || !clientRequestId.trim()) {
      fieldErrors.clientRequestId = 'A client request ID is required.';
    }
    if (typeof pickupLabel !== 'string' || !pickupLabel.trim()) {
      fieldErrors.pickupLabel = 'Pickup is required.';
    } else if (pickupLabel.trim().length > MAX_LABEL_LENGTH) {
      fieldErrors.pickupLabel = `Pickup must be at most ${MAX_LABEL_LENGTH} characters.`;
    }
    if (typeof dropoffLabel !== 'string' || !dropoffLabel.trim()) {
      fieldErrors.dropoffLabel = 'Drop-off is required.';
    } else if (dropoffLabel.trim().length > MAX_LABEL_LENGTH) {
      fieldErrors.dropoffLabel = `Drop-off must be at most ${MAX_LABEL_LENGTH} characters.`;
    }
    if (typeof distanceKm !== 'number' || !Number.isFinite(distanceKm) || distanceKm <= 0 || distanceKm > MAX_DISTANCE_KM) {
      fieldErrors.distanceKm = `Distance must be a number between 0 and ${MAX_DISTANCE_KM} km.`;
    }
    if (Object.keys(fieldErrors).length > 0) {
      return fail(res, 400, 'VALIDATION_ERROR', 'Please correct the highlighted fields.', { fieldErrors });
    }

    const { db } = store;
    const key = `${req.user.id}:${clientRequestId.trim()}`;
    const existingId = db.requestIndex[key];

    // Replay: the same request ID returns the original trip and never creates a second one.
    if (existingId) {
      const existing = findTrip(existingId);
      const same =
        existing.pickupLabel === pickupLabel.trim() &&
        existing.dropoffLabel === dropoffLabel.trim() &&
        existing.distanceKm === distanceKm;
      if (!same) {
        return fail(res, 409, 'IDEMPOTENCY_MISMATCH', 'This request ID was already used with different trip details.');
      }
      res.set('Idempotent-Replayed', 'true');
      return res.status(200).json(tripView(existing));
    }

    db.counters.trip += 1;
    const trip = {
      id: crypto.randomUUID(),
      reference: `TRP-${String(db.counters.trip).padStart(4, '0')}`,
      clientRequestId: clientRequestId.trim(),
      passengerId: req.user.id,
      pickupLabel: pickupLabel.trim(),
      dropoffLabel: dropoffLabel.trim(),
      distanceKm,
      fareEstimate: Math.round((FARE_BASE + FARE_PER_KM * distanceKm) * 100) / 100,
      status: STATUS.REQUESTED,
      dispatchNote: null,
      version: 1,
      createdAt: now(),
      updatedAt: now(),
    };
    db.trips.push(trip);
    db.requestIndex[key] = trip.id;
    addEvent(trip, { fromStatus: null, toStatus: STATUS.REQUESTED, actor: req.user, note: 'Trip requested' });
    store.save();

    const view = tripView(trip);

    // Fault injection: the trip is already committed, but the response is delayed until the client gives up.
    if (db.faults.timeoutAfterCommit > 0) {
      db.faults.timeoutAfterCommit -= 1;
      store.save();
      setTimeout(() => {
        if (res.writableEnded || res.socket?.destroyed) return;
        try {
          res.status(201).json(view);
        } catch (_) {
          // the client has already gone away
        }
      }, db.faults.delayMs);
      return undefined;
    }

    return res.status(201).json(view);
  });

  // ---- read trips -----------------------------------------------------------
  app.get('/me/active-trip', auth, (req, res) => {
    const list = tripsFor(req.user)
      .filter((t) => (req.user.role === 'driver' ? [STATUS.ASSIGNED, STATUS.IN_PROGRESS] : ACTIVE).includes(t.status))
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    return res.json({ trip: list.length ? tripView(list[0]) : null });
  });

  app.get('/me/trips', auth, (req, res) => {
    const scope = req.query.scope;
    let list = tripsFor(req.user);
    if (scope === 'history') list = list.filter((t) => HISTORY.includes(t.status));
    if (scope === 'active') list = list.filter((t) => ACTIVE.includes(t.status));
    list.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
    return res.json({ trips: list.map(tripView) });
  });

  app.get('/trips/:id', auth, (req, res) => {
    const trip = findTrip(req.params.id);
    if (!trip) return fail(res, 404, 'TRIP_NOT_FOUND', 'Trip not found.');
    if (!canView(req.user, trip)) return fail(res, 403, 'NOT_TRIP_PARTICIPANT', 'You cannot view this trip.');
    return res.json(tripView(trip));
  });

  // ---- status changes: all permission checks happen here ---------------------
  const ALLOWED_FROM = {
    [STATUS.CANCELLED]: [STATUS.REQUESTED, STATUS.ASSIGNED],
    [STATUS.IN_PROGRESS]: [STATUS.ASSIGNED],
    [STATUS.COMPLETED]: [STATUS.IN_PROGRESS],
  };

  app.patch('/trips/:id/status', auth, (req, res) => {
    const trip = findTrip(req.params.id);
    if (!trip) return fail(res, 404, 'TRIP_NOT_FOUND', 'Trip not found.');

    const { status, expectedVersion } = req.body || {};
    if (!Object.values(STATUS).includes(status)) {
      return fail(res, 400, 'INVALID_STATUS', 'Unknown status value.');
    }
    if (!ALLOWED_FROM[status]) {
      return fail(res, 400, 'STATUS_NOT_SETTABLE', 'This status can only be set by the dispatcher through assignment.');
    }

    // 1) Who may request this change?
    if (status === STATUS.CANCELLED) {
      if (req.user.role !== 'passenger') {
        return fail(res, 403, 'ROLE_FORBIDDEN', 'Only the passenger can cancel a trip.', { trip: canView(req.user, trip) ? tripView(trip) : undefined });
      }
      if (trip.passengerId !== req.user.id) {
        return fail(res, 403, 'NOT_TRIP_OWNER', 'You can only cancel your own trip.');
      }
    } else {
      if (req.user.role !== 'driver') {
        return fail(res, 403, 'ROLE_FORBIDDEN', 'Only the assigned driver can start or complete a trip.', { trip: canView(req.user, trip) ? tripView(trip) : undefined });
      }
      const assignment = assignmentFor(trip.id);
      if (!assignment || assignment.driverId !== req.user.id) {
        return fail(res, 403, 'NOT_ASSIGNED_DRIVER', 'This trip is not assigned to you.');
      }
    }

    // 2) Is the client looking at the latest version?
    if (expectedVersion !== undefined && expectedVersion !== trip.version) {
      return fail(res, 409, 'VERSION_CONFLICT', 'The trip changed since you last loaded it. Showing the latest status.', { trip: tripView(trip) });
    }

    // 3) Is the transition allowed from the current status?
    if (!ALLOWED_FROM[status].includes(trip.status)) {
      if (status === STATUS.CANCELLED && trip.status === STATUS.IN_PROGRESS) {
        return fail(res, 409, 'CANCEL_NOT_ALLOWED', 'A trip cannot be cancelled once it is in progress.', { trip: tripView(trip) });
      }
      return fail(res, 409, 'INVALID_TRANSITION', `Cannot change a trip from ${trip.status} to ${status}.`, { trip: tripView(trip) });
    }

    const fromStatus = trip.status;
    trip.status = status;
    trip.version += 1;
    trip.updatedAt = now();
    addEvent(trip, { fromStatus, toStatus: status, actor: req.user });
    store.save();
    return res.json(tripView(trip));
  });

  // ---- mock dispatcher ------------------------------------------------------
  app.post('/dispatch/assign', auth, requireRole('dispatcher'), (req, res) => {
    const { tripId, driverId } = req.body || {};
    const trip = findTrip(tripId);
    if (!trip) return fail(res, 404, 'TRIP_NOT_FOUND', 'Trip not found.');
    if (trip.status !== STATUS.REQUESTED) {
      return fail(res, 409, 'INVALID_TRANSITION', `Only a requested trip can be assigned (current: ${trip.status}).`, { trip: tripView(trip) });
    }

    const { db } = store;
    const busy = new Set(
      db.assignments
        .filter((a) => {
          const t = findTrip(a.tripId);
          return t && [STATUS.ASSIGNED, STATUS.IN_PROGRESS].includes(t.status);
        })
        .map((a) => a.driverId),
    );
    const isFree = (d) => d.role === 'driver' && d.available && !busy.has(d.id);

    let driver;
    if (driverId) {
      driver = db.users.find((u) => u.id === driverId && u.role === 'driver');
      if (!driver) return fail(res, 404, 'DRIVER_NOT_FOUND', 'Driver not found.');
      if (!isFree(driver)) return fail(res, 409, 'DRIVER_UNAVAILABLE', 'That driver is not available.', { trip: tripView(trip) });
    } else {
      driver = db.users.find(isFree);
    }

    if (!driver) {
      trip.dispatchNote = 'No driver is available right now. Please wait or try again.';
      trip.version += 1;
      trip.updatedAt = now();
      addEvent(trip, { fromStatus: STATUS.REQUESTED, toStatus: STATUS.REQUESTED, actor: req.user, note: 'No driver available' });
      store.save();
      return fail(res, 409, 'NO_DRIVER_AVAILABLE', trip.dispatchNote, { trip: tripView(trip) });
    }

    db.assignments.push({ id: crypto.randomUUID(), tripId: trip.id, driverId: driver.id, assignedAt: now() });
    trip.status = STATUS.ASSIGNED;
    trip.dispatchNote = null;
    trip.version += 1;
    trip.updatedAt = now();
    addEvent(trip, { fromStatus: STATUS.REQUESTED, toStatus: STATUS.ASSIGNED, actor: req.user, note: `Assigned to ${driver.name}` });
    store.save();
    return res.json(tripView(trip));
  });

  // ---- demo / fixture controls (no auth: local demo only) --------------------
  app.post('/admin/reset', (req, res) => {
    store.reset();
    res.json({ ok: true });
  });

  // Body: { "timeoutAfterCommit": true | false | <count>, "delayMs": 15000 }
  app.post('/admin/faults', (req, res) => {
    const { timeoutAfterCommit, delayMs } = req.body || {};
    const { faults } = store.db;
    if (timeoutAfterCommit === true) faults.timeoutAfterCommit = 1;
    else if (timeoutAfterCommit === false) faults.timeoutAfterCommit = 0;
    else if (Number.isInteger(timeoutAfterCommit) && timeoutAfterCommit >= 0) faults.timeoutAfterCommit = timeoutAfterCommit;
    if (Number.isInteger(delayMs) && delayMs >= 0) faults.delayMs = delayMs;
    store.save();
    res.json({ faults });
  });

  app.post('/admin/drivers/:id/availability', (req, res) => {
    const driver = store.db.users.find((u) => u.id === req.params.id && u.role === 'driver');
    if (!driver) return fail(res, 404, 'DRIVER_NOT_FOUND', 'Driver not found.');
    driver.available = Boolean(req.body && req.body.available);
    store.save();
    return res.json({ driver: publicUser(driver) });
  });

  // Whole service state, for evidence screenshots
  app.get('/admin/state', (req, res) => {
    const { users, trips, assignments, statusEvents, faults } = store.db;
    res.json({ users: users.map(publicUser), trips, assignments, statusEvents, faults });
  });

  // ---- errors ---------------------------------------------------------------
  app.use((req, res) => fail(res, 404, 'NOT_FOUND', 'Route not found.'));
  // eslint-disable-next-line no-unused-vars
  app.use((err, req, res, next) => {
    if (err && err.type === 'entity.parse.failed') {
      return fail(res, 400, 'INVALID_JSON', 'The request body is not valid JSON.');
    }
    console.error(err);
    return fail(res, 500, 'SERVER_ERROR', 'Something went wrong on the server.');
  });

  return { app, store };
}

if (require.main === module) {
  const port = process.env.PORT || 3000;
  const { app } = createApp();
  app.listen(port, () => {
    console.log(`Ride mock API listening on http://localhost:${port}`);
    console.log('Android emulator address: http://10.0.2.2:' + port);
  });
}

module.exports = { createApp, STATUS };