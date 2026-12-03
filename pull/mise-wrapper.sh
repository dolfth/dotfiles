#!/bin/sh
# mise launcher for the `mise bootstrap pull` daemon (T47).
#
# The daemon's plist runs this file: pull.toml pins mise_bin to
# /usr/local/libexec/mise, and mise self-update replaces the real binary's
# realpath, so this wrapper survives mise upgrades.
#
# It injects root's bootstrap secrets into the daemon's environment, then
# execs the real release binary below it. secret() reads the process
# environment only, and launchd gives the daemon a clean one.
#
# Secrets file: /usr/local/etc/mise-pull-secrets.env, root-only (0600).
# It is host state, not repo content. The LLAMA_SWAP_KEY value comes from
# the dolf account's ~/.config/llama-swap/api_key.
#
# Never let a later `pull install` re-pin mise_bin to the real binary:
# pass --mise-bin /usr/local/libexec/mise explicitly.
#
# Install (root):
#   install -o root -g wheel -m 755 pull/mise-wrapper.sh /usr/local/libexec/mise
[ -f /usr/local/etc/mise-pull-secrets.env ] && . /usr/local/etc/mise-pull-secrets.env
exec /usr/local/libexec/mise-real/mise "$@"
