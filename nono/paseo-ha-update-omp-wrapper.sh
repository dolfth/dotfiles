#!/bin/sh
# Installed as /usr/local/bin/paseo-ha-update-omp by dev-agents.
# Paseo launches the HA updater with a dedicated read-only profile.
#
# The profile grants the HA repo and update draft, OMP state, and toolchains.
# The wrapper adds only the HA hostname to the model-host allowlist.
# macOS cannot restrict that hostname to port 8123.

export HERDR_AGENT=paseo-ha-update-omp

: "${XDG_CACHE_HOME:=$HOME/.cache}"
TMPDIR="$XDG_CACHE_HOME/nono-tmp/paseo-ha-update-omp"
mkdir -p "$TMPDIR"
export TMPDIR

export BUN_INSTALL_CACHE_DIR="$HOME/.omp/cache/bun-install"
export HOMEBREW_NO_ANALYTICS=1

PATH="$(printf '%s' "$HOME/.local/bin:__BREW_PREFIX__/bin:__BREW_PREFIX__/sbin:$PATH" | awk -v RS=: -v ORS=: '!seen[$0]++' | sed 's/:$//')"
export PATH

# Keep commit signing available without granting SSH or key access.
if [ -r "$HOME/.config/git/sign.pub" ]; then
  GIT_CONFIG_COUNT=$(( ${GIT_CONFIG_COUNT:-0} + 1 ))
  export GIT_CONFIG_COUNT
  export "GIT_CONFIG_KEY_$(( GIT_CONFIG_COUNT - 1 ))"=user.signingkey
  export "GIT_CONFIG_VALUE_$(( GIT_CONFIG_COUNT - 1 ))"="$HOME/.config/git/sign.pub"
fi

ha_host=$(cat "$HOME/.config/ha/host" 2>/dev/null || true)
if [ -z "$ha_host" ]; then
  echo "paseo-ha-update-omp: no HA address at $HOME/.config/ha/host" >&2
  exit 1
fi
export HA_URL="http://${ha_host}:8123"

ha_repo="$HOME/code/homeassistant"
if ! cd "$ha_repo"; then
  echo "paseo-ha-update-omp: cannot enter the HA repo $ha_repo" >&2
  exit 1
fi
rm -f "$ha_repo/update-report-draft.md"

# Paseo manages agent titles and creates a fresh session for each run.
exec __BREW_PREFIX__/bin/nono run \
  --profile /usr/local/etc/nono/paseo-ha-update.json \
  --allow-domain "$ha_host" \
  -- /usr/local/bin/omp-unsandboxed \
  --config "$HOME/.config/mise/nono/paseo-omp-config.yml" \
  --no-title \
  --max-time=90m \
  "$@"
