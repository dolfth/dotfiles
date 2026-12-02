# shellcheck shell=bash
# Shared shell plumbing for the mise tasks and the bootstrap hooks.

# A non-login ssh session (`mise bootstrap remote`) carries only system
# dirs on PATH. Find mise there, whether it came from brew, Nix or a
# standalone install, before `mise run` runs. Sourcing also puts brew on
# PATH for the package phase's own calls.
resolve_mise() {
  if ! command -v mise >/dev/null 2>&1; then
    for d in /opt/homebrew/bin /run/current-system/sw/bin "$HOME"/.local/share/mise/bin "$HOME"/.local/bin "$HOME"/.cargo/bin /usr/local/bin; do
      [ -x "$d/mise" ] && PATH="$d:$PATH" && break
    done
  fi
}

# The host identity as the config declares it. The host module's [env]
# exports HOST, so an empty value means the module did not load, an explicit
# unknown. Never consult the OS's $HOSTNAME. The question is which machine
# the config selected, not what the OS calls itself.
host_id() { printf '%s' "${HOST:-}"; }

# The tailnet's MagicDNS domain, read from the resolver Tailscale installs.
# Machine state, not repo content, and the name identifies the fleet. The
# grep pins the .ts.net search domain. Empty means Tailscale is not logged
# in yet.
tailnet_domain() {
  scutil --dns 2>/dev/null | awk '/search domain/ {print $NF}' | grep -m1 '\.ts\.net$'
}
