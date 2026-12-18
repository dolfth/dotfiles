# Managed by mise. macOS only.
#
# `$SHELL -c` reads only ~/.zshenv. /etc/zshenv is skipped, path_helper runs
# at login, and zshrc runs only for interactive shells. The mosh handshake
# depends on this file finding mosh-server. Keep PATH, EDITOR, and
# SSH_SK_PROVIDER here.

# Set the Secure Enclave provider for ssh and ssh-keygen. Without it, sk keys
# (~/.ssh/id_ecdsa_sk) fail with "No FIDO SecurityKeyProvider specified".
# fish exports the same variable; ssh launchd jobs set it in their plists.
export SSH_SK_PROVIDER=/usr/lib/ssh-keychain.dylib

# Set EDITOR and VISUAL here because `zsh -c` skips zshrc.
export EDITOR=hx
export VISUAL=hx

# Add the brew prefix directly; brew shellenv is unavailable on a fresh machine.
for p in /opt/homebrew /usr/local; do
  if [ -d "$p/bin" ]; then
    PATH="$p/bin:$PATH"
    break
  fi
done
