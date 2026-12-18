#!/bin/sh
# Offline omp for sensitive work. dev-agents installs this as
# /usr/local/bin/local-omp (root:wheel 755). Unlike omp-wrapper.sh, it uses
# a generated offline profile, supervised execution, the local omp profile,
# and private scratch space.
#
# Allow only the model host (vars.omp_base). Web tools, git push, and package
# downloads stay blocked. The filter is per host, so local ports remain open on gza.
#
# OMP_PROFILE=local moves omp state to ~/.omp/profiles/local, which the daily
# profile blocks. This keeps sensitive data out of networked sessions and
# prevents herdr from claiming the session. HERDR_AGENT labels it.
export HERDR_AGENT=local-omp
export OMP_PROFILE=local

# Keep scratch and the capability manifest under the profile tree. Caches stay
# shared; they hold runtime material, not documents.
: "${XDG_CACHE_HOME:=$HOME/.cache}"
TMPDIR="$HOME/.omp/profiles/local/tmp"
mkdir -p "$TMPDIR"
export TMPDIR

# Share the Bun cache with the daily sandbox. Packages and model weights are
# runtime material, and an offline run cannot download them again.
export BUN_INSTALL_CACHE_DIR="$HOME/.omp/cache/bun-install"

# Silence brew analytics; the sandbox allow-list blocks its network message.
export HOMEBREW_NO_ANALYTICS=1

# The sandbox blocks ~/.config/fish, so pass tool paths in the environment.
# Remove duplicates; nono warns about each entry.
PATH="$(printf '%s' "$HOME/.local/bin:__BREW_PREFIX__/bin:__BREW_PREFIX__/sbin:$PATH" | awk -v RS=: -v ORS=: '!seen[$0]++' | sed 's/:$//')"
export PATH

# ~/.ssh is blocked, but git can still sign through the ssh-agent with the
# public Secure Enclave key loaded by ssh-add. The allow-list blocks push;
# signed local commits work.
if [ -r "$HOME/.config/git/sign.pub" ]; then
  GIT_CONFIG_COUNT=$(( ${GIT_CONFIG_COUNT:-0} + 1 ))
  export GIT_CONFIG_COUNT
  export "GIT_CONFIG_KEY_$(( GIT_CONFIG_COUNT - 1 ))"=user.signingkey
  export "GIT_CONFIG_VALUE_$(( GIT_CONFIG_COUNT - 1 ))"="$HOME/.config/git/sign.pub"
fi
if [ -r "$HOME/.config/git/known_hosts" ]; then
  export GIT_SSH_COMMAND="ssh -o UserKnownHostsFile=$HOME/.config/git/known_hosts"
fi

# Use supervised run for domain filtering. A profile allow-list under wrap is
# unrestricted, and the lost herdr foreground label is acceptable here.
exec __BREW_PREFIX__/bin/nono run --allow-cwd \
  --profile /usr/local/etc/nono/local-omp.json \
  -- /usr/local/bin/omp-unsandboxed "$@"
