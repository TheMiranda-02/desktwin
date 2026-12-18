import asyncio
import ctypes
import hashlib
import threading
from datetime import datetime, timezone

from winrt.windows.media.control import (
    GlobalSystemMediaTransportControlsSessionManager as Manager,
)
from winrt.windows.storage.streams import DataReader

KEYS = {"play": 0xB3, "next": 0xB0, "prev": 0xB1}

_cache_lock = threading.Lock()
_cover_cache = {"key": None, "id": None, "bytes": b"", "type": ""}


def press(key):
    ctypes.windll.user32.keybd_event(key, 0, 0, 0)
    ctypes.windll.user32.keybd_event(key, 0, 2, 0)


def get_cover():
    with _cache_lock:
        return _cover_cache["bytes"], _cover_cache["type"]


def _set_cover(key, data, content_type):
    cover_id = hashlib.sha1(data).hexdigest()[:12] if data else None
    with _cache_lock:
        _cover_cache["key"] = key
        _cover_cache["id"] = cover_id
        _cover_cache["bytes"] = data
        _cover_cache["type"] = content_type
    return cover_id


async def _read_thumbnail(thumb):
    if thumb is None:
        return b"", ""
    stream = await thumb.open_read_async()
    try:
        content_type = stream.content_type or "image/png"
        reader = DataReader(stream)
        try:
            chunks = []
            while True:
                loaded = await reader.load_async(65536)
                if loaded == 0:
                    break
                buf = bytearray(loaded)
                reader.read_bytes(buf)
                chunks.append(buf)
            return b"".join(chunks), content_type
        finally:
            reader.close()
    finally:
        stream.close()


async def _read():
    session = (await Manager.request_async()).get_current_session()
    if session is None:
        _set_cover(None, b"", "")
        return {}
    info = await session.try_get_media_properties_async()
    if info is None:
        _set_cover(None, b"", "")
        return {}
    timeline = session.get_timeline_properties()
    playing = int(session.get_playback_info().playback_status) == 4
    position = timeline.position.total_seconds()
    duration = timeline.end_time.total_seconds()
    if playing and timeline.last_updated_time.year > 1970:
        elapsed = datetime.now(timezone.utc) - timeline.last_updated_time
        position += elapsed.total_seconds()

    track_key = (info.title, info.artist, info.album_title)
    with _cache_lock:
        cached_key = _cover_cache["key"]
        cached_id = _cover_cache["id"]
    if track_key != cached_key or (info.thumbnail is not None and cached_id is None):
        data, content_type = await _read_thumbnail(info.thumbnail)
        cover_id = _set_cover(track_key, data, content_type)
    else:
        cover_id = cached_id

    return {
        "title": info.title,
        "artist": info.artist,
        "playing": playing,
        "position": max(0, min(position, duration)),
        "duration": duration,
        "cover": cover_id,
    }


def now_playing():
    try:
        return asyncio.run(_read())
    except Exception as error:
        print("Multimedia:", error)
        return {}