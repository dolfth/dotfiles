# shellcheck shell=bash
# Shared UI defaults domains, sourced by defaults-snapshot and system-check.
_UI_DOMAINS=(
  com.apple.dock com.apple.spaces com.apple.WindowManager
  com.apple.finder com.apple.menuextra.clock NSGlobalDomain
  com.apple.NetworkBrowser com.apple.LaunchServices
  com.apple.print.PrintingPrefs
  com.apple.HIToolbox com.apple.driver.AppleBluetoothMultitouch.trackpad
  com.apple.desktopservices com.apple.screencapture
  com.apple.ActivityMonitor com.apple.ImageCapture
  com.apple.TimeMachine com.apple.commerce
  com.apple.mail com.apple.TextEdit
  com.apple.Displays-Settings.extension
)

# Export domains for before/after hashes. Include controlcenter and the
# per-host NSGlobalDomain.
snap() {
  for d in "${_UI_DOMAINS[@]}"; do
    defaults export "$d" - 2>/dev/null || true
  done
  defaults -currentHost export com.apple.controlcenter - 2>/dev/null || true
  defaults -currentHost export NSGlobalDomain - 2>/dev/null || true
}
