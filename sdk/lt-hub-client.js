/**
 * Zero-dependency Node.js / Electron client for LibreTranslate Local Hub.
 *
 * Features:
 * - Discovers running local hub via %LOCALAPPDATA%/LibreTranslateHub/endpoint.json
 * - Optional auto-wake via launcher when hub is installed but stopped
 * - Placeholder masking ({name}, {{var}}, %s)
 * - Write-through persistent JSON cache ({ key: { src, dst } })
 */

import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawn } from "node:child_process";

const PLACEHOLDER_RE = /(\{\{[^}]+\}\}|\{[^}]+\}|%\([^)]+\)[sdif]|%[sdif])/g;

function defaultEndpointPath() {
  if (process.env.LOCALAPPDATA) {
    return path.join(process.env.LOCALAPPDATA, "LibreTranslateHub", "endpoint.json");
  }
  return path.join(os.homedir(), ".local", "share", "LibreTranslateHub", "endpoint.json");
}

export function maskPlaceholders(text) {
  const tokens = [];
  const masked = text.replace(PLACEHOLDER_RE, (m) => {
    const idx = tokens.length;
    tokens.push(m);
    return `XPH${idx}X`;
  });
  return { masked, tokens };
}

export function unmaskPlaceholders(text, tokens) {
  let out = text;
  tokens.forEach((orig, idx) => {
    out = out.replace(new RegExp(`\\bXPH${idx}X\\b`, "gi"), () => orig);
  });
  return out;
}

export class LibreTranslateHubClient {
  constructor({ baseUrl = null, endpointFile = null, timeoutMs = 5000, cachePath = null } = {}) {
    this.endpointFile = endpointFile || defaultEndpointPath();
    this.baseUrl = baseUrl ? baseUrl.replace(/\/+$/, "") : null;
    this.timeoutMs = timeoutMs;
    this.cachePath = cachePath;
    this.cache = {};
    if (this.cachePath && fs.existsSync(this.cachePath)) {
      try {
        this.cache = JSON.parse(fs.readFileSync(this.cachePath, "utf8"));
      } catch {
        this.cache = {};
      }
    }
  }

  async isHealthy(url) {
    const target = (url || this.baseUrl || "http://127.0.0.1:5000").replace(/\/+$/, "");
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), 1500);
    try {
      const res = await fetch(`${target}/health`, { signal: ctrl.signal });
      return res.ok;
    } catch {
      return false;
    } finally {
      clearTimeout(timer);
    }
  }

  async discover({ autoWake = true, wakeWaitMs = 12000 } = {}) {
    if (this.baseUrl) return this.baseUrl;
    let meta = {};
    if (fs.existsSync(this.endpointFile)) {
      try {
        const raw = fs.readFileSync(this.endpointFile, "utf8").replace(/^\uFEFF/, "");
        meta = JSON.parse(raw);
      } catch {
        meta = {};
      }
    }
    let url = String(meta.url || "http://127.0.0.1:5000").replace(/\/+$/, "");
    if (await this.isHealthy(url)) {
      this.baseUrl = url;
      return url;
    }

    if (autoWake && meta.launcher && fs.existsSync(meta.launcher)) {
      const child = spawn("wscript.exe", [meta.launcher], { detached: true, stdio: "ignore" });
      child.unref();
      const deadline = Date.now() + wakeWaitMs;
      while (Date.now() < deadline) {
        await new Promise((r) => setTimeout(r, 500));
        if (fs.existsSync(this.endpointFile)) {
          try {
            const raw = fs.readFileSync(this.endpointFile, "utf8").replace(/^\uFEFF/, "");
            const refreshed = JSON.parse(raw);
            if (refreshed.url) url = String(refreshed.url).replace(/\/+$/, "");
          } catch {}
        }
        if (await this.isHealthy(url)) {
          this.baseUrl = url;
          return url;
        }
      }
    }
    this.baseUrl = url;
    return url;
  }

  saveCache() {
    if (!this.cachePath) return;
    fs.mkdirSync(path.dirname(this.cachePath), { recursive: true });
    const tmp = `${this.cachePath}.tmp`;
    fs.writeFileSync(tmp, JSON.stringify(this.cache, null, 2), "utf8");
    fs.renameSync(tmp, this.cachePath);
  }

  async translateBatch(texts, { source = "en", target = "ru", glossary = null, batchSize = 30 } = {}) {
    if (!texts.length) return [];
    const url = await this.discover();
    const maskedList = texts.map(maskPlaceholders);
    const out = [];

    for (let i = 0; i < maskedList.length; i += batchSize) {
      const chunk = maskedList.slice(i, i + batchSize);
      const ctrl = new AbortController();
      const timer = setTimeout(() => ctrl.abort(), this.timeoutMs);
      try {
        const body = { q: chunk.map((c) => c.masked), source, target, format: "text" };
        if (glossary) body.glossary = glossary;
        const res = await fetch(`${url}/translate`, {
          method: "POST",
          headers: { "Content-Type": "application/json; charset=utf-8" },
          body: JSON.stringify(body),
          signal: ctrl.signal,
        });
        if (!res.ok) throw new Error(`LibreTranslate HTTP ${res.status}`);
        const data = await res.json();
        const translated = data.translatedText || [];
        translated.forEach((tr, idx) => out.push(unmaskPlaceholders(tr, chunk[idx].tokens)));
      } finally {
        clearTimeout(timer);
      }
    }
    return out;
  }

  async translateDict(sourceDict, { source = "en", target = "ru", manualOverrides = {}, glossary = null } = {}) {
    const result = {};
    const missingKeys = [];
    const missingTexts = [];

    for (const [key, srcVal] of Object.entries(sourceDict)) {
      if (Object.prototype.hasOwnProperty.call(manualOverrides, key)) {
        result[key] = manualOverrides[key];
        continue;
      }
      const cached = this.cache[key];
      if (cached && cached.src === srcVal && typeof cached.dst === "string") {
        result[key] = cached.dst;
      } else {
        missingKeys.push(key);
        missingTexts.push(srcVal);
      }
    }

    if (missingKeys.length) {
      const translated = await this.translateBatch(missingTexts, { source, target, glossary });
      missingKeys.forEach((key, idx) => {
        result[key] = translated[idx];
        this.cache[key] = { src: missingTexts[idx], dst: translated[idx] };
      });
      this.saveCache();
    }
    return result;
  }
}
