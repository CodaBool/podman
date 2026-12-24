# remove brave's and the agents' Chromium's safety locks: a new container's hostname makes them look held by another computer
rm -f /config/.config/BraveSoftware/Brave-Browser/Singleton* /config/.config/chromium/Singleton*
rm -f /config/.hermes/{,profiles/*/}bot-desktop/browser-profile/Singleton*

# AI CLIs signed in with subscriptions from the env file. Runs as root on every start; /config persists.
# Claude Code reads CLAUDE_CODE_OAUTH_TOKEN (`claude setup-token`) itself; just skip its first-run wizard.
# Skip Claude Code onboarding without replacing existing config
python3 - <<'PY'
import json
from pathlib import Path

p = Path("/config/.claude.json")
data = json.loads(p.read_text()) if p.exists() else {}

if data.get("hasCompletedOnboarding") is not True:
    data["hasCompletedOnboarding"] = True
    p.write_text(json.dumps(data, indent=2) + "\n")
PY

chown abc:abc /config/.claude.json
chmod 600 /config/.claude.json

# Git as abc: push to GitHub over HTTPS with GITHUB_TOKEN, read at push time so it's never stored on disk.
gc() { s6-setuidgid abc git config --global "$@"; }
gc user.name > /dev/null || gc user.name CodaBool
gc user.email > /dev/null || gc user.email CodaBool@pm.me
gc push.autoSetupRemote true
gc pull.rebase false  # trunk on main: replay local commits onto what was pushed, never merge commits
[ -z "$GITHUB_TOKEN" ] || gc credential.https://github.com.helper \
  '!f() { echo username=x-access-token; echo "password=$GITHUB_TOKEN"; }; f'

# Disable KDE Wallet for the abc desktop user
install -d -o abc -g abc /config/.config

runuser -u abc -- env \
  HOME=/config \
  XDG_CONFIG_HOME=/config/.config \
  kwriteconfig6 --file kwalletrc \
  --group Wallet --key Enabled false

runuser -u abc -- env \
  HOME=/config \
  XDG_CONFIG_HOME=/config/.config \
  kwriteconfig6 --file kwalletrc \
  --group Wallet --key "First Use" false

# Hermes state in HERMES_HOME=/config/.hermes (Dockerfile). First start: seed its example config.
# Credentials come from the env file, which the services inherit.
install -d -o abc -g abc /config/.hermes
# hermes' packages are in the image (Dockerfile); a real installs/ dir here would shadow them.
[ -L /config/.hermes/installs ] || { rm -rf /config/.hermes/installs; ln -s /opt/hermes/installs /config/.hermes/installs; }
seed() { [ -e "/config/.hermes/$1" ] || [ ! -f "/opt/hermes/hermes-agent/$2" ] || cp "/opt/hermes/hermes-agent/$2" "/config/.hermes/$1"; }
seed config.yaml cli-config.yaml.example
seed .env .env.example
seed SOUL.md docker/SOUL.md
chmod 600 /config/.hermes/.env 2>/dev/null
# Nothing runs yet, so these are a previous container's. Then hand anything root left (the seeds) to abc,
# before the config commands below, which run as abc and read them.
rm -f /config/.hermes/gateway.pid /config/.hermes/gateway.lock
find /config/.hermes ! -user abc -exec chown -h abc:abc {} +
# No "gateway restarted" ping in Discord. The CLI's path for it is the top-level discord.* key.
s6-setuidgid abc hermes config set discord.gateway_restart_notification false > /dev/null
# The gateway serves the Webapp (Hermes Desktop in a browser) on :9119; open http://localhost:9119 inside the desktop.
# Off loopback it stays off without HERMES_DASHBOARD_BASIC_AUTH_USERNAME and _PASSWORD.
s6-setuidgid abc hermes config set webapp.enabled true > /dev/null
s6-setuidgid abc hermes config set webapp.host 0.0.0.0 > /dev/null
s6-setuidgid abc hermes config set webapp.port 9119 > /dev/null
# Agent Screen: the gateway starts a private Xvnc desktop on the agent's first computer_use or browser call and
# stops it after 30 idle minutes. Its state and browser logins are in <profile>/bot-desktop. Each profile has its own config.
for dir in /config/.hermes /config/.hermes/profiles/*/; do
  [ -f "$dir/config.yaml" ] || continue
  HERMES_HOME="${dir%/}" s6-setuidgid abc hermes config set bot_desktop.auto_start true > /dev/null
  HERMES_HOME="${dir%/}" s6-setuidgid abc hermes config set browser.headed true > /dev/null
done
