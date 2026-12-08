<p align="center">
  <img src="assets/kajo-banner.png" alt="Kajo" width="660">
</p>

> ⚠️ **100% vibe-coded — use at your own risk.** Built almost entirely by AI pair-programming (Claude Code). No warranty, no guarantees; it may misbehave or eat your config. Read the code before you run it.

A Noctalia-inspired drop-down control center for macOS: **one translucent, Gruvbox-themed window with everything on tabs**, summoned pre-switched to whichever tab you ask for. Built with `swift build` (SwiftPM, one dependency: [SwiftTerm](https://github.com/migueldeicaza/SwiftTerm)) + a Makefile — **no Xcode project**. Runs as an `LSUIElement` agent (no dock icon).

16 tabs. Some work for anyone; some expect the author's home-lab and just show a "No config" hint until you point them at your own services:

- **Universal:** Calendar (world clocks + weather + events), Timer, Now Playing (Spotify: either the desktop app via AppleScript, or a headless **Spotify Soloist** Connect player driven through the Spotify Web API, with an Up next queue, link field, playlists, search, a device picker and the system media controls — see [Spotify without the desktop app](#spotify-without-the-desktop-app); or **Apple Music**, with shuffle/repeat, volume, click-to-seek, playlists and library search; pick the source in Settings → Now Playing), Sound (output/input + Bluetooth audio battery levels — AirPods L/R/case), Power (charge, health, live SMC draining wattage, time left), Network (Wi-Fi scan/join, service priority, copy-able local/public IP, a speed test — built-in `networkQuality` or live-streaming Ookla `speedtest` — and an optional travel-router row that shows whether its Wi-Fi is connected / in range and runs a join + captive-portal script), System (Keep Awake with optional timer + Empty Trash + a Settings button), Memes, Clipboard (with a URL tracking cleaner — strips tracking params + Echobox/xtor fragments, `kajo://clip/clean`; the same action tidies a copied shell command when the clipboard is not a URL — and send-to-Android via KDE Connect), Currency (configurable multi-currency converter, daily rates from ExchangeRate-API's free endpoint incl. VND, no API key), Hours (a stopwatch-plus-text work-hour tracker that logs entries per day, edits/resumes them, tags each with a **Severa project·phase** and **uploads a day at a time straight to Severa** — rounding up to the next 30 min, updating the existing row on re-upload — or one-click copies a chronological month list, with a floating always-on-top window to park beside the browser).
- **Needs your own backend (optional):** UniFi, Home (Home Assistant), Pi (a small health container), VPN, AI (a local oMLX server).

**Opens from the notch**, Dynamic Island style: the panel springs out of the MacBook notch (black neck fused with the hardware, blurred body below) on the screen under the mouse; on a notchless display it grows from the top centre of the menu bar. The collapsed island lives on the primary display: if that one has no notch, a **virtual notch** (a black pill inside the menu bar, shown only while an ear has something to show) carries the ears and the peek. Hovering the notch peeks a row of tab icons, click one to open that tab (`"notchHover": false` in `config.json` turns the peek off). The collapsed island grows two live **ears**: the running Hours timer (task + elapsed) or today's total on the left, Spotify's now playing (artwork, title, artist, bouncing bars) on the right; outermost on the left, a Claude Code session glyph (`[ ▍ ✱ ▍ ]`: personal / work bars, renta underline; yellow busy, green done, orange attention) while any session isn't idle, click it for the terminal; click an ear to open its tab (`"islandEars": false` hides them).

**Plus a terminal window** (`kajo://terminal`, not a tab): a quake-style drop-down terminal (SwiftTerm). Summon it and it appears on the Space and screen you're on; click anything else on that screen and it hides (focus moving to your other display leaves it up). Optional `"pinToSpace": true` instead pins it to one Space and makes summoning jump there. Runs whatever `~/.config/kajo/terminal.sh` says (default example attaches a persistent tmux session), gruvbox, 80 % × 50 % under your status bar, ⌘V pastes clipboard **images** straight into Claude Code, files can be dropped in, ⌥/⌘+arrows edit like a native Mac text field, ⌘+/− zooms. `kajo://terminal/send?text=…` and `kajo://terminal/paste` type into it from scripts; `kajo://terminal/repin` re-places it on the current Space in pinned mode.

> ⚠️ It's a personal tool, not a polished product. It has a **built-in menu-bar icon** (plus `kajo://tab/<name>` URLs) to summon the panel, and reads optional per-module config from `~/.config/kajo/` — editable in a built-in **Settings window** (menu-bar → *Settings…*, the System tab's Settings button, or `kajo://config`) with typed forms *and* a raw-JSON view per file, or by hand (see `config-examples/`). Getting it running on a fresh Mac still means building it and sorting out code-signing — `./install.sh` (below) or the Claude Code prompt handles that.

## Screenshots

<p align="center">
  <img src="assets/kajo-screenshots.png" alt="Kajo tabs — Calendar, Now Playing, Sound, AI, Power, System" width="840">
</p>

<p align="center">
  <img src="assets/kajo-hours.png" alt="Hours tab — stopwatch + daily log" height="440">
  &nbsp;&nbsp;
  <img src="assets/kajo-hours-window.png" alt="Hours floating window — chronological month list for Severa" height="440">
</p>
<p align="center"><sub>The <b>Hours</b> tab (left) and its floating, always-on-top window (right) for filling a monthly timesheet.</sub></p>

---

## 🟢 Install it with Claude Code (copy-paste this)

Open this folder in [Claude Code](https://claude.com/claude-code) and paste the prompt below. It tells Claude exactly how to build, sign, launch, and personalize Kajo on **your** Mac — adapting to what you have installed and which services you actually run.

````text
You're helping me install "Kajo", a SwiftUI/AppKit macOS menu-tool
that lives in this repo (Sources/*.swift — one file per tab plus Theme/Config/Panel/App
infra; built with `swift build` via the Makefile — Package.swift, SwiftTerm is the only
dependency, no Xcode project). It's the original author's personal control-center, so part of your job
is to make it work on MY Mac and strip out anything hardwired to them. Read
the Sources/*.swift files (start with main.swift + Panel.swift), the Makefile, and Info.plist first, then walk me through this,
asking me before anything that needs my input. Explain trade-offs; don't assume I
have the author's home-lab.

1. PREREQS — verify macOS 14+, that `xcode-select -p` works (Xcode Command Line
   Tools; offer to run `xcode-select --install` if not), and `make`. `blueutil`
   (via Homebrew) is optional, only for Bluetooth connect/disconnect in the Sound tab.

2. CODE SIGNING — the Makefile signs with a cert named "Kajo Self-Signed" that
   exists only in the AUTHOR's keychain. I don't have it, so pick one:
   (a) Recommended: create a fresh self-signed code-signing cert named exactly
       "Kajo Self-Signed" in MY login keychain (openssl → `security import` →
       `security add-trusted-cert -p codeSign`). This keeps macOS privacy
       permissions (TCC) granted across rebuilds.
   (b) Simpler: change the Makefile's SIGN_ID to ad-hoc signing ("-"). Works, but
       I'll have to re-approve permission prompts after each rebuild.
   Set it up, then `make install` (builds + copies to /Applications + registers
   the kajo:// URL scheme). Confirm /Applications/Kajo.app exists.

3. A WAY TO OPEN IT — the built-in menu-bar icon (▦) is on by default; beyond that the app is
   summoned via `kajo://tab/<name>` URLs. Ask me how I want to trigger it and set it
   up:
   - If I run [sketchybar](https://github.com/FelixKratz/SketchyBar): add click_scripts like `open 'kajo://tab/calendar'`.
   - Otherwise, offer me a choice and implement it: a global hotkey (skhd /
     Hammerspoon / Raycast / macOS Shortcuts), OR add a small NSStatusItem menu-bar
     button (in App.swift) that toggles the panel (good default for a normal
     user — implement it cleanly if I pick this).

4. PERSONALIZE — in Sources/Calendar.swift, replace the hardcoded `worldCities`
   (currently Helsinki / Kuala Lumpur / Málaga) with MY cities: name, IANA timezone,
   latitude, longitude (weather uses Open-Meteo, no API key). Also update the `home`
   timezone in WorldClocksView. Rebuild + reinstall.

5. CONFIGURE THE OPTIONAL TABS — all live in ~/.config/kajo/*.json (mode 600) and
   are skippable; an unconfigured tab just shows "No config". Ask which of these I
   actually use and set up only those:
   - UniFi  → unifi.json {host, username, password, site}  (local UniFi account)
   - Home   → ha.json {url, token, entities:[...]}          (Home Assistant)
   - Pi     → pi.json {local:"http://<my-pi-ip>:9099/health"}  (needs the
              kajo-health container running on my Pi — only if the author shared
              that folder too).
   - AI     → expects a local oMLX server at 127.0.0.1:8000.
   IMPORTANT: any `remote` / CloudFront / S3 / token values you see in examples or
   in a pi.json point at the AUTHOR's personal AWS account — DO NOT reuse them. Omit
   `remote` entirely unless I provision my own.

6. FIRST-RUN PERMISSIONS — tell me to approve the macOS prompts as I open tabs:
   Bluetooth, Location (for Wi-Fi scanning), Calendar (Upcoming events), and
   Automation/Spotify (Now Playing). The Network tab's "Wi-Fi priority" toggle needs
   a sudoers rule (/etc/sudoers.d/kajo-networksetup) — only add it if I want the
   silent toggle; otherwise leave it out.

7. OPTIONAL always-on — offer to create a LaunchAgent
   (~/Library/LaunchAgents/<id>.plist, RunAtLoad) pointing at
   /Applications/Kajo.app. Not required — opening a kajo:// URL launches it on demand.

8. VERIFY — open each universal tab (`open kajo://tab/calendar`, etc.), confirm the
   app stays alive, and tell me plainly which tabs are empty and why.
````

---

## Manual quickstart (if you'd rather not use Claude)

```sh
# 1. build (see signing note below) and install
make install
# …or let the installer handle prereqs + signing for you:
./install.sh                    # --self-signed for persistent TCC, --adhoc for simplest

# 2. summon a tab
open "kajo://tab/calendar"      # or music, sound, power, network, timer, system…
open -g "kajo://terminal"       # toggle the drop-down terminal (pinned to its Space)

# 3. configure (optional) — GUI editor for ~/.config/kajo/*.json
open "kajo://config"            # or the menu-bar Settings… item
open "kajo://scratch"           # toggle the scratch notepad that drops from the notch (~/.config/kajo/scratch.txt)
```

- **Signing:** the Makefile signs with `SIGN_ID := Kajo Self-Signed`. Create your own cert by that name, or set `SIGN_ID := -` for ad-hoc signing.
- **Open it:** wire `open 'kajo://tab/<name>'` to a hotkey, a [sketchybar](https://github.com/FelixKratz/SketchyBar) item, or add a menu-bar button. Re-firing the same tab toggles it closed; click outside or press `Esc` to dismiss.
- **Hotkeys:** `raycast-scripts/` holds ready-made Raycast Script Commands (`kajo-music.sh`, `kajo-hours.sh`, `kajo-clipboard.sh`, `kajo-terminal.sh`, `kajo-scratch.sh`, …); add the folder under Raycast → Script Commands and bind keys.
- **Personalize:** edit `worldCities` and the home timezone in `Sources/Calendar.swift`.
- **Optional configs:** `~/.config/kajo/{unifi,ha,pi}.json` (mode 600). Absent = that tab shows "No config".

## Install from a release

A release DMG holds `Kajo.app`, `Kajo Viewer.app` and an `Applications` link: open it and drag both apps across. When it was built with a Developer ID (below), the apps are signed with the hardened runtime and the DMG is notarised and stapled, so Gatekeeper opens it without warnings. Building from source with `make install` remains the other route.

## Building a release

```sh
make dmg        # make build, then signed copies in dist/ → dist/Kajo-<version>.dmg
make notarize   # submit to Apple, wait, staple, check with spctl
```

- **`make dmg`** re-signs *copies* of the two bundles with the first `Developer ID Application` identity in the keychain (`DIST_ID="…"` picks another), the hardened runtime, a secure timestamp and `Kajo.entitlements` (Apple Events, Calendars, Location). The bundles in the repo and `make install` keep the local `SIGN_ID` signature.
- **`make notarize`** needs a notarytool keychain profile, stored once: `xcrun notarytool store-credentials kajo-notary --apple-id <id> --team-id <team>` (an app-specific password; another name via `NOTARY_PROFILE=`).

## Spotify without the desktop app

The Spotify desktop app is a Chromium shell, and its renderer processes keep using CPU (and battery) even while it only plays music in the background. With `"musicSource": "spotifyd"` the Now Playing tab works without it: **Spotify Soloist**, Spotify's official headless Connect client, plays the audio as a **Spotify Connect device**, Kajo reads what's playing from a state file that a small bridge script writes, and every control goes through the **Spotify Web API**. Spotify.app is never scripted or launched in this mode. Connect playback and the Web API player calls need Spotify Premium.

Until 0.47 the player behind this mode was the open-source spotifyd. Spotify's servers now reset librespot-based clients when they request a track key ([librespot #1649](https://github.com/librespot-org/librespot/issues/1649), a Spotify-side change with no workaround), so spotifyd stopped after one song, and 0.48.0 moved to Soloist. The config value `"spotifyd"` and the state file name `spotifyd-state.json` are kept for compatibility.

What it takes:

1. **Soloist** — `brew install --cask spotify-soloist`. Soloist needs a developer API key from Spotify. Store it in the login Keychain (the command prompts for the key; don't put it in a file):
   ```sh
   security add-generic-password -s soloist-api-key -a "$USER" -w
   ```
2. **Soloist as a LaunchAgent** — copy [`config-examples/soloist-run.sh`](config-examples/soloist-run.sh) to `~/.config/soloist/run.sh` and `chmod +x` it. The wrapper reads the key from the Keychain (service `soloist-api-key`) and runs `soloist -n "MacBook" -k <key> -w 127.0.0.1:0 -z 2000 -i 100`; `-n` is the Connect device name (`SOLOIST_NAME` overrides the default `MacBook`). Soloist only takes the key as an argument, so it is visible in `ps` to your own processes. Then copy [`config-examples/fi.example.soloist.plist`](config-examples/fi.example.soloist.plist) to `~/Library/LaunchAgents/`, replace `/Users/you` with your home directory and load it:
   ```sh
   launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/fi.example.soloist.plist
   ```
   Output goes to `~/Library/Logs/soloist.log`.
3. **The state bridge** — copy [`tools/soloist-bridge.py`](tools/soloist-bridge.py) (standard-library Python) to `~/.config/soloist/bridge.py` and load [`config-examples/fi.example.soloist-bridge.plist`](config-examples/fi.example.soloist-bridge.plist) the same way. The bridge follows `soloist ctl trace` and turns each playback state into the keys Kajo reads (`PLAYER_EVENT` = `start` / `pause` / `stop`, `TRACK_ID`, `TRACK_NAME`, `TRACK_DURATION`, `TRACK_COVER`, `POSITION_MS`, `ARTIST`, `ALBUM`, `VOLUME`, `SHUFFLE`, `REPEAT`, plus `_playing` and `ts`) in `~/.config/kajo/spotifyd-state.json`, writing a temp file and renaming it into place (Kajo watches the directory; the rename is what fires the watcher). It also appends one line per state to `~/Library/Logs/soloist-events.log` and runs `sketchybar --trigger spotifyd_change` for a status-bar item. The paths `/opt/homebrew/bin/soloist` and `/opt/homebrew/bin/sketchybar` are set at the top of the script. `python3 tools/soloist-bridge.py --selfcheck` tests the conversion and prints `ok`.
4. **A Spotify app for the Web API** — in the [Spotify developer dashboard](https://developer.spotify.com/dashboard) create an app (Development mode is enough) with the redirect URI exactly `http://127.0.0.1:8899/callback` (Spotify rejects `localhost`). Only the client ID is needed: Kajo uses PKCE, no client secret.
5. **`config.json`** — `"musicSource": "spotifyd"`, `"spotifyClientID": "<client id>"`, and `"spotifyDevice"` = the name Soloist runs under (`-n`, default `"MacBook"`; play transfers there when it isn't the active device). Relaunch Kajo, open the Music tab and press **Connect Spotify**; the token is stored in `~/.config/kajo/spotify-token.json` (0600) and refreshed on its own.

What you get in the tab:

- **Now playing** — cover, title, artist · album, elapsed / total, play/pause/next/previous, shuffle and repeat toggles and a volume slider.
- **Seek** — click or drag the progress bar; the bar and the elapsed time follow the pointer and the player seeks once on release. Also works with the Spotify app and Apple Music sources.
- **System media controls** — in this mode Kajo registers as the macOS Now Playing app and forwards pause, play, play/pause, next and previous to the player. Taking headphones off pauses and putting them back on resumes, and the keyboard media keys and Control Center work. Not active for the Spotify app and Apple Music sources, which register themselves.
- **Up next** — the Spotify queue (up to ~20) in a scrolling list; click a row to skip ahead to it, right-click for *Play next*, *Play now*, *Copy Spotify link* and *Remove from queue*. The Web API can't delete queue entries, so removal is a **local skip list**: the row disappears and Kajo skips that track once when it starts (in memory, 50 tracks, 3 h; Spotify's own apps still list it).
- **Link field** at the bottom — paste a Spotify link (`open.spotify.com`, `spotify:` URIs, `spotify.link` short links) and press Enter: tracks and episodes play next, albums and playlists play now.
- **Playlists** slide-over — your playlists with a filter; click one for its **tracks** (*Play* / *Shuffle* on top, click a track to play from there, right-click for *Play next*, *Copy link* and, on your own playlists, *Remove from playlist* with a 6 s **Undo**).
- **Device picker** — your Spotify Connect devices; click one to move playback there. A speaker that isn't listed has to be connected once from the phone.
- **Search** — tracks, artists, albums and playlists as you type; click a track to queue it next, an album, artist or playlist to play it.

Known limits:

- **Soloist builds expire** (90 days after the build date). An expired build exits with code 10; the wrapper then runs `brew reinstall --cask spotify-soloist` once and starts it again.
- **No devices after a reboot.** Soloist that starts before the network is up fails its login and does not retry. The example wrapper waits until `api.spotify.com` is reachable before starting it, and the device picker has a **Restart Soloist** link (0.49.1) that ends the process so launchd starts it again.
- **No offline or download feature.**
- **Soloist needs a developer API key from Spotify**, in addition to the Web API app above.
- Search is capped at 10 results per type and Liked Songs can't be played as a list; these and the setup problems are in the wiki's [Troubleshooting](https://github.com/Mangust1/kajo/wiki/Troubleshooting#soloist-source) page.

## Status

Current: **v0.51.0**. Recent:

- **v0.51.0** — Kajo asks GitHub once a day whether a newer release exists and, if so, shows a row at the bottom of the panel with a link to the release page (× skips that version). `"updateCheck": false` in `config.json` turns it off.
- **v0.50.5** — VPN tab: the Tailscale switch works again when Tailscale has other non-default settings (accept-routes, for example). `tailscale up --accept-dns=false` is refused in that case, so the DNS setting is now applied with `tailscale set` and followed by a plain `up`.
- **v0.50** — VPN tab: Tailscale and OpenVPN are exclusive, turning one on turns the other off first. Kajo prefers the Tailscale app's own CLI over the Homebrew one. Hours window: **TL;DR** sorts what is shown into themes with the local model (`summaryModel` in `ai.json`) and writes a table to Scratch; Kajo adds up the hours itself.
- **v0.49.3** — Currency: amounts can be typed or pasted in any common notation (`3.632.727,00`, `3,632,727.00`, `250.000`, `1,5`).
- **v0.49.2** — Network tab: a **globe menu** on the travel-router row moves the router VPN's exit. *Nearest server* runs `beryl_vpn.py nearest` (the script picks the country you are in), *Finland* runs `beryl_vpn.py nearest fi`. The caption reads *vpn: working…* while the script runs (10–60 s) and shows its error in red when the switch fails.
- **v0.49.0** — **Command cleaner**: `kajo://clip/clean` now also tidies a shell command copied out of a terminal UI when the clipboard is not a URL. First press removes the shared indentation, trailing spaces and a leading `$ ` / `❯ ` prompt and joins hard-wrapped lines (`\` continuations are kept); second press puts the whole command on one line (statements joined with `; `, `\` folded); a third press returns to the multi-line form, and so on. `Kajo --clean-cmd <text>` prints one press.
- **v0.48.0** — The headless Spotify source (`"musicSource": "spotifyd"`) now runs on **Spotify Soloist**, Spotify's official headless Connect client (`brew install --cask spotify-soloist`), instead of spotifyd: Spotify's servers reset librespot-based clients when they request a track key (librespot #1649), so spotifyd stopped after one song. Kajo still controls playback through the Web API on the device named by `spotifyDevice` and still reads `~/.config/kajo/spotifyd-state.json`, now written by `tools/soloist-bridge.py` from `soloist ctl trace`; the config value and the file name are kept for compatibility. Setup: [Spotify without the desktop app](#spotify-without-the-desktop-app). **System media controls**: in this mode Kajo registers as the macOS Now Playing app and forwards pause, play, play/pause, next and previous, so taking headphones off pauses, putting them on resumes, and the media keys and Control Center work. **Seek** on all three sources: click or drag the progress bar, the player seeks once on release. A second pause or play that Spotify answers with 403 *Restriction violated* (already paused/playing) is no longer shown as an error. **Removed**: the spotifyd watchdog, auto-resume after a session drop and the queue re-reads tied to drops, the config keys `spotifyAutoResume` and `spotifydLaunchLabel` with their Settings fields, and the device picker's *On your network* sign-in of LAN speakers (it reused spotifyd's cached login); a speaker that isn't listed has to be connected once from the phone. `config-examples/spotifyd-onevent.sh` is replaced by `soloist-run.sh` and two LaunchAgent plists.
- **v0.47.1** — URL cleaner: also strips Meta-ads landing-page junk (`campaign_id`, `adset_id`, `ad_id`).
- **v0.47.0** — Hours: the Severa picker also lists the open projects you are a **member of** but haven't logged to yet, under an **Other projects** submenu below the recent ones (`GET /projects?projectMemberUserGuids=` is honored, unlike the workhours user filter; phases via repeated `?projectGuids=`, completed/locked phases dropped, work type = phase default → project default → your most used). The panel's day list keeps clear of the overlay scrollbar, which used to cover the day's ⬆ button.
- **v0.46.0** — Hours window: project filter, all-time scope, sort. A project picker (All projects / No project / every project A–Z) and a Month/All toggle next to the month arrows; sort Newest, Oldest, Longest or Task A–Z (the last two are flat lists with the date on each row). Total and Copy follow what is shown; the panel tab and Severa sync stay month-based.
- **v0.45.0** — Network tab: **VPN** switch on the Beryl row routes this Mac through the travel router's VPN. It runs `beryl_vpn.py status|on|off` from the same directory as `berylScript` (one JSON line on stdout), is greyed out unless the Mac is on the Beryl's Wi-Fi, and shows the VPN server after *connected* in the caption; errors show as a red `vpn: …` caption until the next refresh. spotifyd: retries playback after a failed load or late reconnect (10 min), kicks a stuck spotifyd after 3 min (removed in 0.48.0).

- **v0.44.1** — Apple Music source: **Next in playlist** under the controls, the UP NEXT list for Music. Music's own Up Next queue isn't scriptable, so it shows the next 25 checked tracks of the current playlist (wrapping with repeat all), thumbnails loaded lazily per row; click or *Play now* plays that track in the playlist, *Reveal in Music* shows it. With shuffle on only a caption shows (Music doesn't reveal the shuffled order); nothing shows when playing from outside a playlist. All sources now write `~/.config/kajo/nowplaying.json` (`source`, `playing`, `title`, `artist`, `album`, `ts`; only when the track or play state changes) and fire `sketchybar --trigger kajo_nowplaying`, so a SketchyBar music item can follow whichever source Kajo uses.
- **v0.44.0** — Now Playing gets a third source, **Apple Music** (`"musicSource": "applemusic"`): now playing from Music's `com.apple.Music.playerInfo` notification (works without Automation, also for the island ear), position / volume / shuffle / repeat / cover art via AppleScript while the tab is open, never launching Music by itself; shuffle and repeat toggles, volume slider, click the progress bar to seek, Playlists and library Search slide-overs. No Up next (not scriptable) and no device picker. A refused Automation → Music grant shows a hint with an *Open Automation settings* button. Settings: **Now Playing** has a source picker (spotifyd fields only while spotifyd is picked) and **Network** holds the travel-router fields; General keeps only app-wide settings. Switching the source needs a relaunch.
- **v0.43.8** — spotifyd **watchdog**: after a wake (+15 s), a network change (+10 s) or a *device not found*, Kajo checks `/me/player/devices` twice 10 s apart; if the device is still missing it runs `launchctl kickstart -k` on spotifyd's LaunchAgent (`spotifydLaunchLabel`, default `fi.mangusti.spotifyd`, "" = off; at most once per 2 min, 5 per hour), waits for the device, restores the volume and retries a failed play/pause once while the tab is open. Caption *Restarted spotifyd (it lost its connection)*. (removed in 0.48.0)
- **v0.43.7** — spotifyd: Up next no longer stays empty after a session drop. The queue is also re-read on `start` events and after a reconnect (once the device is back); an empty or failed read while playing retries at 2 s and 5 s, and a failed call never empties the list (only two empty answers in a row do). (removed in 0.48.0)
- **v0.43.6** — spotifyd: **shuffle and repeat toggles** flank the transport row (green when on; repeat cycles off → context → track), state from `/me/player` and the hook's `shuffle_changed` / `repeat_changed` events; toggling shuffle re-reads Up next. *Shuffle play* now starts the playlist first and turns shuffle on after it loads (spotifyd reset a shuffle set before the context), and auto-resume restores shuffle/repeat the same way.
- **v0.43.1–0.43.5** — spotifyd auto-resume: when Spotify drops spotifyd's session mid-song and playback stays stopped after the reconnect, Kajo restarts the same track at the same position (`spotifyAutoResume`, default on, needs the Web API token). 0.43.2 waits up to 15 s for the device to reappear after the reconnect; the 60 s window counts from the first drop. 0.43.3 restores the pre-drop volume (spotifyd's new player starts at `initial_volume`). 0.43.4 resumes inside the remembered playlist/album context (read from `/me/player` on each track change) instead of as a lone track, and puts shuffle/repeat back. 0.43.5 remembers the last volume set while playing (`spotify.lastVolume`) and puts it back whenever spotifyd reconnects, also after a full spotifyd restart. (removed in 0.48.0)
- **v0.38.0–0.43.0** — Now Playing gets a second source, **spotifyd** (see [Spotify without the desktop app](#spotify-without-the-desktop-app)): state-file hook + Web API transport and volume (0.38.0), Up next queue with right-click actions (0.38.1–0.38.4), Spotify link field (0.38.5), playlists slide-over (0.39.0), device picker (0.40.0) that also signs in Connect speakers on the LAN (0.41.0; removed in 0.48.0), search (0.42.0), playlist track lists with *Remove from playlist* + Undo, and *Remove from queue* (0.43.0). The artist lookup retries a failed request, so SketchyBar still gets the artist after a token hiccup (0.40.0).
- **v0.37.1** — Power: the "Draining at" wattage updates every second on battery. It reads the SMC battery-power key (`PPBR`) instead of the battery's amperage, which macOS refreshes only once a minute. Charging still shows the battery-reported figure.
- **v0.37.0** — Network: optional **travel-router row** under Wi-Fi (`berylSSID` in `config.json`, "" = hidden). The antenna is green when connected to the router's Wi-Fi, yellow when it's in the last scan, grey otherwise; **Connect** runs `berylScript`, the caption follows its `▸` progress lines and ends on "online" or a red "failed".
- **v0.36.0–0.36.1** — Pi tab lists **ClickUp tasks** when the health endpoint returns a top-level `clickup` object (summary header, up to 10 tasks, overdue in red, click opens the task). Scratch reopens at its full size after being dragged off the notch.
- **v0.35.0–0.35.4** — **Scratch drops from the notch**: a borderless notepad pinned top-centre under the notch of the screen under the mouse, slides down out of the bar and back up on close, Soppi-style orange frame, rounded bottom corners. Edge-resizable (size remembered), a grab handle drags it anywhere, the reset icon / ⌘0 pins it back at `scratchSize` ([1300, 660]); `scratchFontSize` (13). The hover peek row gains a Scratch icon. Fixes: Scratch no longer saves its collapsed start frame as its size; polled tabs (Power…) no longer freeze when the panel opens straight onto them; Esc closes Scratch and the panel on every tab.
- **v0.34.0–0.34.6** — **Virtual notch**: the island homes on the primary display; on a notchless one it is a pill inside the menu bar (bar colour, bar height − 4 pt, min 160 pt), visible while an ear has content. It hides while the menu bar is hidden system-wide (a game, a fullscreen space on a notchless display). One-click ears, the same target toggles closed, no blink on close.
- **v0.33.0–0.33.1** — **Island ears**: Hours on the left (running timer or today's total), now playing on the right (shown while playing and for 60 s after a pause), and the **Claude ear**, Claude Code session state from the hook's `~/.config/kajo/claude-state/<who>` files; `islandEars` in `config.json` / Settings → General.
- **v0.32.0** — **Notch island**: the panel expands out of the notch with SwiftUI springs; hovering the notch (or a 10 pt top-centre strip on a notchless screen) **peeks** a launcher row of the enabled tabs (`notchHover`).

Earlier:

v0.31.0 — **Kajo Viewer.app**: a second bundle built from the same binary (own bundle id, so Cmd+Tab/AltTab list it while Kajo stays hidden). *Open with… Kajo Viewer* shows plain-text/log files with ANSI codes stripped; one normal window per file, Scratch look, editable but never saved; quits with the last window.

v0.29.0 — **Scratch notepad** (`kajo://scratch`): a small always-on-top plain-text window, solid gruvbox, monospace; toggles open/hidden, remembers its frame, autosaves to `~/.config/kajo/scratch.txt` (0.5 s after edits, on hide and on quit).

v0.28.7 — Hours: the separate all-entries window has a solid gruvbox background instead of the see-through blur.

v0.28.6 — Hours: Severa totals round each task up separately (repeated/nested sessions of one task summed first), not the whole day.

v0.28.5 — Terminal: tmux pane borders no longer drift after a HiDPI switch or a move to a screen with a different scale (SwiftTerm's cell width is recomputed on backing-scale changes).

v0.28.4 — Smart Home tab warns when the Home Assistant TLS certificate expires within 14 days.

v0.28.3 — Now Playing: **elapsed / total time row**, and position is extrapolated between reports so the bar keeps moving in notification-only mode. When AppleEvents to Spotify are refused while it's running (Spotify updated itself in place → tccd "unable to create attribution chain" → `-1743` for every client), the AppleScript now returns `ERR-1743` instead of dying on stderr, and the tab swaps the dead controls for a **Restart Spotify** button.

v0.28.2 — Pi tab shows an **estimated power draw** pill when the health endpoint returns `host.power_w`. A Raspberry Pi 4 has no power sensor (the PMIC ADC behind `vcgencmd pmic_read_adc` is Pi 5 only), so the health container interpolates watts from CPU load between `POWER_IDLE_W` and `POWER_MAX_W` — env-tunable, so a plug meter can calibrate them. Rendered as `~4.6 W`, tilde included, so it never reads as a measurement.

v0.28.1 — Hours tab **auto-focuses the task field** when it opens (panel show or tab switch), so you can type straight away — skipped while a timer is running, which never steals focus mid-work.

v0.28 — **OpenVPN toggle** in the VPN tab, same switch as Tailscale: it drives the `vpn` CLI (dotfiles/bin) which talks to a root openvpn LaunchDaemon over its management socket — no sudo from the app, SAML/WEB_AUTH logins pop up in the browser and the row spins until the tunnel is up. Profile via `vpn.json` (`{ "profile": "work" }`). Replaces the launch-OpenVPN-Connect row.

v0.27.3 — Now Playing artwork fallback picks only exact-artist hits (the first iTunes result is often a lullaby/8-bit cover), prefers the same album, and falls back to artist → album lookup for catalogues that never surface in song search (TOOL).

v0.27.2 — terminal: slide-out animation stays visible above the app that gets focus back (floating level for the 0.14 s only); zoom chords match the typed character, so ⌘⇧0 (`=` on Nordic layouts) and ⌘⇧- work.

v0.27.1 — terminal polish (follow-the-active-Space via `.moveToActiveSpace`, auto-hide on focus loss on its own screen, slide animation, ⌘+/−/0 zoom, `kajo://terminal/send?text=…` and `/paste`, normal window level) and a **Now Playing fallback**: when macOS denies AppleScript to Spotify (TCC -1743, no prompt), the Music tab follows Spotify's own playback notification and fetches cover art from the iTunes Search API (no key).

v0.27 — **terminal window** (`kajo://terminal`): quake-style drop-down (follows you to the active Space via `.moveToActiveSpace`, auto-hides on focus loss on its own screen, optional pinned mode), Kajo-drawn focus frame, built on SwiftTerm — which is why the build moved from a raw `swiftc` glob to **SwiftPM** (`Package.swift`, `swift build` behind the same `make` targets). Cmd+V forwards clipboard images to Claude Code, file drag-and-drop types paths, ⌥/⌘+arrow/backspace editing chords, Edit menu so ⌘C/⌘V work in an agent app, `terminal.json` + `terminal.sh` config, Raycast script `kajo-terminal.sh`.

v0.26 — hardening pass after a full code review (no new features, everything still works the same). **Hours/Severa:** days are bucketed in the timesheet's timezone (`severa.json` `"timeZone"`, default Europe/Helsinki) instead of the Mac's, so travelling can't re-key uploaded days and duplicate rows; `hours.json` is written atomically + `0600` and an unreadable log is set aside as `hours.json.corrupt-…` instead of being silently overwritten; upload records moved from UserDefaults to `hours-uploads.json` next to the log (auto-migrated); a 401 drops the cached token and retries once; failures show the HTTP code + body; entries whose phase has no work type now count as unassigned; a ⚠ marks days whose uploaded row no longer matches the log (Kajo **never deletes or edits rows it didn't create** — fix those in Severa, then "Forget"); the Severa model is app-lifetime (no refetch per tab visit); + then Cancel no longer leaves a 1 h ghost entry. **Elsewhere:** Home Assistant validates TLS normally (Let's Encrypt); UniFi trusts its self-signed cert only for the configured host and re-logs-in only on 401; clipboard history + "→ vim" hand-off files are owner-only and the temp file is deleted after nvim reads it; config typos (Pi `remote`, Calendar `tz`) no longer crash-loop; pollers have in-flight guards; countdown timer is wall-clock based (sleep-safe); meme thumbnails are cached + decoded off-main; `kajo://config` works; `make install` replaces the bundle whole and relaunches; `make check` runs the headless self-check; swiftc gets an explicit `-target …-macos14.0`; one shared `shell()` / `loadConfigJSON()` / `writePrivate()` / `hint()` instead of five copies.

v0.25 — 16 working tabs, quake-style slide animation, code-signed (TCC persists), UniFi/Network/Pi cached for instant open. New: **Severa integration** in the Hours tab (`Severa.swift`) — tag entries with a **project·phase** picked from your own recent Severa hours (the only user-scoped filter the API honors), then **upload a day at a time** with a per-day ⬆ button: each day is aggregated into day×phase×workType buckets, rounded **up to the next 30 min**, and POSTed to Severa; re-uploading **PATCHes the existing row** instead of duplicating (buckets tracked by workhour guid). Config in `~/.config/kajo/severa.json` (off-repo). Earlier: the **Hours** tab itself (`Hours.swift`) — stopwatch-plus-text tracker with an editable per-day log, month navigation, one-click **copy-month** for a timesheet, and a floating always-on-top window. Earlier: a **Settings window** (`ConfigWindow.swift` — translucent, per-file typed forms ⇄ raw JSON, templates, validity check, Relaunch), the System tab's **Keep Awake timer** (15m–4h presets with live countdown), Currency is now **config-driven** (`currency.json`), and an **`install.sh`** that automates prereqs + signing. Source split per-tab across `Sources/*.swift` (main.swift = bootstrap only).
