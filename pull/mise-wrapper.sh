#!/bin/sh
# Launcher for the `mise bootstrap pull` daemon. pull.toml pins mise_bin to
# /usr/local/libexec/mise; self-update replaces the real binary's realpath,
# so this wrapper survives upgrades.
#
# Inject bootstrap secrets into launchd's clean environment before execing
# /usr/local/libexec/mise-real/mise. secret() reads only that environment.
#
# The llama-swap key file is the single source. Its presence excludes the
# secrets file, preventing different keys between daemon and interactive runs.
# /usr/local/etc/mise-pull-secrets.env is root-only (0600) host state for a
# fresh host only. Bootstrap seeds the key file later; an empty key file must
# stop rendering rather than fall back to the secrets copy.
#
# Never let a later `pull install` re-pin mise_bin to the real binary: pass
# --mise-bin /usr/local/libexec/mise explicitly.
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
