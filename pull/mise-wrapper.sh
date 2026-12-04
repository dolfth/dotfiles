#!/bin/sh
# mise launcher for the `mise bootstrap pull` daemon (T47).
#
# The daemon's plist runs this file: pull.toml pins mise_bin to
# /usr/local/libexec/mise, and mise self-update replaces the real binary's
# realpath, so this wrapper survives mise upgrades.
#
# It injects the bootstrap secrets into the daemon's environment, then
# execs the real release binary below it. secret() reads the process
# environment only, and launchd gives the daemon a clean one.
#
# The llama-swap key file is the single source. Its presence excludes the
# secrets file, so daemon and interactive runs can never render different
# keys. Secrets file: /usr/local/etc/mise-pull-secrets.env, root-only
# (0600), host state, not repo content. It serves a fresh host only: the
# bootstrap task seeds the key file later, so the first daemon runs may
# not see it. An empty key file stops the run before mise writes; it must
# not fall back to the secrets copy.
#
# Never let a later `pull install` re-pin mise_bin to the real binary:
# pass --mise-bin /usr/local/libexec/mise explicitly.
#
# Install (root):
#   install -o root -g wheel -m 755 pull/mise-wrapper.sh /usr/local/libexec/mise
api_key=/Users/dolf/.config/llama-swap/api_key
if [ -e "$api_key" ]; then
  LLAMA_SWAP_KEY=$(tr -d '[:space:]' <"$api_key")
  export LLAMA_SWAP_KEY
elif [ -f /usr/local/etc/mise-pull-secrets.env ]; then
  . /usr/local/etc/mise-pull-secrets.env
fi
exec /usr/local/libexec/mise-real/mise "$@"
