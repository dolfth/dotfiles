#!/bin/sh
# The omp entry for nwa maintenance. dev-agents installs this as
# /usr/local/bin/nwa-omp (root:wheel 755). It is the one omp command that
# can use ssh. Its only job is maintaining nwa, so start it from the
# nixos-config checkout. --allow-cwd makes that tree the whole document
# world of the agent.
#
# Wrapped, not supervised. An allow-list cannot carry ssh: the proxy tunnels
# HTTP(S) only (nono#756), and Seatbelt cannot filter by port. So this
# profile sets no network rules at all (dev-agents rule 12). The isolation
# it gives is filesystem and state: a named profile tree, no shared tsk
# store, and documents limited to the launched workdir.
#
# OMP_PROFILE=nwa moves the user base of omp to ~/.omp/profiles/nwa. The
# daily sandbox cannot see it, and local-omp cannot see it either.
export HERDR_AGENT=nwa-omp
export OMP_PROFILE=nwa

# Scratch and the capability manifest sit under the profile tree.
# XDG_CACHE_HOME stays shared: runtime material only.
: "${XDG_CACHE_HOME:=$HOME/.cache}"
TMPDIR="$HOME/.omp/profiles/nwa/tmp"
mkdir -p "$TMPDIR"
export TMPDIR

# Shared with the other sandboxes on purpose: bun packages and embedding
# weights are fixed runtime material.
export BUN_INSTALL_CACHE_DIR="$HOME/.omp/cache/bun-install"

# `omp update` runs brew, and starting brew sends brew's analytics message.
# Never send that message from here.
export HOMEBREW_NO_ANALYTICS=1

# The sandbox blocks ~/.config/fish, so spawned shells never run brew's
# shellenv. The tool paths travel in the env. Duplicates are removed, and
# nono warns per entry.
PATH="$(printf '%s' "$HOME/.local/bin:__BREW_PREFIX__/bin:__BREW_PREFIX__/sbin:$PATH" | awk -v RS=: -v ORS=: '!seen[$0]++' | sed 's/:$//')"
export PATH

# Even here ~/.ssh is blocked. Signing goes through the ssh-agent with the
# PUBLIC key: the .pub of the Secure Enclave handle. The agent holds the key
# after `ssh-add -K -S /usr/lib/ssh-keychain.dylib`, so the sandbox needs no
# provider env. The nwa sign-in is the tailnet identity, never a key file.
# Host keys land in the known_hosts file of the profile tree. Tailscale keys
# rotate with the node key, so this tree keeps its own file, created at
# install.
if [ -r "$HOME/.config/git/sign.pub" ]; then
  GIT_CONFIG_COUNT=$(( ${GIT_CONFIG_COUNT:-0} + 1 ))
  export GIT_CONFIG_COUNT
  export "GIT_CONFIG_KEY_$(( GIT_CONFIG_COUNT - 1 ))"=user.signingkey
  export "GIT_CONFIG_VALUE_$(( GIT_CONFIG_COUNT - 1 ))"="$HOME/.config/git/sign.pub"
fi
export GIT_SSH_COMMAND="ssh -o UserKnownHostsFile=$HOME/.omp/profiles/nwa/known_hosts -o StrictHostKeyChecking=accept-new"

# --profile is a full path, never a name. A registry pack can take a name.
exec __BREW_PREFIX__/bin/nono wrap --allow-cwd \
  --profile /usr/local/etc/nono/nwa-omp.json \
  -- /usr/local/bin/omp-unsandboxed "$@"
