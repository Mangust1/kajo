# Kajo config

All files are **optional** — Kajo ships sane defaults, so it runs fine with an
empty `~/.config/kajo/`. Copy any of these into `~/.config/kajo/` and edit only
what you want to change, then restart Kajo (config loads at launch).

**Easier than hand-editing:** the built-in **Settings window** (menu-bar →
*Settings…*, the System tab's Settings button, or `kajo://config`) edits every
one of these with typed forms *and* a raw-JSON view, validates on save, writes
secrets `chmod 600`, and has a Relaunch button to apply. When a file doesn't
exist yet it pre-fills the app's current effective defaults, so nothing looks
blank. These files are the generic starting points; your real config lives in
`~/.config/kajo/`.

| File | What it controls |
|---|---|
| `config.json` | Which modules (tabs) are enabled, the menu-bar icon, and `notchHover` (default true: hovering the notch peeks a row of tab icons) and `islandEars` (default true: hours + now-playing ears beside the notch, or in the virtual notch pill on a notchless primary display) and `updateCheck` (default true: asks GitHub once a day for a newer release and shows a link row in the panel). `enabledModules` names match `kajo://tab/<name>`. `scratchFontSize` (13) and `scratchSize` ([1300, 660] pt) set the Scratch notepad defaults; the reset button returns to `scratchSize`. `berylSSID` ("" = hidden) shows a travel-router row in the Network tab whose Connect button runs `berylScript` (default `~/Oma/claude/travel/beryl-up.sh`). `musicSource` picks the Now Playing source: `"spotify"` (default, Spotify.app via AppleScript), `"spotifyd"` (headless Spotify Connect player, Spotify Soloist since 0.48.0; the value is kept for compatibility; now playing from `spotifyd-state.json`, written by `tools/soloist-bridge.py`; controls via the Spotify Web API) or `"applemusic"` (Music.app via its `playerInfo` notification + AppleScript; needs Automation → Music for controls, art and position). Settings shows these under Now Playing and the `beryl*` keys under Network; a source switch needs a relaunch. `spotifyClientID` is the client ID of your own Spotify developer app (redirect URI `http://127.0.0.1:8899/callback`, PKCE, no secret; press *Connect Spotify* in the tab, the token lands in `spotify-token.json`, 0600). `spotifyDevice` ("MacBook") must match the device name Soloist runs under (`-n` in `soloist-run.sh`). Full setup: the main README's *Spotify without the desktop app*. Omit the file → all modules. |
| `calendar.json` | World-clock cities (name/tz/lat/lon) + `homeTimezone`. |
| `clipboard.json` | History cap, secret TTL, max image MB, `nvrPath`, `nvimSocket`. |
| `ai.json` | oMLX base URL, and `summaryModel`: the model that writes the Hours window's TL;DR (default `gemma-4-26b-a4b-it-4bit`). |
| `currency.json` | Currencies in the converter (`code` + `flag`). EUR is the base, always shown first. Codes must be ones Frankfurter serves. |
| `ha.json` / `unifi.json` / `pi.json` | Home Assistant / UniFi / Pi-health endpoints + tokens (secrets — `chmod 600`). The tab shows a "needs config" hint until present. |
| `vpn.json` | Which OpenVPN profile (`~/.config/vpn/<profile>.ovpn`) the VPN tab's OpenVPN toggle connects, and where the `vpn` CLI lives (default `~/bin/vpn`). The CLI drives a root openvpn LaunchDaemon over its management socket, so the toggle needs no sudo; SAML logins pop up in the browser. |
| `terminal.json` | The drop-down **terminal window** (`kajo://terminal`): `command` to run, size (`width`/`height` as screen fractions), `topGap` (px to leave for a status bar like SketchyBar), `font`, `fontSize`, `borderWidth` (Kajo-drawn focus frame, 0 = off), `pinToSpace` (true = stay on one Space and jump there; default follows you). Without it: 80 % × 50 %, 40 px gap, Iosevka NFM 11, 2 px frame. |
| `terminal.sh` | Default command when present (`chmod +x`): attaches a persistent **tmux** session so shells/agents survive Kajo restarts. Delete it for a plain login shell, or point `terminal.json` → `command` elsewhere. |
| `soloist-run.sh` | Not a Kajo config file: the wrapper that runs Spotify Soloist for `"musicSource": "spotifyd"` (keep it at `~/.config/soloist/run.sh`, `chmod +x`). Reads the Soloist API key from the login Keychain (service `soloist-api-key`), starts `soloist` under the device name `spotifyDevice` expects, and reinstalls the cask once when Soloist exits with code 10 (build expired). |
| `fi.example.soloist.plist` | User LaunchAgent that keeps `soloist-run.sh` running (log: `~/Library/Logs/soloist.log`). Replace `/Users/you`, copy to `~/Library/LaunchAgents/`, load with `launchctl bootstrap gui/$(id -u) <plist>`. |
| `fi.example.soloist-bridge.plist` | User LaunchAgent that keeps the state bridge running: a copy of the repo's `tools/soloist-bridge.py` at `~/.config/soloist/bridge.py`, which writes `~/.config/kajo/spotifyd-state.json` from `soloist ctl trace`. Same install steps. |

Paths support `~`. A missing or partial file just falls back to defaults.
