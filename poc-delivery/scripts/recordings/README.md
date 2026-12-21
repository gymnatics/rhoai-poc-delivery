# Recorder

Records 1080p fallback videos of UI steps with Playwright + the Chrome DevTools screencast: caption bar, real-time
stopwatch, fast-forward badge for waits, click highlight; blank-white loading stretches are cut automatically.

```bash
cd recordings && npm install && npx playwright install chromium   # once (copy this folder into the PoC as recordings/)
export DASH_URL=https://rh-ai.apps.cluster.example.com CONSOLE_URL=https://console-openshift-console.apps.cluster.example.com
export ADMIN_PASSWORD=...                                          # read from env, never hard-coded
node example.mjs                                                   # -> out/EXAMPLE.mp4
```

API in `lib.mjs`: `start(name)`, `login(page, user, password[, url])` (Keycloak form), `caption(page, text, holdMs)`,
`startStopwatch(page)`, `fastForward(rec, page, factor)` / `normalSpeed(rec, page)`, `oc(...args)` (tolerant `oc`
wrapper), `finish(rec, name)` (encodes H.264 crf 16, trims blank stretches unless `NO_TRIM=1`, removes working files
unless `KEEP_FRAMES=1`).

Checks before accepting a video: contact sheet (`ffmpeg -i out/X.mp4 -vf "fps=1/4,scale=560:-1,tile=6x4" -frames:v 1 sheet.png`),
captions still true, charts drawn, no needless scrolling, waits fast-forwarded with the badge visible.
