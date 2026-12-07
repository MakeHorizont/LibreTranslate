<div align="center">

<img src="assets/banner.jpg" alt="Banner de LibreTranslate Local Hub" width="100%" />

# LibreTranslate Local Hub

**Un único motor de traducción local 100% offline compartido por todas tus aplicaciones de escritorio, web y CLI.**

[English](../README.md) | [Русский](README.ru.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [中文](README.zh.md)

</div>

---

## Características principales

Construido sobre [LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) y [Argos Translate](https://github.com/argosopentech/argos-translate), este fork convierte el servidor en un **hub local compartido**:

- **Un solo motor para todas tus apps** - Se instala una vez (~745 MB para `en <-> ru`) y cualquier app en Python, Node.js, Electron o Web se conecta automáticamente mediante `%LOCALAPPDATA%\LibreTranslateHub\endpoint.json`.
- **Bandeja de sistema en 1 clic e icono dinámico** - Sin ventanas de consola, bloqueo de instancia única, selección automática de puerto e icono de escritorio dinámico (**Azul** = activo, **Rojo** = detenido).
- **Protección contra bucles en listas largas** - Detecta automáticamente listas extensas separadas por comas o punto y coma y traduce cada elemento de forma independiente.
- **SDKs sin dependencias + Guía para agentes de IA** - Incluye `sdk/lt_hub_client.py`, `sdk/lt-hub-client.js` con caché persistente de `0 ms`, protección de marcadores (`{username}`, `%s`) y [AI_INTEGRATION.md](AI_INTEGRATION.md).
- **Contenedor endurecido para Kiri / Podman** - `deploy/Containerfile` multi-etapa (`non-root`, `tini`, `read_only`, `cap_drop: ALL`) sin Docker Desktop.

<div align="center">
  <img src="assets/demo.gif" alt="Demostración de LibreTranslate Local Hub" width="860" />
</div>

<div align="center">
  <img src="assets/tray-states.png" alt="Estados dinámicos del icono" width="860" />
</div>

## Inicio rápido (Windows)

```powershell
git clone -b hub https://github.com/MakeHorizont/LibreTranslate.git
cd LibreTranslate
uv venv --python 3.12 .venv
uv pip install --python .venv\Scripts\python.exe -e .
pwsh -NoProfile -ExecutionPolicy Bypass -File .\tray\install_shortcut.ps1
.\start.bat
```

Ejecución en contenedor sin Docker Desktop:
```powershell
kiri daemon
.\deploy\kiri_up.bat
```

## Licencia

[GNU AGPLv3](../LICENSE). Las aplicaciones cliente que se comunican por HTTP en `localhost` conservan su propia licencia.
