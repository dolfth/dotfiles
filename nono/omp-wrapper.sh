#!/bin/sh
# Installed as /usr/local/bin/omp by dev-agents.
# The real binary is omp-unsandboxed.
#
# Use nono wrap so herdr can read HERDR_AGENT.
export HERDR_AGENT=omp

# Keep nono's capability manifest in a writable temp directory.
: "${XDG_CACHE_HOME:=$HOME/.cache}"
TMPDIR="$XDG_CACHE_HOME/nono-tmp/omp"
mkdir -p "$TMPDIR"
export TMPDIR

# Keep bun's cache in the writable omp profile tree.
export BUN_INSTALL_CACHE_DIR="$HOME/.omp/cache/bun-install"

# Disable brew analytics.
export HOMEBREW_NO_ANALYTICS=1

# Pass tool paths explicitly; remove duplicate entries.
PATH="$(printf '%s' "$HOME/.local/bin:__BREW_PREFIX__/bin:__BREW_PREFIX__/sbin:$PATH" | awk -v RS=: -v ORS=: '!seen[$0]++' | sed 's/:$//')"
export PATH

# SSH is blocked. Git signing uses ssh-agent with the public Secure Enclave key.
# If needed, load the key once per boot outside the sandbox.
if [ -r "$HOME/.config/git/sign.pub" ]; then
  GIT_CONFIG_COUNT=$(( ${GIT_CONFIG_COUNT:-0} + 1 ))
  export GIT_CONFIG_COUNT
  export "GIT_CONFIG_KEY_$(( GIT_CONFIG_COUNT - 1 ))"=user.signingkey
  export "GIT_CONFIG_VALUE_$(( GIT_CONFIG_COUNT - 1 ))"="$HOME/.config/git/sign.pub"
fi

# Paseo probes providers from $HOME. Granting $HOME would overlap nono's state root.
if [ "$PWD" = "$HOME" ]; then
  exec __BREW_PREFIX__/bin/nono wrap \
    --profile /usr/local/etc/nono/omp.json \
    -- /usr/local/bin/omp-unsandboxed "$@"
fi
# Use a full profile path; names can resolve to untrusted profiles.
exec __BREW_PREFIX__/bin/nono wrap --allow-cwd \
  --profile /usr/local/etc/nono/omp.json \
  -- /usr/local/bin/omp-unsandboxed "$@"
