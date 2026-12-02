#!/bin/sh
# omp inside the sandbox. dev-agents installs this as /usr/local/bin/omp
# (root:wheel 755). The install substitutes __BREW_PREFIX__. The real
# binary is omp-unsandboxed. The wrapper is the name on PATH, so starting
# by name gets the sandbox, and that includes herdr.
#
# Use `nono wrap`, never `nono run`. wrap execs into the binary, so omp
# stays the foreground process of the pane and herdr can read HERDR_AGENT
# from it. The supervisor of run makes every pane show "unknown".
export HERDR_AGENT=omp

# The writable temp home that the profile allows. nono writes its capability
# manifest to $TMPDIR.
: "${XDG_CACHE_HOME:=$HOME/.cache}"
TMPDIR="$XDG_CACHE_HOME/nono-tmp/omp"
mkdir -p "$TMPDIR"
export TMPDIR

# mnemopi-embed prepares its runtime with `bun install` (omp re-execs as bun
# and inherits the env). The default cache ~/.bun is blocked, so the cache
# goes under ~/.omp.
export BUN_INSTALL_CACHE_DIR="$HOME/.omp/cache/bun-install"

# `omp update` runs brew, and starting brew sends brew's analytics message.
# Never send that message from here.
export HOMEBREW_NO_ANALYTICS=1

# The sandbox blocks ~/.config/fish, so spawned shells never run brew's
# shellenv. The tool paths travel in the env. Duplicates are removed, and
# nono warns per entry.
PATH="$(printf '%s' "$HOME/.local/bin:__BREW_PREFIX__/bin:__BREW_PREFIX__/sbin:$PATH" | awk -v RS=: -v ORS=: '!seen[$0]++' | sed 's/:$//')"
export PATH

# ssh does not work in this sandbox (dev-agents rule 11), so push goes over
# https only. git must still sign locally. ssh-keygen (not blocked) signs
# through the ssh-agent with the PUBLIC key file that dev-agents seeds: the
# .pub of the Secure Enclave handle. The private half never leaves the chip.
# "no agent" means no key is loaded: run `ssh-add -K -S
# /usr/lib/ssh-keychain.dylib` once per boot outside the sandbox.
if [ -r "$HOME/.config/git/sign.pub" ]; then
  GIT_CONFIG_COUNT=$(( ${GIT_CONFIG_COUNT:-0} + 1 ))
  export GIT_CONFIG_COUNT
  export "GIT_CONFIG_KEY_$(( GIT_CONFIG_COUNT - 1 ))"=user.signingkey
  export "GIT_CONFIG_VALUE_$(( GIT_CONFIG_COUNT - 1 ))"="$HOME/.config/git/sign.pub"
fi

# --profile is a full path, never a name. A name resolves at run time
# against the user-editable ~/.config/nono/profiles, and a registry pack
# from `nono pull` can take that name.
exec __BREW_PREFIX__/bin/nono wrap --allow-cwd \
  --profile /usr/local/etc/nono/omp.json \
  -- /usr/local/bin/omp-unsandboxed "$@"
