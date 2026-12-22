function up --description 'Upgrade macOS software: Command Line Tools, mise itself, brew packages, App Store, mise tools'
    # Install available Command Line Tools updates.
    for label in (softwareupdate -l 2>/dev/null | string match -r '(?<=Label: )Command Line Tools.*')
        sudo softwareupdate -i $label
    end

    set -l brew_prefix (brew --prefix 2>/dev/null)

    # Keep keg targets aligned. Restart agents whose targets changed.
    set -l servers splash llama-swap syncthing
    set -l agents llama-swap llama-swap syncthing
    set -l kegs_before
    if test -n "$brew_prefix"
        for s in $servers
            set -l link (readlink $brew_prefix/opt/$s 2>/dev/null)
            set -a kegs_before "$link/"
        end
    end

    # Let brew upgrade formulae and casks. mise cannot evaluate every tap formula.
    brew update; and brew upgrade

    # App Store auto-updates are disabled.
    type -q mas; and mise bootstrap packages upgrade --manager mas

    if test -n "$brew_prefix"
        set -l kegs_after
        for s in $servers
            set -l link (readlink $brew_prefix/opt/$s 2>/dev/null)
            set -a kegs_after "$link/"
        end
        for i in (seq (count $servers))
            if test "$kegs_before[$i]" != "$kegs_after[$i]"
                and launchctl print gui/(id -u)/dev.mise.$agents[$i] >/dev/null 2>&1
                launchctl kickstart -k gui/(id -u)/dev.mise.$agents[$i]
            end
        end
    end

    # mise self-update checks release signatures and age.
    # The gza pull daemon updates its own copy.
    mise self-update

    # Upgrade declared mise tools.
    mise upgrade

    # Update LuxMini's pin and sha256 in mise.gza.toml.
end
