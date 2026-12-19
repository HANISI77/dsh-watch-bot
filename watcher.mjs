import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const dataDir = process.env.WATCH_BOT_DIR || here;
const requestFile = path.join(dataDir, 'wake-request.json');
const logFile = path.join(dataDir, 'watcher.log');
const intervalMs = Number(process.env.WATCH_BOT_INTERVAL || 3000);

function log(s) {
  try {
    fs.appendFileSync(logFile, new Date().toISOString() + ' ' + s + '\n');
  } catch {}
}

function check() {
  if (!fs.existsSync(requestFile)) return;
  try {
    const raw = fs.readFileSync(requestFile, 'utf8').trim();
    fs.unlinkSync(requestFile);
    let payload = null;
    try { payload = JSON.parse(raw); } catch {}
    log('wake-request ' + raw.slice(0, 120));
    process.stdout.write(JSON.stringify({
      kind: (payload && payload.kind) || 'wechat',
      at: (payload && payload.ts) || Date.now()
    }) + '\n');
  } catch (error) {
    log('error ' + String((error && error.message) || error).slice(0, 200));
  }
}

log('watcher start file-mode interval=' + intervalMs);
check();
setInterval(check, intervalMs);
