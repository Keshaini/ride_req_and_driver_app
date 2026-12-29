'use strict';

// Resets the demo environment to the seed data.
// If the API is running, ask it to reset itself (so its in-memory state is replaced).
// Otherwise copy the seed file over the database file.

const fs = require('fs');
const path = require('path');

const port = process.env.PORT || 3000;
const seedPath = path.join(__dirname, '..', 'data', 'seed.json');
const dbPath = path.join(__dirname, '..', 'data', 'db.json');

async function main() {
  try {
    const res = await fetch(`http://127.0.0.1:${port}/admin/reset`, {
      method: 'POST',
      signal: AbortSignal.timeout(1500),
    });
    if (res.ok) {
      console.log(`Reset done through the running API on port ${port}.`);
      return;
    }
  } catch (_) {
    // API not running: fall through to the file copy
  }
  fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  fs.copyFileSync(seedPath, dbPath);
  console.log('API not running. data/db.json restored from data/seed.json.');
}

main();