# Managed by mise. macOS only.
#
# zsh -c reads only this file.
# Keep PATH, EDITOR, and SSH_SK_PROVIDER here for mosh.

# Set the Secure Enclave provider for SSH signing.
# Without it, Secure Enclave keys fail.
export SSH_SK_PROVIDER=/usr/lib/ssh-keychain.dylib

# zsh -c skips zshrc.
export EDITOR=hx
export VISUAL=hx

# brew shellenv is unavailable on a fresh machine.
for p in /opt/homebrew /usr/local; do
  if [ -d "$p/bin" ]; then
    PATH="$p/bin:$PATH"
    break
  fi
done
