#!/bin/sh
# Sandboxed omp. dev-agents installs this as /usr/local/bin/omp (root:wheel
# 755) and substitutes __BREW_PREFIX__. The real binary is omp-unsandboxed.
# The PATH name selects the sandbox, including when herdr starts omp.
#
# Use `nono wrap`, not `nono run`: wrap execs omp as the pane's foreground
# process so herdr can read HERDR_AGENT. `nono run` shows "unknown".
export HERDR_AGENT=omp

# Keep the writable temp home allowed by the profile; nono writes its
# capability manifest to $TMPDIR.
: "${XDG_CACHE_HOME:=$HOME/.cache}"
TMPDIR="$XDG_CACHE_HOME/nono-tmp/omp"
mkdir -p "$TMPDIR"
export TMPDIR

# mnemopi-embed runs bun install. The default ~/.bun cache is blocked, so use
# a cache under ~/.omp.
export BUN_INSTALL_CACHE_DIR="$HOME/.omp/cache/bun-install"

# Never send brew's analytics message from this wrapper.
export HOMEBREW_NO_ANALYTICS=1

# The sandbox blocks ~/.config/fish, so pass tool paths in the environment.
# Remove duplicates; nono warns about each entry.
PATH="$(printf '%s' "$HOME/.local/bin:__BREW_PREFIX__/bin:__BREW_PREFIX__/sbin:$PATH" | awk -v RS=: -v ORS=: '!seen[$0]++' | sed 's/:$//')"
export PATH

# ssh is blocked, so push uses https. Local signing still works through the
# ssh-agent and the public Secure Enclave key seeded by dev-agents. If the
# agent has no key, run ssh-add -K -S /usr/lib/ssh-keychain.dylib once per boot
# outside the sandbox.
if [ -r "$HOME/.config/git/sign.pub" ]; then
  GIT_CONFIG_COUNT=$(( ${GIT_CONFIG_COUNT:-0} + 1 ))
  export GIT_CONFIG_COUNT
  export "GIT_CONFIG_KEY_$(( GIT_CONFIG_COUNT - 1 ))"=user.signingkey
  export "GIT_CONFIG_VALUE_$(( GIT_CONFIG_COUNT - 1 ))"="$HOME/.config/git/sign.pub"
fi

# Use a full --profile path. A name can resolve against user-editable profiles
# or a registry pack from `nono pull`.
exec __BREW_PREFIX__/bin/nono wrap --allow-cwd \
  --profile /usr/local/etc/nono/omp.json \
  -- /usr/local/bin/omp-unsandboxed "$@"
