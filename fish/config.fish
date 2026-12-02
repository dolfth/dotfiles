# Managed by mise.

# The brew prefix on PATH as a static path, not `brew shellenv`: a fresh
# machine has no Homebrew yet. An absent prefix adds nothing.
for p in /opt/homebrew /usr/local
    if test -d $p/bin
        set -gx PATH $p/bin $PATH
        break
    end
end
# ~/.local/bin on PATH. Appended, not prepended: the Homebrew prefix
# above sorts ahead of it, so brew's mise wins.
if test -d $HOME/.local/bin
    set -gx PATH $PATH $HOME/.local/bin
end

# The Secure Enclave as ssh's security-key provider; the same export zshenv
# carries, needed for the sk keys (~/.ssh/id_ecdsa_sk) fish shells sign with.
set -gx SSH_SK_PROVIDER /usr/lib/ssh-keychain.dylib

# mise activation: the live ~/.config/fish/config.fish is a copy; mise
# appends its managed activation block to it (the
# ~/.config/fish/config.fish/activate dotfiles entry). The static PATH
# lines above must precede that block.

if status is-interactive
    alias ll "ls -alh"

    # `..` as an abbreviation rather than a function: fish's parser rejects
    # `..` as a function name, but an abbreviation expands `..` to `cd ..`.
    abbr .. "cd .."

    if type -q starship
        starship init fish | source
    end
end
