# shellcheck shell=bash
# Shared shell helpers for tasks and hooks.

# Non-login SSH has a minimal PATH. Locate mise before running it.
resolve_mise() {
  if ! command -v mise >/dev/null 2>&1; then
    # Prefer the pull daemon's root-owned mise.
    for d in /usr/local/libexec /run/current-system/sw/bin "$HOME"/.local/share/mise/bin "$HOME"/.local/bin /usr/local/bin /opt/homebrew/bin; do
      [ -x "$d/mise" ] && PATH="$d:$PATH" && break
    done
  fi
  # Return 0 so mise run reports an unresolved mise.
  return 0
}

# Use HOST from the host module; do not use the OS hostname.
host_id() { printf '%s' "${HOST:-}"; }

# Read the tailnet domain from Tailscale; empty means not logged in.
tailnet_domain() {
  scutil --dns 2>/dev/null | awk '/search domain/ {print $NF}' | grep -m1 '\.ts\.net$'
}
