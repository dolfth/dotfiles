# Managed by mise.

# Add the brew prefix to PATH directly. `brew shellenv` is unavailable on a
# fresh machine, and an absent prefix adds nothing.
for p in /opt/homebrew /usr/local
    if test -d $p/bin
        set -gx PATH $p/bin $PATH
        break
    end
end
# Append ~/.local/bin to PATH. mise installs there from its release installer;
# keep this after the existing PATH entries, matching zsh and login order.
if test -d $HOME/.local/bin
    set -gx PATH $PATH $HOME/.local/bin
end

# Set the Secure Enclave provider for ssh. zshenv exports the same variable;
# fish shells need it to sign with sk keys (~/.ssh/id_ecdsa_sk).
set -gx SSH_SK_PROVIDER /usr/lib/ssh-keychain.dylib

# mise appends its activation block to the live copy of this file. Keep the
# static PATH lines above that block.

if status is-interactive
    alias ll "ls -alh"

    # fish rejects `..` as a function name; expand it to `cd ..` instead.
    abbr .. "cd .."

    if type -q starship
        starship init fish | source
    end
end
