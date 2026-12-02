# The servers live on fixed ports: 9292 for the pool entry point, 8080 for
# omlx, 8000 and 8100 for the internal splash engines. When one misbehaves,
# this is the first thing to try.
function port --description 'Show what is listening on a port'
    if test -z "$argv"
        echo "usage: port <port>" >&2
        return 1
    end
    lsof -nP -iTCP:$argv -sTCP:LISTEN
end
