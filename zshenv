# Managed by mise. macOS only.
#
# ~/.zshenv is the only zsh startup file a `$SHELL -c '<posix>'` child
# reads. /etc/zshenv is not read, path_helper runs at login only, and zshrc
# in interactive shells only. The mosh server handshake is such a child:
# without this file its ssh cannot find mosh-server. Keep the file to PATH,
# the editor and the key provider.

# The Secure Enclave as ssh's security-key provider. Without it ssh and
# ssh-keygen answer "No FIDO SecurityKeyProvider specified" the moment a key
# is an sk key (~/.ssh/id_ecdsa_sk). fish sets the same variable in
# config.fish. The launchd jobs that use ssh, nwa-health among them, carry
# it in their plist.
export SSH_SK_PROVIDER=/usr/lib/ssh-keychain.dylib

# helix as $EDITOR/$VISUAL. Set here, not in zshrc, because `zsh -c` skips
# zshrc.
export EDITOR=hx
export VISUAL=hx

# The brew prefix on PATH as a static path, not with `brew shellenv`. On a
# fresh machine Homebrew does not exist yet.
for p in /opt/homebrew /usr/local; do
  if [ -d "$p/bin" ]; then
    PATH="$p/bin:$PATH"
    break
  fi
done
