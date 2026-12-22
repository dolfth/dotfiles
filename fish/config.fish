# Managed by mise.

# brew shellenv is unavailable on a fresh machine.
# Add the first existing brew bin directory to PATH.
for p in /opt/homebrew /usr/local
    if test -d $p/bin
        set -gx PATH $p/bin $PATH
        break
    end
end
# Append ~/.local/bin after existing PATH entries.
if test -d $HOME/.local/bin
    set -gx PATH $PATH $HOME/.local/bin
end

# Set the Secure Enclave provider for SSH signing.
set -gx SSH_SK_PROVIDER /usr/lib/ssh-keychain.dylib

# Keep static PATH lines above mise's activation block.

if status is-interactive
    alias ll "ls -alh"

    # Expand `..` because fish rejects it as a function name.
    abbr .. "cd .."

    if type -q starship
        starship init fish | source
    end
end
