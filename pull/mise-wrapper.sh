#!/bin/sh
# Launcher for the mise bootstrap pull daemon.
# Keep this wrapper when mise self-updates.
#
# Inject secrets into launchd's clean environment before exec.
#
# The api_key file takes precedence over the root-only secrets file.
# An empty key file must stop rendering, not fall back.
#
# Pass --mise-bin /usr/local/libexec/mise on later pull installs.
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
