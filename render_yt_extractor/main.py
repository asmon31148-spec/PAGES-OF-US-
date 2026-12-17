import asyncio
import base64
import json
import os
import time
from typing import Any, Dict, Optional

from fastapi import FastAPI, Header, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware

app = FastAPI(title="Pages of Us Media Extractor")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET"],
    allow_headers=["*"],
)

EXTRACTOR_TOKEN = os.environ.get("EXTRACTOR_TOKEN", "").strip()
_COOKIES_PATH = "/tmp/yt_cookies.txt"
_COOKIES_B64 = os.environ.get("YTDLP_COOKIES_B64", "").strip()
if _COOKIES_B64:
    try:
        with open(_COOKIES_PATH, "wb") as _f:
            _f.write(base64.b64decode(_COOKIES_B64))
    except Exception:
        pass
_CACHE: Dict[str, tuple[float, Dict[str, Any]]] = {}
_CACHE_TTL_SEC = 1800  # 30 minutes


def _check_auth(x_extractor_token: Optional[str]) -> None:
    if EXTRACTOR_TOKEN and x_extractor_token != EXTRACTOR_TOKEN:
        raise HTTPException(status_code=401, detail="Unauthorized")


async def _extract_info(video_id: str) -> Dict[str, Any]:
    now = time.time()
    cached = _CACHE.get(video_id)
    if cached and (now - cached[0]) < _CACHE_TTL_SEC:
        return cached[1]

    url = f"https://www.youtube.com/watch?v={video_id}"
    cmd = [
        "yt-dlp",
        "--dump-single-json",
        "--no-warnings",
        "--no-playlist",
        "--skip-download",
        "--extractor-args",
        "youtube:player_client=ios,android_vr,web",
    ]
    if os.path.exists(_COOKIES_PATH) and os.path.getsize(_COOKIES_PATH) > 0:
        cmd.extend(["--cookies", _COOKIES_PATH])
    cmd.append(url)
    proc = await asyncio.create_subprocess_exec(
        *cmd,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    try:
        stdout, stderr = await asyncio.wait_for(proc.communicate(), timeout=20.0)
    except asyncio.TimeoutError:
        proc.kill()
        raise HTTPException(status_code=504, detail="Extractor timed out")

    if proc.returncode != 0 or not stdout:
        err = stderr.decode("utf-8", errors="ignore")[:300]
        raise HTTPException(status_code=502, detail=f"Extraction failed: {err}")

    info = json.loads(stdout.decode("utf-8"))
    _CACHE[video_id] = (now, info)
    return info


@app.get("/health")
async def health() -> Dict[str, Any]:
    return {"ok": True}


@app.get("/audio")
async def get_audio(
    id: str = Query(..., min_length=6, max_length=20),
    x_extractor_token: Optional[str] = Header(default=None),
) -> Dict[str, Any]:
    _check_auth(x_extractor_token)
    info = await _extract_info(id.strip())

    formats = info.get("formats") or []
    audio_only = [
        f for f in formats
        if f.get("vcodec") == "none" and f.get("acodec") not in (None, "none") and f.get("url")
    ]
    # Prefer m4a/mp4a for Android MediaPlayer compatibility, highest abr first
    audio_only.sort(
        key=lambda f: (
            1 if (f.get("ext") == "m4a" or "mp4a" in str(f.get("acodec", ""))) else 0,
            f.get("abr") or 0,
        ),
        reverse=True,
    )

    best = audio_only[0] if audio_only else None
    if not best:
        # Fallback to any format with audio
        with_audio = [
            f for f in formats
            if f.get("acodec") not in (None, "none") and f.get("url")
        ]
        if not with_audio:
            raise HTTPException(status_code=404, detail="No playable audio stream found")
        best = with_audio[-1]

    return {
        "id": id,
        "title": info.get("title") or "",
        "artist": info.get("uploader") or info.get("channel") or "",
        "durationSeconds": int(info.get("duration") or 0),
        "thumbnail": info.get("thumbnail") or "",
        "url": best["url"],
        "ext": best.get("ext") or "m4a",
        "headers": best.get("http_headers") or {},
    }


@app.get("/video")
async def get_video(
    id: str = Query(..., min_length=6, max_length=20),
    x_extractor_token: Optional[str] = Header(default=None),
) -> Dict[str, Any]:
    _check_auth(x_extractor_token)
    info = await _extract_info(id.strip())

    formats = info.get("formats") or []
    muxed = [
        f for f in formats
        if f.get("vcodec") not in (None, "none")
        and f.get("acodec") not in (None, "none")
        and f.get("url")
        and f.get("ext") in ("mp4", "webm")
    ]
    muxed.sort(key=lambda f: (1 if f.get("ext") == "mp4" else 0, f.get("height") or 0), reverse=True)

    return {
        "id": id,
        "title": info.get("title") or "",
        "durationSeconds": int(info.get("duration") or 0),
        "streams": [
            {
                "url": f["url"],
                "height": int(f.get("height") or 360),
                "quality": f.get("format_note") or f"{f.get('height') or 360}p",
                "headers": f.get("http_headers") or {},
            }
            for f in muxed[:4]
        ],
    }
