import asyncio
import ctypes
from datetime import datetime, timezone

from winrt.windows.media.control import (
    GlobalSystemMediaTransportControlsSessionManager as Manager,
)

KEYS = {"play": 0xB3, "next": 0xB0, "prev": 0xB1}


def press(key):
    ctypes.windll.user32.keybd_event(key, 0, 0, 0)
    ctypes.windll.user32.keybd_event(key, 0, 2, 0)


async def _read():
    session = (await Manager.request_async()).get_current_session()
    if session is None:
        return {}
    info = await session.try_get_media_properties_async()
    timeline = session.get_timeline_properties()
    playing = int(session.get_playback_info().playback_status) == 4
    position = timeline.position.total_seconds()
    duration = timeline.end_time.total_seconds()
    if playing and timeline.last_updated_time.year > 1970:
        elapsed = datetime.now(timezone.utc) - timeline.last_updated_time
        position += elapsed.total_seconds()
    return {
        "title": info.title,
        "artist": info.artist,
        "playing": playing,
        "position": max(0, min(position, duration)),
        "duration": duration,
    }


def now_playing():
    try:
        return asyncio.run(_read())
    except Exception as error:
        print("Multimedia:", error)
        return {}