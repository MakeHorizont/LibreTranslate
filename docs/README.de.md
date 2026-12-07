<div align="center">

<img src="assets/banner.jpg" alt="LibreTranslate Local Hub Banner" width="100%" />

# LibreTranslate Local Hub

**Eine gemeinsame, 100% offline lokale Übersetzungs-Engine für alle Ihre Desktop-, Web- und CLI-Anwendungen.**

[English](../README.md) | [Русский](README.ru.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [中文](README.zh.md)

</div>

---

## Highlights

Basierend auf [LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) und [Argos Translate](https://github.com/argosopentech/argos-translate) verwandelt dieser Fork den Server in einen **systemweiten Offline-Übersetzungs-Hub**:

- **Eine Engine für alle Apps** - Einmal installieren (~745 MB für `en <-> ru`); jede Python-, Node.js-, Electron- oder Web-App entdeckt den Dienst automatisch über `%LOCALAPPDATA%\LibreTranslateHub\endpoint.json`.
- **1-Klick Windows System Tray & Dynamisches Icon** - Kein Konsolenfenster, Single-Instance-Sperre, automatische Portwahl und dynamisches Desktop-Symbol (**Blau** = aktiv, **Rot** = gestoppt).
- **Anti-Loop-Schutz für lange Listen** - Lange kommagetrennte Begriffslisten werden automatisch in unabhängige Elemente aufgeteilt und ohne Wiederholungsschleifen übersetzt.
- **Zero-Dependency SDKs & KI-Integrationsleitfaden** - `sdk/lt_hub_client.py`, `sdk/lt-hub-client.js` mit dauerhaftem `0 ms`-Cache, Platzhalterschutz (`{username}`, `%s`) und [AI_INTEGRATION.md](AI_INTEGRATION.md).
- **Gehärteter Kiri / Podman Container** - Multi-Stage `deploy/Containerfile` (`non-root`, `tini`, `read_only`, `cap_drop: ALL`) ohne Docker Desktop.

<div align="center">
  <img src="assets/demo.gif" alt="LibreTranslate Local Hub Demo" width="860" />
</div>

<div align="center">
  <img src="assets/tray-states.png" alt="Tray und Desktop-Icon Status" width="860" />
</div>

## Schnellstart (Windows)

```powershell
git clone -b hub https://github.com/MakeHorizont/LibreTranslate.git
cd LibreTranslate
uv venv --python 3.12 .venv
uv pip install --python .venv\Scripts\python.exe -e .
pwsh -NoProfile -ExecutionPolicy Bypass -File .\tray\install_shortcut.ps1
.\start.bat
```

Container-Start ohne Docker Desktop:
```powershell
kiri daemon
.\deploy\kiri_up.bat
```

## Lizenz

[GNU AGPLv3](../LICENSE). Client-Anwendungen, die ausschließlich über lokales HTTP kommunizieren, behalten ihre eigene Lizenz.
