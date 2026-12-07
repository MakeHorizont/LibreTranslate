"""Zero-dependency Python client for LibreTranslate Local Hub.

Features:
- Automatic service discovery via %LOCALAPPDATA%/LibreTranslateHub/endpoint.json
- Optional auto-wake if the local hub is installed but currently stopped
- Placeholder masking ({name}, {{var}}, %s, %(key)s) so MT never corrupts format tokens
- Write-through persistent JSON cache ({ key: { src, dst } }) with 0 ms hits
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Dict, List, Optional, Tuple

PLACEHOLDER_RE = re.compile(r"(\{\{[^}]+\}\}|\{[^}]+\}|%\([^)]+\)[sdif]|%[sdif])")


def _default_endpoint_path() -> Path:
    local_app_data = os.environ.get("LOCALAPPDATA")
    if local_app_data:
        return Path(local_app_data) / "LibreTranslateHub" / "endpoint.json"
    return Path.home() / ".local" / "share" / "LibreTranslateHub" / "endpoint.json"


def mask_placeholders(text: str) -> Tuple[str, List[str]]:
    tokens: List[str] = []

    def _repl(match: re.Match) -> str:
        idx = len(tokens)
        tokens.append(match.group(0))
        return f"XPH{idx}X"

    return PLACEHOLDER_RE.sub(_repl, text), tokens


def unmask_placeholders(text: str, tokens: List[str]) -> str:
    for idx, original in enumerate(tokens):
        text = re.sub(rf"\bXPH{idx}X\b", lambda _: original, text, flags=re.IGNORECASE)
    return text


class LibreTranslateHubClient:
    def __init__(
        self,
        base_url: Optional[str] = None,
        endpoint_file: Optional[Path] = None,
        timeout: float = 5.0,
        cache_path: Optional[Path] = None,
    ) -> None:
        self.endpoint_file = Path(endpoint_file) if endpoint_file else _default_endpoint_path()
        self.base_url = base_url.rstrip("/") if base_url else None
        self.timeout = timeout
        self.cache_path = Path(cache_path) if cache_path else None
        self._cache: Dict[str, Dict[str, str]] = {}
        if self.cache_path and self.cache_path.exists():
            try:
                self._cache = json.loads(self.cache_path.read_text(encoding="utf-8"))
            except Exception:
                self._cache = {}

    def discover(self, auto_wake: bool = True, wake_wait_sec: float = 12.0) -> str:
        if self.base_url:
            return self.base_url

        meta = {}
        if self.endpoint_file.exists():
            try:
                meta = json.loads(self.endpoint_file.read_text(encoding="utf-8-sig"))
            except Exception:
                meta = {}

        url = str(meta.get("url") or "http://127.0.0.1:5000").rstrip("/")
        if self.is_healthy(url):
            self.base_url = url
            return url

        launcher = meta.get("launcher")
        if auto_wake and launcher and Path(launcher).exists():
            subprocess.Popen(["wscript.exe", str(launcher)], close_fds=True)
            deadline = time.time() + wake_wait_sec
            while time.time() < deadline:
                time.sleep(0.5)
                if self.endpoint_file.exists():
                    try:
                        refreshed = json.loads(self.endpoint_file.read_text(encoding="utf-8-sig"))
                        url = str(refreshed.get("url") or url).rstrip("/")
                    except Exception:
                        pass
                if self.is_healthy(url):
                    self.base_url = url
                    return url

        self.base_url = url
        return url

    def is_healthy(self, url: Optional[str] = None) -> bool:
        target = (url or self.base_url or "http://127.0.0.1:5000").rstrip("/")
        try:
            with urllib.request.urlopen(f"{target}/health", timeout=1.5) as resp:
                return resp.status == 200
        except Exception:
            return False

    def _save_cache(self) -> None:
        if not self.cache_path:
            return
        self.cache_path.parent.mkdir(parents=True, exist_ok=True)
        tmp = self.cache_path.with_suffix(self.cache_path.suffix + ".tmp")
        tmp.write_text(json.dumps(self._cache, ensure_ascii=False, indent=2), encoding="utf-8")
        tmp.replace(self.cache_path)

    def translate_batch(
        self,
        texts: List[str],
        source: str = "en",
        target: str = "ru",
        glossary: Optional[Dict[str, str]] = None,
        batch_size: int = 30,
    ) -> List[str]:
        if not texts:
            return []
        url = self.discover()
        masked_items = [mask_placeholders(t) for t in texts]
        out: List[str] = []

        for i in range(0, len(masked_items), batch_size):
            chunk = masked_items[i : i + batch_size]
            payload = {
                "q": [m for m, _ in chunk],
                "source": source,
                "target": target,
                "format": "text",
            }
            if glossary:
                payload["glossary"] = glossary
            req = urllib.request.Request(
                f"{url}/translate",
                data=json.dumps(payload).encode("utf-8"),
                headers={"Content-Type": "application/json; charset=utf-8"},
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=self.timeout) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            translated = data.get("translatedText", [])
            for tr, (_, tokens) in zip(translated, chunk):
                out.append(unmask_placeholders(tr, tokens))

        return out

    def translate_dict(
        self,
        source_dict: Dict[str, str],
        source: str = "en",
        target: str = "ru",
        manual_overrides: Optional[Dict[str, str]] = None,
        glossary: Optional[Dict[str, str]] = None,
    ) -> Dict[str, str]:
        """Translate a UI dictionary with write-through persistent cache.

        Only missing or modified source strings are sent to LibreTranslate.
        Manual overrides always take precedence and are never overwritten.
        """
        manual = manual_overrides or {}
        result: Dict[str, str] = {}
        missing_keys: List[str] = []
        missing_texts: List[str] = []

        for key, src_val in source_dict.items():
            if key in manual:
                result[key] = manual[key]
                continue
            cached = self._cache.get(key)
            if cached and cached.get("src") == src_val and "dst" in cached:
                result[key] = cached["dst"]
            else:
                missing_keys.append(key)
                missing_texts.append(src_val)

        if missing_keys:
            translated = self.translate_batch(
                missing_texts, source=source, target=target, glossary=glossary
            )
            for key, src_val, dst_val in zip(missing_keys, missing_texts, translated):
                result[key] = dst_val
                self._cache[key] = {"src": src_val, "dst": dst_val}
            self._save_cache()

        return result
