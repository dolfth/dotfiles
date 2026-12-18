# Check the fixed server ports: 9292 for the pool entry point and 8000/8100
# for the internal splash engines.
function port --description 'Show what is listening on a port'
    if test -z "$argv"
        echo "usage: port <port>" >&2
        return 1
    end
    lsof -nP -iTCP:$argv -sTCP:LISTEN
end
