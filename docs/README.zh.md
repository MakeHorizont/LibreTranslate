<div align="center">

<img src="assets/banner.jpg" alt="LibreTranslate Local Hub 横幅" width="100%" />

# LibreTranslate Local Hub

**为您的所有桌面、Web 和命令行应用提供统一的 100% 离线本地翻译中心。**

[English](../README.md) | [Русский](README.ru.md) | [Deutsch](README.de.md) | [Español](README.es.md) | [中文](README.zh.md)

</div>

---

## 核心特性

基于开源的 [LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) 与 [Argos Translate](https://github.com/argosopentech/argos-translate)，本分支将其改造为**系统级共享离线翻译中心**：

- **一个引擎服务所有应用** - 仅需安装一次（`en <-> ru` 约 745 MB），本机所有 Python、Node.js、Electron 或 Web 应用通过 `%LOCALAPPDATA%\LibreTranslateHub\endpoint.json` 自动发现并连接。
- **Windows 一键托盘启动 + 动态桌面图标** - 无控制台黑窗、单实例互斥锁、自动寻找空闲端口，桌面快捷方式图标随状态动态切换（**蓝色** = 运行中，**红色** = 已停止）。
- **长列表防重复循环保护** - 自动识别逗号或分号分隔的长术语列表并逐项独立翻译，彻底消除解码器重复循环问题。
- **零依赖 SDK + AI 代理接入指南** - 内置 `sdk/lt_hub_client.py` 与 `sdk/lt-hub-client.js`，提供 `0 ms` 持久化缓存、占位符保护（`{username}`、`%s`）以及 [AI_INTEGRATION.md](AI_INTEGRATION.md)。
- **Kiri / Podman 安全加固容器** - 多阶段 `deploy/Containerfile`（`non-root`、`tini`、`read_only`、`cap_drop: ALL`），无需 Docker Desktop。

<div align="center">
  <img src="assets/demo.gif" alt="LibreTranslate Local Hub 工作流演示" width="860" />
</div>

<div align="center">
  <img src="assets/tray-states.png" alt="动态托盘与桌面图标状态" width="860" />
</div>

## 快速开始 (Windows)

```powershell
git clone -b hub https://github.com/MakeHorizont/LibreTranslate.git
cd LibreTranslate
uv venv --python 3.12 .venv
uv pip install --python .venv\Scripts\python.exe -e .
pwsh -NoProfile -ExecutionPolicy Bypass -File .\tray\install_shortcut.ps1
.\start.bat
```

无 Docker Desktop 容器启动方式：
```powershell
kiri daemon
.\deploy\kiri_up.bat
```

## 开源协议

基于 [GNU AGPLv3](../LICENSE) 发布。通过本机 `localhost` HTTP API 与其通信的客户端应用程序保留各自独立协议。
