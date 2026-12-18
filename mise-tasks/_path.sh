# shellcheck shell=bash
# Shared shell plumbing for mise tasks and bootstrap hooks.

# Non-login ssh sessions have only system directories on PATH. Locate mise
# before running mise; sourcing also adds brew paths for package commands.
resolve_mise() {
  if ! command -v mise >/dev/null 2>&1; then
    # Prefer the pull daemon's pinned root-owned mise. Its launchd PATH and
    # HOME=/var/root hide the other install locations.
    for d in /usr/local/libexec /run/current-system/sw/bin "$HOME"/.local/share/mise/bin "$HOME"/.local/bin /usr/local/bin /opt/homebrew/bin; do
      [ -x "$d/mise" ] && PATH="$d:$PATH" && break
    done
  fi
  # Hooks run with -e; return 0 here so an unresolved mise fails at mise run.
  return 0
}

# Use the host module's HOST value. Empty means the module did not load; do
# not substitute the OS hostname.
host_id() { printf '%s' "${HOST:-}"; }

# Read the tailnet search domain from Tailscale's resolver. Empty means
# Tailscale is not logged in.
tailnet_domain() {
  scutil --dns 2>/dev/null | awk '/search domain/ {print $NF}' | grep -m1 '\.ts\.net$'
}
