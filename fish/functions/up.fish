function up --description 'Upgrade macOS software: Command Line Tools, mise packages, App Store, mise tools'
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

    # mise owns the declared packages ([bootstrap.packages]). The manager
    # decides which version is current. macos-app stays out: its upgrade
    # installs the declared version over a newer Sparkle bundle.
    mise bootstrap packages upgrade --manager brew

    # mise leaves brew-managed casks alone: installed and managed by
    # Homebrew, leaving unchanged. brew upgrades them; brew owns the
    # receipts for all of them.
    brew update; and brew upgrade --cask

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

    # mise owns the declared tool versions. Where modules declare none,
    # `mise upgrade` has nothing to do.
    mise upgrade

    # LuxMini is a macos-app package in mise.gza.toml. Bump the version and
    # sha256 there; the next mise bootstrap installs the new pin.
end
