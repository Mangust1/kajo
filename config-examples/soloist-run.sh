#!/bin/bash
# Spotify Soloist under launchd (fi.example.soloist), for Kajo's "musicSource": "spotifyd".
# Keep it at ~/.config/soloist/run.sh (chmod +x). The API key lives in the login Keychain
# (service "soloist-api-key"), stored once with:
#   security add-generic-password -s soloist-api-key -a "$USER" -w
# Soloist only takes the key as an argument, so it is visible in `ps` to processes of this user.
# The device name (-n) must match "spotifyDevice" in Kajo's config.json.
# Exit code 10 = this build expired (90 days after its build date): reinstall the cask once and go on.
key=$(/usr/bin/security find-generic-password -s soloist-api-key -w 2>/dev/null)
if [ -z "$key" ]; then
  echo "$(date '+%F %T') no API key in the Keychain (service soloist-api-key); sleeping" >&2
  sleep 300; exit 1
fi
run() { /opt/homebrew/bin/soloist -n "${SOLOIST_NAME:-MacBook}" -k "$key" -w 127.0.0.1:0 -z 2000 -i 100; }
# Started at boot before the network is up, Soloist fails its login once and never retries: wait first.
until /usr/bin/nc -z -w 3 api.spotify.com 443 2>/dev/null; do sleep 5; done
run; rc=$?
if [ "$rc" = 10 ]; then
  echo "$(date '+%F %T') build expired, reinstalling the cask" >&2
  /opt/homebrew/bin/brew reinstall --cask spotify-soloist >&2 && { run; rc=$?; }
fi
exit "$rc"
