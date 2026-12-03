function up --description 'Upgrade macOS software: Command Line Tools, mise itself, brew packages, App Store, mise tools'
    # macOS never installs Command Line Tools updates by itself, and brew
    # refuses to build from source with outdated ones.
    for label in (softwareupdate -l 2>/dev/null | string match -r '(?<=Label: )Command Line Tools.*')
        sudo softwareupdate -i $label
    end

    set -l brew_prefix (brew --prefix 2>/dev/null)

    # The dev.mise.* agents keep their old keg loaded until restart. Record
    # each keg's target, the "/" sentinel keeps absent kegs index-aligned,
    # and kickstart the ones that moved. splash has no agent of its own. A
    # moved splash keg restarts llama-swap, and llama-swap reloads its
    # engines on demand.
    set -l servers omlx splash llama-swap syncthing
    set -l agents omlx llama-swap llama-swap syncthing
    set -l kegs_before
    if test -n "$brew_prefix"
        for s in $servers
            set -l link (readlink $brew_prefix/opt/$s 2>/dev/null)
            set -a kegs_before "$link/"
        end
    end

    # Upgrades in the brew ecosystem stay with brew. mise cannot evaluate
    # every tap formula (omlx.rb reads MacOS inside on_macos; mise's
    # evaluator defines no MacOS constant) and an abort stops the whole
    # manager. mise defers brew-owned casks to brew anyway. brew upgrade
    # covers formulae and casks in one pass, as up did before the
    # migration. mise keeps the declaration, the install and the status.
    brew update; and brew upgrade

    # App Store auto-updates are off (com.apple.commerce AutoUpdate).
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

    # mise updates itself from its releases: signature checked, versions
    # at least 24 h old. Brew no longer owns mise; the package list has no
    # mise entry. The gza pull daemon keeps its own copy current through
    # --self-update.
    mise self-update

    # mise owns the declared tool versions. Where modules declare none,
    # `mise upgrade` has nothing to do.
    mise upgrade

    # LuxMini is a macos-app package in mise.gza.toml. Bump the version and
    # sha256 there; the next mise bootstrap installs the new pin.
end
