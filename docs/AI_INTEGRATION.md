# AI Agent Integration Guide: Connecting Any App to LibreTranslate Local Hub

This document is a **machine-readable architectural contract** for AI coding agents and developers. Feed this file into your coding agent when making any desktop, web, Electron, or Python application multilingual via a single shared local LibreTranslate Hub.

---

## 1. Core Architectural Rules (Must Follow)

1. **One Shared Local Hub per Machine**:
   - Do **not** bundle a separate copy of LibreTranslate (~750 MB for `en<->ru`) inside every app.
   - Discover the shared service at runtime via `%LOCALAPPDATA%\LibreTranslateHub\endpoint.json` (Windows) or `~/.local/share/LibreTranslateHub/endpoint.json` (Linux/macOS).
   - If the hub is installed (`launcher` exists) but stopped (`running: false`), wake it once and wait for `GET /health` (`200 OK`).
   - If the hub is not installed on the machine, fall back gracefully to the app's bundled base locale (`en.json`) and offer a one-click install link to the Hub repository.

2. **Dual-State Localization (UI vs Dynamic Content)**:
   - **Static UI (`locales/{lang}.json`)**: Load from local disk in `0 ms` with zero network calls. Use `Intl.NumberFormat`, `Intl.DateTimeFormat`, and `Intl.PluralRules` for numbers, dates, and plurals.
   - **Dynamic Content**: Check local persistent cache first, then call the local Hub (`POST /translate`) with a strict timeout (`3-5 s`).

3. **Write-Through Persistent Cache (`0 ms` Repeat Hits)**:
   - Store translations permanently on disk as `{ "<key>": { "src": "<original>", "dst": "<translated>" } }`.
   - When `current_src === cached.src`, return `cached.dst` immediately without calling the API.
   - Re-translate **only** keys whose `src` changed or are missing.
   - **Manual overrides always win**: never overwrite human-edited translations with machine output.

4. **Batching & Placeholder Safety**:
   - Send independent UI keys as a **JSON array** (`q: ["Save", "Cancel", ...]`, batch size `20-50`), never concatenated with commas.
   - Mask format placeholders (`{count}`, `{{username}}`, `%s`, `%(name)s`) into `__PH0__`, `__PH1__` before translation and restore them afterward.
   - Pass domain terms and brand names via the `glossary` parameter so they are not mistranslated.

5. **Defensive UI Layout (+35% Expansion Buffer)**:
   - Cyrillic, German, and Spanish strings are often 25-35% longer than English.
   - Use `min-w-0` on flex/grid containers, `height: auto` on buttons, and avoid fixed pixel clipping.

6. **License Compliance (AGPLv3 vs Client Apps)**:
   - LibreTranslate Hub runs as a **separate local HTTP process/container** (AGPLv3 applies to the Hub fork itself).
   - Client applications communicate strictly over `http://127.0.0.1:<port>` using the thin SDK (`sdk/lt_hub_client.py` or `sdk/lt-hub-client.js`) and keep their own license.

---

## 2. Service Discovery Contract (`endpoint.json`)

```json
{
  "url": "http://127.0.0.1:5000",
  "host": "127.0.0.1",
  "port": 5000,
  "running": true,
  "pid": 12345,
  "languages": ["en", "ru"],
  "launcher": "path/to/start_tray.vbs",
  "updatedAt": "2026-12-07T12:00:00Z"
}
```

---

## 3. Ready-to-Use SDKs

Copy one zero-dependency file into your project:
- **Python**: `sdk/lt_hub_client.py`
- **JavaScript / Node.js / Electron**: `sdk/lt-hub-client.js`

### Python Example
```python
from pathlib import Path
from lt_hub_client import LibreTranslateHubClient

client = LibreTranslateHubClient(cache_path=Path("locales/cache_ru.json"))
ui_en = {
    "title": "Project Settings",
    "welcome": "Hello, {username}! You have {count} messages.",
    "save": "Save changes",
}
ui_ru = client.translate_dict(ui_en, source="en", target="ru")
```

### JavaScript / Electron Example
```js
import { LibreTranslateHubClient } from "./lt-hub-client.js";

const client = new LibreTranslateHubClient({ cachePath: "./locales/cache_ru.json" });
const uiRu = await client.translateDict(
  {
    title: "Project Settings",
    welcome: "Hello, {username}! You have {count} messages.",
    save: "Save changes",
  },
  { source: "en", target: "ru" }
);
```

---

## 4. Prompt Template for AI Agents in New Projects

Paste this block into your project's prompt or `AGENTS.md`:

```text
Integrate local offline internationalization using LibreTranslate Local Hub:
1. Read %LOCALAPPDATA%/LibreTranslateHub/endpoint.json to discover the running local hub URL (fallback http://127.0.0.1:5000).
2. Use the write-through persistent cache pattern ({ key: { src, dst } }) so UI strings are translated once in batches of 20-50 via POST /translate (q: [...]) and loaded in 0 ms afterward.
3. Mask placeholders ({var}, {{var}}, %s) before translation and restore them after.
4. Keep manual translations in higher priority than machine cache, and apply +35% width tolerance (min-w-0, auto-height buttons) to prevent layout overflow.
5. Never bundle LibreTranslate models inside this app; communicate over localhost HTTP only.
```
