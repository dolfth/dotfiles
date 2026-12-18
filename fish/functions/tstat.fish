# Show Tailscale peers. Use the brew CLI when it is on PATH; otherwise use
# the app binary. `tstat --active` lists live peers only.
function tstat --description 'Show the Tailscale peers'
    if command -sq tailscale
        tailscale status $argv
    else
        /Applications/Tailscale.app/Contents/MacOS/Tailscale status $argv
    end
end
