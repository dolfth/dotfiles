# Check the fixed server ports: 9292 for the pool entry point and 8000/8200
# for the internal model engines.
function port --description 'Show what is listening on a port'
    if test -z "$argv"
        echo "usage: port <port>" >&2
        return 1
    end
    lsof -nP -iTCP:$argv -sTCP:LISTEN
end
