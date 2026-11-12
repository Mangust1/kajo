#!/usr/bin/python3
"""Spotify Soloist -> Kajo state file.

Soloist (Spotify's headless client) pushes a `playback_state` JSON on every change over its local
WebSocket API. Kajo and the SketchyBar music item read `~/.config/kajo/spotifyd-state.json`, the
merged-env file spotifyd's onevent hook used to write. This turns one into the other so neither
reader has to change: playing -> PLAYER_EVENT start, paused -> pause, nothing loaded -> stop.
It never writes `sessiondisconnected`: Soloist reconnects by itself, there is nothing for Kajo to heal.

Run: soloist-bridge.py            (loops forever over `soloist ctl trace`)
     soloist-bridge.py --selfcheck
"""
import json, os, subprocess, sys, time

SOLOIST = "/opt/homebrew/bin/soloist"
STATE = os.path.expanduser("~/.config/kajo/spotifyd-state.json")
EVENTS = os.path.expanduser("~/Library/Logs/soloist-events.log")
SKETCHYBAR = "/opt/homebrew/bin/sketchybar"


def name(e):
    return ((e or {}).get("decorations") or {}).get("identity", {}).get("name", "")


def convert(s, now):
    """One Soloist playback_state -> the flat dict Kajo reads. Pure."""
    item = s.get("item") or {}
    uri = item.get("uri", "")
    if not uri or s.get("status") not in ("playing", "paused", "buffering"):
        return {"PLAYER_EVENT": "stop", "_playing": False, "ts": int(now)}
    dec = item.get("decorations") or {}
    covers = {c.get("size"): c.get("url") for c in (dec.get("visual_identity") or {}).get("cover", [])}
    pos = s.get("position") or {}
    ms = pos.get("position_ms", 0)
    playing = s.get("status") != "paused"
    if playing and pos.get("timestamp_ms"):   # position is as of timestamp_ms; bring it to now
        ms += max(0, now * 1000 - pos["timestamp_ms"]) * pos.get("speed", 1)
    tid = uri.rsplit(":", 1)[-1]
    opts = s.get("options") or {}
    return {
        "PLAYER_EVENT": "start" if playing else "pause", "_playing": playing, "ts": int(now),
        "TRACK_ID": tid, "TRACK_NAME": name(item), "TRACK_DURATION": str((dec.get("playback") or {}).get("duration_ms", 0)),
        "TRACK_COVER": covers.get("large") or covers.get("default") or "",
        "POSITION_MS": str(int(ms)),
        "ARTIST": ", ".join(name(c.get("entity")) for c in dec.get("creators", [])), "ARTIST_TRACK_ID": tid,
        "ALBUM": name((dec.get("parent") or {}).get("entity")),
        "VOLUME": str(round(s.get("volume", 100) * 655.35)),
        "SHUFFLE": "true" if opts.get("shuffle") else "false",
        "REPEAT": {"context": "all", "track": "track"}.get(opts.get("repeat"), "none"),
        "SOLOIST_ACTIVE": bool(s.get("is_active")),
    }


def write(d):
    tmp = STATE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(d, f)
    os.replace(tmp, STATE)   # tmp + rename so Kajo's directory watcher fires on a whole file
    with open(EVENTS, "a") as f:
        f.write("%s %s %s pos=%s active=%s\n" % (time.strftime("%F %T"), d["PLAYER_EVENT"], d.get("TRACK_ID", ""),
                                               d.get("POSITION_MS", ""), d.get("SOLOIST_ACTIVE", "")))
    if os.path.exists(SKETCHYBAR):   # optional: a Mac without SketchyBar must not crash the bridge
        subprocess.Popen([SKETCHYBAR, "--trigger", "spotifyd_change"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def loop():
    while True:
        p = subprocess.Popen([SOLOIST, "ctl", "trace"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        for line in p.stdout:
            i = line.find("{")
            if i < 0:
                continue
            try:
                j = json.loads(line[i:])
            except ValueError:
                continue
            if j.get("type") == "playback_state":
                write(convert(j, time.time()))
        p.wait()
        time.sleep(5)   # Soloist restarting or not up yet


def selfcheck():
    s = {"type": "playback_state", "status": "playing", "volume": 100, "is_active": True,
         "item": {"uri": "spotify:track:abc", "decorations": {
             "identity": {"name": "Song"}, "playback": {"duration_ms": 200000},
             "visual_identity": {"cover": [{"url": "s", "size": "small"}, {"url": "L", "size": "large"}]},
             "parent": {"entity": {"decorations": {"identity": {"name": "Album"}}}},
             "creators": [{"entity": {"decorations": {"identity": {"name": "A"}}}}, {"entity": {"decorations": {"identity": {"name": "B"}}}}]}},
         "position": {"position_ms": 1000, "timestamp_ms": 10_000_000, "speed": 1},
         "options": {"shuffle": True, "repeat": "context"}}
    d = convert(s, 10_002.0)
    assert d["PLAYER_EVENT"] == "start" and d["_playing"] and d["TRACK_ID"] == "abc" and d["TRACK_NAME"] == "Song"
    assert d["POSITION_MS"] == "3000", d["POSITION_MS"]           # 1 s + 2 s elapsed
    assert d["ARTIST"] == "A, B" and d["ALBUM"] == "Album" and d["TRACK_COVER"] == "L"
    assert d["VOLUME"] == "65535" and d["SHUFFLE"] == "true" and d["REPEAT"] == "all"
    s["status"] = "paused"
    d = convert(s, 10_050.0)
    assert d["PLAYER_EVENT"] == "pause" and d["POSITION_MS"] == "1000" and not d["_playing"]   # paused: no drift
    assert convert({"status": "stopped"}, 1)["PLAYER_EVENT"] == "stop"
    assert convert({"status": "playing", "item": None}, 1)["PLAYER_EVENT"] == "stop"
    print("ok")


if __name__ == "__main__":
    selfcheck() if "--selfcheck" in sys.argv else loop()
