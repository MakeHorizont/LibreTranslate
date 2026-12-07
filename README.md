<div align="center">

<img src="docs/assets/banner.jpg" alt="LibreTranslate Local Hub Banner" width="100%" />

# LibreTranslate Local Hub

**One shared, 100% offline local translation engine for all your desktop, web, and CLI applications.**

[English](README.md) | [Русский](docs/README.ru.md) | [Deutsch](docs/README.de.md) | [Español](docs/README.es.md) | [中文](docs/README.zh.md)

[![License: AGPLv3](https://img.shields.io/badge/License-AGPLv3-blue.svg)](LICENSE)
[![Python 3.8-3.13](https://img.shields.io/badge/Python-3.8%20--%203.13-3776AB.svg)](pyproject.toml)
[![Offline Local-First](https://img.shields.io/badge/Mode-100%25%20Offline-10b981.svg)](#architecture)
[![Kiri / Podman](https://img.shields.io/badge/Containers-Kiri%20%2F%20Podman-8b5cf6.svg)](deploy/compose.kiri.yml)

</div>

---

## Why This Fork?

Built on top of the open-source [LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) and [Argos Translate](https://github.com/argosopentech/argos-translate) engine, **LibreTranslate Local Hub** turns a standalone translation server into a **shared OS-level translation hub** that makes any of your applications multilingual out of the box:

- **One Engine for All Your Apps** - Install once (~745 MB for `en <-> ru`), and every Python, Node.js, Electron, or Web app on the machine connects automatically via `%LOCALAPPDATA%\LibreTranslateHub\endpoint.json`.
- **1-Click Windows System Tray & Dynamic Desktop Icon** - Zero console windows, single-instance lock, automatic free-port selection, and a desktop icon that turns **blue** when running and **red** when stopped.
- **Anti-Loop Smart List Guard** - Paste long comma- or semicolon-separated lists of 50+ terms into the Web UI or API without triggering OpenNMT beam-search repetition loops.
- **Zero-Dependency SDKs + AI Agent Guide** - Drop-in `sdk/lt_hub_client.py` and `sdk/lt-hub-client.js` with persistent `0 ms` disk caching, placeholder protection (`{username}`, `{{count}}`, `%s`), and auto-wake support.
- **Hardened Kiri / Podman Container** - Multi-stage `deploy/Containerfile` (`non-root`, `tini`, `read_only`, `cap_drop: ALL`) with no Docker Desktop required.

---

## Live Workflow Demo

<div align="center">
  <img src="docs/assets/demo.gif" alt="LibreTranslate Local Hub Workflow Demo" width="860" />
</div>

### Dynamic Desktop Shortcut & System Tray Status

<div align="center">
  <img src="docs/assets/tray-states.png" alt="Dynamic Tray and Desktop Shortcut States" width="860" />
</div>

---

## Architecture

```mermaid
flowchart LR
    A["App A (Python)"] --> E["endpoint.json Discovery"]
    B["App B (Electron / JS)"] --> E
    C["App C (Web / CLI)"] --> E
    E --> H["LibreTranslate Local Hub\nhttp://127.0.0.1:5000"]
    H --> G["Smart List Guard\n+ Argos / CTranslate2"]
    A -. "0 ms repeat hits" .-> CA["Local Persistent Cache"]
    B -. "0 ms repeat hits" .-> CB["Local Persistent Cache"]
```

---

## Quick Start (Windows)

### 1. Clone and Install Dependencies
```powershell
git clone -b hub https://github.com/MakeHorizont/LibreTranslate.git
cd LibreTranslate
uv venv --python 3.12 .venv
uv pip install --python .venv\Scripts\python.exe -e .
```

### 2. Launch in 1 Click (System Tray + Dynamic Desktop Icon)
```powershell
# Create Desktop shortcut with dynamic Red/Blue icon (add -AutoStart for Windows Startup)
pwsh -NoProfile -ExecutionPolicy Bypass -File .\tray\install_shortcut.ps1

# Start the hidden Tray App
.\start.bat
```
- **Double-click** the tray icon to open the Web UI (`http://127.0.0.1:5000`).
- **Left/Right-click** the tray icon for status, Copy API URL, Logs, Restart, or Exit.
- Need console output for debugging? Run `.\start.bat --console`.

### 3. Alternative: Hardened Container (Kiri / Podman, No Docker Desktop)
```powershell
kiri daemon
.\deploy\kiri_up.bat
```
Or with Podman:
```bash
podman compose -f deploy/compose.kiri.yml up -d --build
```

---

## Connect Your Applications (SDK & AI Agents)

Give [docs/AI_INTEGRATION.md](docs/AI_INTEGRATION.md) to your AI coding agent when starting a new project, or drop one zero-dependency client file into your codebase:

### Python (`sdk/lt_hub_client.py`)
```python
from pathlib import Path
from sdk.lt_hub_client import LibreTranslateHubClient

client = LibreTranslateHubClient(cache_path=Path("locales/cache_ru.json"))
ui_ru = client.translate_dict(
    {"title": "Settings", "welcome": "Hello, {username}!"},
    source="en",
    target="ru",
)
```

### JavaScript / Electron (`sdk/lt-hub-client.js`)
```js
import { LibreTranslateHubClient } from "./sdk/lt-hub-client.js";

const client = new LibreTranslateHubClient({ cachePath: "./locales/cache_ru.json" });
const uiRu = await client.translateDict(
  { title: "Settings", welcome: "Hello, {username}!" },
  { source: "en", target: "ru" }
);
```

---

## Supported Translation Modes

| Mode | Endpoint | Details |
| :--- | :--- | :--- |
| **Single & Batch Text** | `POST /translate` | String or array (`q: [...]`), `format: "text"` or `"html"`, `alternatives`, `glossary`, `source: "auto"` |
| **Long Term Lists** | `POST /translate` | Automatic list detection & independent item translation (prevents repetition loops) |
| **Document Files** | `POST /translate_file` | `.txt`, `.html`, `.srt`, `.pdf`, `.docx`, `.pptx`, `.odt`, `.odp`, `.epub` |
| **Language Detection** | `POST /detect` | Offline language identification with confidence score |

---

## Credits & License

Powered by [LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) and [Argos Translate](https://github.com/argosopentech/argos-translate).  
Licensed under [GNU Affero General Public License v3 (AGPLv3)](LICENSE). Client apps communicating with the Hub strictly over localhost HTTP keep their own license.
