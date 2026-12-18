function up --description 'Upgrade macOS software: Command Line Tools, mise itself, brew packages, App Store, mise tools'
    # Install Command Line Tools updates; brew cannot build with outdated tools.
    for label in (softwareupdate -l 2>/dev/null | string match -r '(?<=Label: )Command Line Tools.*')
        sudo softwareupdate -i $label
    end

    set -l brew_prefix (brew --prefix 2>/dev/null)

    # Record keg targets before upgrading. The "/" sentinel keeps missing kegs
    # index-aligned. Kickstart agents whose targets moved; splash restarts
    # llama-swap, which reloads its engines on demand.
    set -l servers splash llama-swap syncthing
    set -l agents llama-swap llama-swap syncthing
    set -l kegs_before
    if test -n "$brew_prefix"
        for s in $servers
            set -l link (readlink $brew_prefix/opt/$s 2>/dev/null)
            set -a kegs_before "$link/"
        end
    end

    # Leave formula and cask upgrades to brew. mise cannot evaluate every tap
    # formula, and one failure stops the manager. brew upgrade handles both in
    # one pass; mise still declares, installs, and reports their status.
    brew update; and brew upgrade

    # App Store auto-updates are disabled (com.apple.commerce AutoUpdate).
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

    # mise self-update verifies release signatures and versions at least 24 h old.
    # The gza pull daemon updates its own copy with --self-update.
    mise self-update

    # mise upgrades declared tools; modules without tool pins need no action.
    mise upgrade

    # LuxMini is pinned in mise.gza.toml. Update its version and sha256 there.
end
