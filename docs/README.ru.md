<div align="center">

<img src="assets/banner.jpg" alt="Баннер LibreTranslate Local Hub" width="100%" />

# LibreTranslate Local Hub

**Единый 100% офлайн-движок локального перевода для всех ваших десктопных, веб- и CLI-программ.**

[English](../README.md) | [Русский](README.ru.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [中文](README.zh.md)

[![License: AGPLv3](https://img.shields.io/badge/License-AGPLv3-blue.svg)](../LICENSE)
[![Python 3.8-3.13](https://img.shields.io/badge/Python-3.8%20--%203.13-3776AB.svg)](../pyproject.toml)
[![Offline Local-First](https://img.shields.io/badge/Mode-100%25%20Offline-10b981.svg)](#архитектура)
[![Kiri / Podman](https://img.shields.io/badge/Containers-Kiri%20%2F%20Podman-8b5cf6.svg)](../deploy/compose.kiri.yml)

</div>

---

## Зачем нужен этот форк?

На базе открытого [LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) и [Argos Translate](https://github.com/argosopentech/argos-translate) создан **общий локальный хаб переводов**, который превращает любое ваше приложение в мультиязычное без облачных ключей и подписок:

- **Один движок на все программы** - ставится один раз (~745 МБ для пары `en <-> ru`), а любые ваши Python-, Node.js-, Electron- или веб-программы автоматически находят его через `%LOCALAPPDATA%\LibreTranslateHub\endpoint.json`.
- **Запуск в системный трей в 1 клик + динамическая иконка** - без висящего окна консоли, защита от повторного запуска (mutex), автоподбор свободного порта и ярлык на Рабочем столе: **синий**, когда сервис работает, и **красный**, когда остановлен.
- **Защита длинных списков от зацикливания** - можно вставлять списки из 50+ слов через запятую прямо в Web UI или API: бэкенд сам разобьет их на независимые элементы и переведет без петель повторения.
- **Готовые SDK без зависимостей + гайд для ИИ-агентов** - файлы `sdk/lt_hub_client.py` и `sdk/lt-hub-client.js` с перманентным кэшем (`0 ms` на повторный запуск), защитой плейсхолдеров (`{username}`, `{{count}}`, `%s`) и автоподъемом сервиса.
- **Упрочненный контейнер под Kiri / Podman** - multi-stage `deploy/Containerfile` (`non-root`, `tini`, `read_only`, `cap_drop: ALL`) без Docker Desktop.

---

## Демонстрация работы

<div align="center">
  <img src="assets/demo.gif" alt="Демонстрация LibreTranslate Local Hub" width="860" />
</div>

### Динамическая иконка ярлыка и системного трея

<div align="center">
  <img src="assets/tray-states.png" alt="Состояния иконки в трее и на Рабочем столе" width="860" />
</div>

---

## Архитектура

```mermaid
flowchart LR
    A["Программа A (Python)"] --> E["Обнаружение endpoint.json"]
    B["Программа B (Electron / JS)"] --> E
    C["Программа C (Web / CLI)"] --> E
    E --> H["LibreTranslate Local Hub\nhttp://127.0.0.1:5000"]
    H --> G["Защита списков\n+ Argos / CTranslate2"]
    A -. "0 ms из кэша" .-> CA["Перманентный кэш"]
    B -. "0 ms из кэша" .-> CB["Перманентный кэш"]
```

---

## Быстрый старт (Windows)

### 1. Клонирование и установка окружения
```powershell
git clone -b hub https://github.com/MakeHorizont/LibreTranslate.git
cd LibreTranslate
uv venv --python 3.12 .venv
uv pip install --python .venv\Scripts\python.exe -e .
```

### 2. Запуск в 1 клик (Трей + Ярлык на Рабочем столе)
```powershell
# Создать ярлык на Рабочем столе с динамической иконкой (добавьте -AutoStart для автозагрузки)
pwsh -NoProfile -ExecutionPolicy Bypass -File .\tray\install_shortcut.ps1

# Запустить фоновый сервис в трей
.\start.bat
```
- **Двойной клик** по иконке в трее открывает Web UI (`http://127.0.0.1:5000`).
- **Левый/правый клик** открывает меню: статус, копирование URL API, логи, перезапуск, выход.
- Для отладки в консоли используйте `.\start.bat --console`.

### 3. Альтернатива: контейнер Kiri / Podman (без Docker Desktop)
```powershell
kiri daemon
.\deploy\kiri_up.bat
```
Или через Podman:
```bash
podman compose -f deploy/compose.kiri.yml up -d --build
```

---

## Подключение ваших программ и инструкция для нейросетей

Передайте файл [AI_INTEGRATION.md](AI_INTEGRATION.md) вашему ИИ-агенту при разработке нового проекта или подключите готовый клиент без внешних зависимостей:

- **Python**: `sdk/lt_hub_client.py`
- **JavaScript / Electron**: `sdk/lt-hub-client.js`

---

## Поддерживаемые виды перевода

| Режим | Эндпоинт | Возможности |
| :--- | :--- | :--- |
| **Текст и пакеты (batch)** | `POST /translate` | Строка или массив (`q: [...]`), `text`/`html`, `alternatives`, `glossary`, `source: "auto"` |
| **Длинные списки терминов** | `POST /translate` | Автоопределение плоских списков и независимый перевод каждого элемента |
| **Перевод файлов** | `POST /translate_file` | `.txt`, `.html`, `.srt`, `.pdf`, `.docx`, `.pptx`, `.odt`, `.odp`, `.epub` |
| **Определение языка** | `POST /detect` | Локальное определение языка текста |

---

## Лицензия

Основано на [LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) и [Argos Translate](https://github.com/argosopentech/argos-translate).  
Лицензия хаба: [GNU AGPLv3](../LICENSE). Ваши приложения, общающиеся с хабом по локальному HTTP API, сохраняют собственную лицензию.
