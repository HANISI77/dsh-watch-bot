# DSH Watch Bot

A Windows-only plugin for [DeepSeek Harness](https://github.com/deepseek-ai) (DSH) that watches the WeChat chat list locally and sends a nudge to a DSH scheduled task when the list changes. Polling is done by Windows Task Scheduler and Windows OCR, so no model or API calls are made until something changes.

**Status:** v0.1, Windows-only, early release.

## Features

- Screenshots the WeChat desktop window every minute with the built-in Windows API (no background network service).
- Compares the chat-list region; on a change it scrolls the open chat to the newest message, runs local OCR and compares the OCR text.
- Writes a small request file; the DSH plugin picks it up within seconds and calls `schedule.submit()` on the configured scheduled task.
- No API calls while idle. No telemetry. Everything stays on the local machine.
- Optional helper script to send a message into the currently open WeChat chat.

## Requirements

- Windows 10 or 11.
- WeChat for Windows running, not minimized, with the relevant conversation open. The window title must contain `微信` (the standard Chinese WeChat window). v0.1 does not activate another conversation by itself.
- A Chinese OCR recognizer available to Windows (the `zh-Hans-CN` OCR language pack is standard on Chinese Windows).
- DeepSeek Harness installed with a profile.

## Install

1. Install this bundle in DSH (for example from the plugin market, or through your DSH plugin install flow).
2. In DSH, create a scheduled task that should receive watchdog nudges. A prompt like "Check watchdog notifications and handle them" is enough; any schedule (daily, every 6 hours, ...) works. The plugin only delivers extra observation text to it.
3. Find that task's id in `%USERPROFILE%\.dsh\storages\schedule.json` (an `id` starting with `schedule-`). 
4. Set the plugin's config. Example:

```yaml
- id: watch-bot
  name: '@hanisi77/dsh-watch-bot'
  config:
    scheduleId: schedule-xxxxxxxxxxxxxxxxxxxxxxxxxxxx
    contactName: YourContact
    intervalSeconds: 5
    dataDir: ''
    autoSetup: true
```

- `scheduleId` — **required**. The DSH scheduled task that receives the nudges.
- `contactName` — optional; only used in the wake prompt to describe the conversation. Detection still watches the whole chat list.
- `intervalSeconds` — how often the plugin's watcher checks for a new request file (default 5).
- `dataDir` — optional; defaults to `%LOCALAPPDATA%\dsh-watch-bot`.
- `autoSetup` — default `true`. On activation the plugin copies the Windows scripts into `dataDir` and registers a per-user Windows task named `DSH-WatchBot` that runs `watch-task.ps1` every minute. Set it to `false` to manage the task yourself.
- `taskName` — optional; Windows task name, default `DSH-WatchBot`.

5. Keep WeChat open with the watched conversation visible, and keep DSH running. On first run, the watcher stores a baseline; the first change after that produces a nudge.

If `autoSetup` is disabled, register the task manually:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\dsh-watch-bot\install-task.ps1" -DataDir "$env:LOCALAPPDATA\dsh-watch-bot"
```

## How it works

```
Windows Task Scheduler (every 1 min)
  -> watch-task.ps1
     -> wechat-detect.ps1: PrintWindow screenshot + chat-list hash
     -> if hash changed: wechat-scroll-bottom.ps1, recapture, ocr.ps1
     -> if OCR text also changed: write wake-request.json
  -> DSH watch-bot plugin (watcher.mjs)
     -> schedule.submit(scheduleId, { text: "..." })
  -> the scheduled DSH task wakes and the agent reads the screenshot / OCR text
```

The change is only reported when both the pixel hash and the OCR text change. That avoids wakes caused by focus highlights, unread badges or other cosmetic differences. The plugin records the time of messages it sends itself and suppresses the resulting echo for 90 seconds.

## Privacy and safety

- Screenshots, OCR text and state files are written only to `dataDir`.
- The plugin does not upload anything. It does not read the WeChat database, use its network API, or send messages by itself.
- The `wechat-send.ps1` helper types a caller-supplied string into the currently open chat and presses Enter. It is a convenience for an agent, not an automatic responder.
- The plugin creates a per-user Windows scheduled task that runs a local PowerShell script. Removing the plugin does **not** remove the Windows task; use `uninstall-task.ps1` or Windows Task Scheduler if you no longer want it.
- Detection covers the whole chat list, including unrelated conversations and system notifications. Keep that in mind if you want quiet operation.

## Limitations (v0.1)

- Windows only.
- It only reads what is visible in the WeChat window. The helper scrolls the currently open chat to the bottom; if the relevant chat is not open, the message text may not be in the screenshot.
- OCR is best-effort; the agent should confirm important details from the screenshot.
- Direct Xianyu monitoring is not included in this release.
- No automatic reply logic is implemented; whether and how to respond is left to the agent's instructions.

## Uninstall

1. Remove / disable the plugin in DSH.
2. Remove the Windows task:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\dsh-watch-bot\uninstall-task.ps1" -TaskName 'DSH-WatchBot' -DataDir "$env:LOCALAPPDATA\dsh-watch-bot" -RemoveData
```

## License

MIT
