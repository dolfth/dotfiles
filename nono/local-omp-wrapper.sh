#!/bin/sh
# Offline omp installed as /usr/local/bin/local-omp by dev-agents.
# Use a generated profile, supervised execution, and private state.
#
# Allow only the model host. Block web tools, git push, and downloads.
#
# OMP_PROFILE=local keeps sensitive state out of networked sessions.
export HERDR_AGENT=local-omp
export OMP_PROFILE=local

# Keep scratch and the capability manifest under the local profile.
: "${XDG_CACHE_HOME:=$HOME/.cache}"
TMPDIR="$HOME/.omp/profiles/local/tmp"
mkdir -p "$TMPDIR"
export TMPDIR

# Share runtime caches with the daily sandbox.
export BUN_INSTALL_CACHE_DIR="$HOME/.omp/cache/bun-install"

# Disable brew analytics.
export HOMEBREW_NO_ANALYTICS=1

# Pass tool paths explicitly; remove duplicate entries.
PATH="$(printf '%s' "$HOME/.local/bin:__BREW_PREFIX__/bin:__BREW_PREFIX__/sbin:$PATH" | awk -v RS=: -v ORS=: '!seen[$0]++' | sed 's/:$//')"
export PATH

# SSH is blocked. Git signing uses ssh-agent; push remains blocked.
if [ -r "$HOME/.config/git/sign.pub" ]; then
  GIT_CONFIG_COUNT=$(( ${GIT_CONFIG_COUNT:-0} + 1 ))
  export GIT_CONFIG_COUNT
  export "GIT_CONFIG_KEY_$(( GIT_CONFIG_COUNT - 1 ))"=user.signingkey
  export "GIT_CONFIG_VALUE_$(( GIT_CONFIG_COUNT - 1 ))"="$HOME/.config/git/sign.pub"
fi
if [ -r "$HOME/.config/git/known_hosts" ]; then
  export GIT_SSH_COMMAND="ssh -o UserKnownHostsFile=$HOME/.config/git/known_hosts"
fi

# Use supervised run for domain filtering.
exec __BREW_PREFIX__/bin/nono run --allow-cwd \
  --profile /usr/local/etc/nono/local-omp.json \
  -- /usr/local/bin/omp-unsandboxed "$@"
