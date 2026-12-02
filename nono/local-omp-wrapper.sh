#!/bin/sh
# The offline omp for sensitive work. dev-agents installs this as
# /usr/local/bin/local-omp (root:wheel 755). It matches omp-wrapper.sh.
# The differences: a generated offline profile, supervised execution (see
# the note at the end), an omp named profile for the state, and a private
# scratch space.
#
# The allow-list holds only the model host (vars.omp_base). Web tools, git
# push, and package downloads do not work there, and that is the point. The
# filter works per host, so on gza every local port is allowed.
#
# OMP_PROFILE=local moves omp's whole user base to
# ~/.omp/profiles/local, and the daily profile blocks that tree. Sensitive
# facts cannot come back into the memory, sessions, or logs of a session
# with network access. The name also stops herdr from claiming this as an
# omp session, and HERDR_AGENT labels it.
export HERDR_AGENT=local-omp
export OMP_PROFILE=local

# Scratch and the nono capability manifest stay under the profile tree.
# XDG_CACHE_HOME stays shared. Caches hold runtime material, never
# documents.
: "${XDG_CACHE_HOME:=$HOME/.cache}"
TMPDIR="$HOME/.omp/profiles/local/tmp"
mkdir -p "$TMPDIR"
export TMPDIR

# Shared with the daily sandbox on purpose: bun packages and
# embedding/tiny-model weights are fixed runtime material, and an offline
# run cannot download them again.
export BUN_INSTALL_CACHE_DIR="$HOME/.omp/cache/bun-install"

# `omp update` runs brew, and starting brew sends brew's analytics message.
# The allow-list blocks that message in any case, so silence it instead of
# notifying.
export HOMEBREW_NO_ANALYTICS=1

# The sandbox blocks ~/.config/fish, so spawned shells never run brew's
# shellenv. The tool paths travel in the env. Duplicates are removed, and
# nono warns per entry.
PATH="$(printf '%s' "$HOME/.local/bin:__BREW_PREFIX__/bin:__BREW_PREFIX__/sbin:$PATH" | awk -v RS=: -v ORS=: '!seen[$0]++' | sed 's/:$//')"
export PATH

# ~/.ssh is blocked, but git must still sign. ssh-keygen signs through the
# ssh-agent with the PUBLIC key file: the .pub of the Secure Enclave handle,
# loaded into the agent by `ssh-add -K -S /usr/lib/ssh-keychain.dylib`. Push
# reaches no remote because the allow-list stops it, and signed local
# commits work.
if [ -r "$HOME/.config/git/sign.pub" ]; then
  GIT_CONFIG_COUNT=$(( ${GIT_CONFIG_COUNT:-0} + 1 ))
  export GIT_CONFIG_COUNT
  export "GIT_CONFIG_KEY_$(( GIT_CONFIG_COUNT - 1 ))"=user.signingkey
  export "GIT_CONFIG_VALUE_$(( GIT_CONFIG_COUNT - 1 ))"="$HOME/.config/git/sign.pub"
fi
if [ -r "$HOME/.config/git/known_hosts" ]; then
  export GIT_SSH_COMMAND="ssh -o UserKnownHostsFile=$HOME/.config/git/known_hosts"
fi

# Supervised, unlike the daily wrapper. Domain filtering is a proxy feature,
# and the proxy lives in the supervisor. A profile with an allow-list under
# 'nono wrap' is in fact unrestricted. The lost herdr foreground label
# (rule 3) is not wanted here.
exec __BREW_PREFIX__/bin/nono run --allow-cwd \
  --profile /usr/local/etc/nono/local-omp.json \
  -- /usr/local/bin/omp-unsandboxed "$@"
