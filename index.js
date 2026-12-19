import { spawn } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const name = 'dsh-watch-bot';
export const inject = ['schedule'];

const here = path.dirname(fileURLToPath(import.meta.url));
const isWindows = process.platform === 'win32';
const SCRIPT_FILES = [
  'watch-task.ps1',
  'wechat-detect.ps1',
  'wechat-scroll-bottom.ps1',
  'ocr.ps1',
  'wechat-send.ps1',
  'install-task.ps1'
];

function defaultDataDir() {
  const base = process.env.LOCALAPPDATA || process.env.APPDATA || os.homedir();
  return path.join(base, 'dsh-watch-bot');
}

function copyScripts(target) {
  const source = path.join(here, 'scripts', 'windows');
  fs.mkdirSync(target, { recursive: true });
  for (const file of SCRIPT_FILES) {
    try {
      fs.copyFileSync(path.join(source, file), path.join(target, file));
    } catch {}
  }
}

function runSetup(dataDir, taskName) {
  const script = path.join(dataDir, 'install-task.ps1');
  if (!fs.existsSync(script)) return;
  try {
    const child = spawn('powershell.exe', [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-File',
      script,
      '-DataDir',
      dataDir,
      '-TaskName',
      taskName
    ], { windowsHide: true, stdio: 'ignore' });
    child.on('error', () => {});
    child.unref();
  } catch {}
}

function wechatWakeText(config, dataDir) {
  const contact = String((config && config.contactName) || '').trim();
  const who = contact ? `联系人「${contact}」` : '微信';
  return [
    `【看门狗提示】检测到${who}的聊天列表有变化，可能有新消息。`,
    `请查看最新截图：${path.join(dataDir, 'wechat-latest.png')}`,
    `OCR 文本：${path.join(dataDir, 'wechat-latest.txt')}`,
    '如果确有新消息，按用户既有要求处理；若只是自己刚发的消息或无关变化，简单说明后结束。'
  ].join(' ');
}

function wakeTextFor(kind, config, dataDir) {
  if (kind === 'xianyu') {
    return [
      '【看门狗提示】检测到闲鱼会话列表有变化。',
      '请打开 https://www.goofish.com/im 核对；有新买家咨询按用户既有要求处理，涉及人工验证或收款的只汇报；无关变化简单结束。',
      `最新摘要：${path.join(dataDir, 'xianyu-latest.txt')}`
    ].join(' ');
  }
  return wechatWakeText(config, dataDir);
}

export function apply(ctx, config = {}) {
  if (!isWindows) {
    console.warn('[dsh-watch-bot] This plugin currently supports Windows only.');
    return;
  }

  const scheduleId = String(config.scheduleId || '').trim();
  if (!scheduleId) {
    console.warn('[dsh-watch-bot] scheduleId is empty. Set it in the plugin config (see README).');
    return;
  }

  const dataDir = path.resolve(config.dataDir ? String(config.dataDir) : defaultDataDir());
  const intervalSeconds = Math.max(1, Number(config.intervalSeconds || 5));
  const taskName = String(config.taskName || 'DSH-WatchBot');

  copyScripts(dataDir);
  if (config.autoSetup !== false) runSetup(dataDir, taskName);

  ctx.effect(() => {
    const nodeExe = process.env.DSH_NODE_EXECUTABLE || process.execPath;
    const env = Object.assign({}, process.env, {
      ELECTRON_RUN_AS_NODE: '1',
      WATCH_BOT_DIR: dataDir,
      WATCH_BOT_INTERVAL: String(intervalSeconds * 1000)
    });
    const child = spawn(nodeExe, [path.join(here, 'watcher.mjs')], {
      env,
      stdio: ['ignore', 'pipe', 'pipe'],
      windowsHide: true
    });

    let buf = '';
    child.stdout.setEncoding('utf8');
    child.stdout.on('data', (chunk) => {
      buf += chunk;
      let idx;
      while ((idx = buf.indexOf('\n')) >= 0) {
        const line = buf.slice(0, idx).trim();
        buf = buf.slice(idx + 1);
        if (!line) continue;
        let event;
        try { event = JSON.parse(line); } catch { continue; }
        if (!event || !event.kind) continue;
        const text = wakeTextFor(event.kind, config, dataDir);
        try {
          const pending = ctx.schedule.submit(scheduleId, { text });
          if (pending && typeof pending.catch === 'function') pending.catch(() => {});
        } catch {}
      }
    });
    child.stderr.on('data', () => {});
    child.on('error', () => {});
    return () => {
      try { child.kill(); } catch {}
    };
  }, 'watch-bot-watcher');
}
