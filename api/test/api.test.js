'use strict';

const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { createApp } = require('../server');

let server;
let base;
let tmpDir;
let dbPath;

function listen(app) {
  return new Promise((resolve) => {
    const s = app.listen(0, () => resolve(s));
  });
}

async function call(method, url, { token, body, signal, baseUrl } = {}) {
  const res = await fetch((baseUrl || base) + url, {
    method,
    headers: {
      'content-type': 'application/json',
      ...(token ? { authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
    signal,
  });
  let json = null;
  try {
    json = await res.json();
  } catch (_) {
    // empty body
  }
  return { status: res.status, body: json };
}

async function login(username, baseUrl) {
  const r = await call('POST', '/auth/login', { body: { username, password: 'Passw0rd!' }, baseUrl });
  assert.equal(r.status, 200);
  return r.body.token;
}

const tripBody = (id = 'req-1') => ({
  clientRequestId: id,
  pickupLabel: 'Fort Station',
  dropoffLabel: 'Galle Face Green',
  distanceKm: 5,
});

async function state() {
  return (await call('GET', '/admin/state')).body;
}

before(async () => {
  tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'ride-api-'));
  dbPath = path.join(tmpDir, 'db.json');
  const { app } = createApp({ dbPath });
  server = await listen(app);
  base = `http://127.0.0.1:${server.address().port}`;
});

after(() => {
  server.closeAllConnections();
  server.close();
  fs.rmSync(tmpDir, { recursive: true, force: true });
});

beforeEach(async () => {
  await call('POST', '/admin/reset');
});

// ---------------------------------------------------------------------------
test('T01 fare: a fixed 5 km trip costs 200 units and starts as REQUESTED', async () => {
  const p1 = await login('passenger1');
  const r = await call('POST', '/trips', { token: p1, body: tripBody() });
  assert.equal(r.status, 201);
  assert.equal(r.body.fareEstimate, 200);
  assert.equal(r.body.status, 'REQUESTED');
  assert.match(r.body.reference, /^TRP-\d{4}$/);
  assert.equal(r.body.timeline.length, 1);
});

test('T02 validation: empty pickup and bad distance are rejected with field errors', async () => {
  const p1 = await login('passenger1');
  const r = await call('POST', '/trips', {
    token: p1,
    body: { clientRequestId: 'x', pickupLabel: '   ', dropoffLabel: 'Somewhere', distanceKm: -3 },
  });
  assert.equal(r.status, 400);
  assert.equal(r.body.error.code, 'VALIDATION_ERROR');
  assert.ok(r.body.error.message);
  assert.ok(r.body.fieldErrors.pickupLabel);
  assert.ok(r.body.fieldErrors.distanceKm);
  assert.equal((await state()).trips.length, 0);
});

test('T03 AC1 double tap: the same request ID twice creates exactly one trip', async () => {
  const p1 = await login('passenger1');
  const [a, b] = await Promise.all([
    call('POST', '/trips', { token: p1, body: tripBody('dbl-1') }),
    call('POST', '/trips', { token: p1, body: tripBody('dbl-1') }),
  ]);
  assert.equal(a.body.id, b.body.id);
  assert.equal((await state()).trips.length, 1);
});

test('T04 AC1 lost response: server commits, client times out, retry with the same ID gives one trip', async () => {
  const p1 = await login('passenger1');
  await call('POST', '/admin/faults', { body: { timeoutAfterCommit: true, delayMs: 800 } });

  // First attempt: the client gives up before the response arrives
  await assert.rejects(
    call('POST', '/trips', { token: p1, body: tripBody('lost-1'), signal: AbortSignal.timeout(200) }),
  );
  // The server did commit the trip
  assert.equal((await state()).trips.length, 1);

  // Retry with the same ID returns the original trip and creates nothing new
  const retry = await call('POST', '/trips', { token: p1, body: tripBody('lost-1') });
  assert.equal(retry.status, 200);
  assert.equal((await state()).trips.length, 1);
  assert.equal(retry.body.id, (await state()).trips[0].id);

  const active = await call('GET', '/me/active-trip', { token: p1 });
  assert.equal(active.body.trip.id, retry.body.id);
});

test('T05 idempotency mismatch: reusing a request ID with different details is rejected', async () => {
  const p1 = await login('passenger1');
  await call('POST', '/trips', { token: p1, body: tripBody('same-id') });
  const r = await call('POST', '/trips', { token: p1, body: { ...tripBody('same-id'), distanceKm: 9 } });
  assert.equal(r.status, 409);
  assert.equal(r.body.error.code, 'IDEMPOTENCY_MISMATCH');
  assert.equal((await state()).trips.length, 1);
});

test('T06 AC2 driver cannot change an unassigned trip', async () => {
  const p1 = await login('passenger1');
  const d1 = await login('driver1');
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody() })).body;
  const r = await call('PATCH', `/trips/${trip.id}/status`, { token: d1, body: { status: 'IN_PROGRESS' } });
  assert.equal(r.status, 403);
  assert.equal(r.body.error.code, 'NOT_ASSIGNED_DRIVER');
  assert.equal((await call('GET', `/trips/${trip.id}`, { token: p1 })).body.status, 'REQUESTED');
});

test('T07 AC2 a different driver cannot start another driver\'s trip', async () => {
  const p1 = await login('passenger1');
  const disp = await login('dispatcher1');
  const d2 = await login('driver2');
  await call('POST', '/admin/drivers/u_d2/availability', { body: { available: true } });
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody() })).body;
  const assigned = await call('POST', '/dispatch/assign', { token: disp, body: { tripId: trip.id, driverId: 'u_d1' } });
  assert.equal(assigned.body.status, 'ASSIGNED');

  const r = await call('PATCH', `/trips/${trip.id}/status`, { token: d2, body: { status: 'IN_PROGRESS' } });
  assert.equal(r.status, 403);
  assert.equal(r.body.error.code, 'NOT_ASSIGNED_DRIVER');
});

test('T08 AC2 passenger cannot perform driver-only transitions', async () => {
  const p1 = await login('passenger1');
  const disp = await login('dispatcher1');
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody() })).body;
  await call('POST', '/dispatch/assign', { token: disp, body: { tripId: trip.id } });
  for (const status of ['IN_PROGRESS', 'COMPLETED']) {
    const r = await call('PATCH', `/trips/${trip.id}/status`, { token: p1, body: { status } });
    assert.equal(r.status, 403);
    assert.equal(r.body.error.code, 'ROLE_FORBIDDEN');
  }
  assert.equal((await call('GET', `/trips/${trip.id}`, { token: p1 })).body.status, 'ASSIGNED');
});

test('T09 normal flow: request, assign, start, complete, then it moves to history', async () => {
  const p1 = await login('passenger1');
  const d1 = await login('driver1');
  const disp = await login('dispatcher1');
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody() })).body;

  const assigned = await call('POST', '/dispatch/assign', { token: disp, body: { tripId: trip.id } });
  assert.equal(assigned.body.status, 'ASSIGNED');
  assert.equal(assigned.body.driver.id, 'u_d1');

  const driverActive = await call('GET', '/me/active-trip', { token: d1 });
  assert.equal(driverActive.body.trip.id, trip.id);

  const started = await call('PATCH', `/trips/${trip.id}/status`, { token: d1, body: { status: 'IN_PROGRESS' } });
  assert.equal(started.status, 200);
  const done = await call('PATCH', `/trips/${trip.id}/status`, { token: d1, body: { status: 'COMPLETED' } });
  assert.equal(done.body.status, 'COMPLETED');
  assert.deepEqual(
    done.body.timeline.map((e) => e.toStatus),
    ['REQUESTED', 'ASSIGNED', 'IN_PROGRESS', 'COMPLETED'],
  );

  assert.equal((await call('GET', '/me/active-trip', { token: p1 })).body.trip, null);
  const history = await call('GET', '/me/trips?scope=history', { token: p1 });
  assert.equal(history.body.trips.length, 1);
  assert.equal(history.body.trips[0].status, 'COMPLETED');
});

test('T10 AC4 cancellation is blocked after IN_PROGRESS and the status stays unchanged', async () => {
  const p1 = await login('passenger1');
  const d1 = await login('driver1');
  const disp = await login('dispatcher1');
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody() })).body;
  await call('POST', '/dispatch/assign', { token: disp, body: { tripId: trip.id } });
  await call('PATCH', `/trips/${trip.id}/status`, { token: d1, body: { status: 'IN_PROGRESS' } });

  const r = await call('PATCH', `/trips/${trip.id}/status`, { token: p1, body: { status: 'CANCELLED' } });
  assert.equal(r.status, 409);
  assert.equal(r.body.error.code, 'CANCEL_NOT_ALLOWED');
  assert.equal(r.body.trip.status, 'IN_PROGRESS');
  assert.equal((await call('GET', `/trips/${trip.id}`, { token: p1 })).body.status, 'IN_PROGRESS');
});

test('T11 cancellation works before the driver starts', async () => {
  const p1 = await login('passenger1');
  const disp = await login('dispatcher1');
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody() })).body;
  await call('POST', '/dispatch/assign', { token: disp, body: { tripId: trip.id } });
  const r = await call('PATCH', `/trips/${trip.id}/status`, { token: p1, body: { status: 'CANCELLED' } });
  assert.equal(r.status, 200);
  assert.equal(r.body.status, 'CANCELLED');
  // A driver cannot start a cancelled trip
  const d1 = await login('driver1');
  const again = await call('PATCH', `/trips/${trip.id}/status`, { token: d1, body: { status: 'IN_PROGRESS' } });
  assert.equal(again.status, 409);
  assert.equal(again.body.error.code, 'INVALID_TRANSITION');
});

test('T12 AC3 (server side) active trip survives a server restart', async () => {
  const p1 = await login('passenger1');
  const disp = await login('dispatcher1');
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody('restart-1') })).body;
  await call('POST', '/dispatch/assign', { token: disp, body: { tripId: trip.id } });

  // A second server process-equivalent that loads the same database file
  const second = createApp({ dbPath });
  const secondServer = await listen(second.app);
  const secondBase = `http://127.0.0.1:${secondServer.address().port}`;
  try {
    const token = await login('passenger1', secondBase);
    const r = await call('GET', '/me/active-trip', { token, baseUrl: secondBase });
    assert.equal(r.body.trip.id, trip.id);
    assert.equal(r.body.trip.status, 'ASSIGNED');
  } finally {
    secondServer.close();
  }
});

test('T13 no driver available: the trip stays REQUESTED and shows a clear note', async () => {
  const p1 = await login('passenger1');
  const disp = await login('dispatcher1');
  await call('POST', '/admin/drivers/u_d1/availability', { body: { available: false } });
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody() })).body;
  const r = await call('POST', '/dispatch/assign', { token: disp, body: { tripId: trip.id } });
  assert.equal(r.status, 409);
  assert.equal(r.body.error.code, 'NO_DRIVER_AVAILABLE');
  const fresh = (await call('GET', `/trips/${trip.id}`, { token: p1 })).body;
  assert.equal(fresh.status, 'REQUESTED');
  assert.match(fresh.dispatchNote, /No driver/);
});

test('T14 privacy: a passenger cannot view another passenger\'s trip', async () => {
  const p1 = await login('passenger1');
  const p2 = await login('passenger2');
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody() })).body;
  const r = await call('GET', `/trips/${trip.id}`, { token: p2 });
  assert.equal(r.status, 403);
  assert.equal((await call('GET', '/me/trips', { token: p2 })).body.trips.length, 0);
});

test('T15 stale version: an action with an old version is refused and returns the latest trip', async () => {
  const p1 = await login('passenger1');
  const disp = await login('dispatcher1');
  const trip = (await call('POST', '/trips', { token: p1, body: tripBody() })).body;
  await call('POST', '/dispatch/assign', { token: disp, body: { tripId: trip.id } });
  const r = await call('PATCH', `/trips/${trip.id}/status`, {
    token: p1,
    body: { status: 'CANCELLED', expectedVersion: trip.version },
  });
  assert.equal(r.status, 409);
  assert.equal(r.body.error.code, 'VERSION_CONFLICT');
  assert.equal(r.body.trip.status, 'ASSIGNED');
});

test('T16 sign-in: wrong password and missing token are rejected', async () => {
  const bad = await call('POST', '/auth/login', { body: { username: 'passenger1', password: 'nope' } });
  assert.equal(bad.status, 401);
  const noToken = await call('GET', '/me/active-trip');
  assert.equal(noToken.status, 401);
});
