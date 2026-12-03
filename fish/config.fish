# Managed by mise.

# Put the brew prefix on PATH as a static path, not with `brew shellenv`.
# On a fresh machine Homebrew does not exist yet. An absent prefix adds
# nothing.
for p in /opt/homebrew /usr/local
    if test -d $p/bin
        set -gx PATH $p/bin $PATH
        break
    end
end
# Put ~/.local/bin on PATH. mise lands here from its own release
# installer (curl -fsSL https://mise.run | sh); brew no longer owns mise.
# Appended, not prepended, matching the zsh and login PATH order.
if test -d $HOME/.local/bin
    set -gx PATH $PATH $HOME/.local/bin
end

# The Secure Enclave as the security-key provider for ssh. The same export
# zshenv carries. The sk keys (~/.ssh/id_ecdsa_sk) that fish shells sign
# with need it.
set -gx SSH_SK_PROVIDER /usr/lib/ssh-keychain.dylib

# mise activation. The live ~/.config/fish/config.fish is a copy. mise
# appends its managed activation block to it, the
# ~/.config/fish/config.fish/activate dotfiles entry. The static PATH lines
# above must come before that block.

if status is-interactive
    alias ll "ls -alh"

    # `..` as an abbreviation, not a function. fish's parser rejects `..` as
    # a function name, and the abbreviation expands `..` to `cd ..`.
    abbr .. "cd .."

    if type -q starship
        starship init fish | source
    end
end
