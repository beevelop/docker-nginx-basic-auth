#!/usr/bin/env bash
set -euo pipefail

image=$1
scratch=$(mktemp -d)
network="nginx-auth-smoke-${scratch##*.}"
backend="$network-backend"
proxy="$network-proxy"

cleanup() {
    local status=$?
    if (( status != 0 )); then
        docker logs "$proxy" 2>/dev/null || true
        docker logs "$backend" 2>/dev/null || true
    fi
    docker rm -f "$proxy" "$backend" >/dev/null 2>&1 || true
    docker network rm "$network" >/dev/null 2>&1 || true
    rm -rf "$scratch"
}
trap cleanup EXIT

# Keep the inherited entrypoint, working directory, command, port and signal.
docker image inspect "$image" --format '{{json .Config}}' | jq -e '
    .Entrypoint == ["/docker-entrypoint.sh"]
    and .Cmd == ["./launch.sh"]
    and .WorkingDir == "/opt"
    and .StopSignal == "SIGQUIT"
    and (.ExposedPorts | keys) == ["80/tcp"]
' >/dev/null
docker run --rm "$image" sh -ec '
    test "$PWD" = /opt
    test -x ./launch.sh && test -f auth.conf && test -f auth.htpasswd
    command -v envsubst >/dev/null
    command -v curl >/dev/null
    test -f /docker-entrypoint.d/20-envsubst-on-templates.sh
'
docker run --rm --user 65534:65534 "$image" sh -ec '
    test -r auth.conf && test -r auth.htpasswd && test -x launch.sh
'
docker run --rm "$image" nginx -v

cat > "$scratch/backend.conf" <<'NGINX'
server {
    listen 80;
    listen 1337;
    location / {
        return 200 "auth=$http_authorization port=$server_port uri=$request_uri";
    }
}
NGINX

docker network create "$network" >/dev/null
docker run -d --name "$backend" --network "$network" --network-alias web --network-alias custom \
    --mount "type=bind,src=$scratch/backend.conf,dst=/etc/nginx/conf.d/default.conf,readonly" \
    --entrypoint nginx "$image" -g 'daemon off;' >/dev/null

start_proxy() {
    docker run -d --name "$proxy" --network "$network" -p 127.0.0.1::80 "$@" "$image" >/dev/null
    endpoint="http://$(docker port "$proxy" 80/tcp)/probe?one=two"

    local status=
    for _ in {1..20}; do
        if status=$(curl --noproxy '*' -s -o /dev/null -w '%{http_code}' --max-time 2 "$endpoint") &&
            [[ "$status" == 401 ]]; then
            return
        fi
        sleep 1
    done
    printf 'Expected an anonymous 401, received %s\n' "$status" >&2
    return 1
}

check_credentials() {
    local credentials=$1
    local upstream_port=$2
    local authorization
    authorization=$(printf '%s' "$credentials" | base64 -w 0)
    [[ $(curl --noproxy '*' -fsS --max-time 3 -u "$credentials" "$endpoint") \
        == "auth=Basic $authorization port=$upstream_port uri=/probe?one=two" ]]
}

start_proxy
[[ $(curl --noproxy '*' -s -o /dev/null -w '%{http_code}' --max-time 3 \
    -u foo:wrong-password "$endpoint") == 401 ]]
curl --noproxy '*' -s -o /dev/null -D "$scratch/headers" --max-time 3 "$endpoint"
grep -Fiq 'WWW-Authenticate: Basic realm="Restricted"' "$scratch/headers"
check_credentials foo:bar 80
docker rm -f "$proxy" >/dev/null

printf -v records 'one:%s\ntwo:%s' "$(openssl passwd -apr1 first)" "$(openssl passwd -apr1 second)"
start_proxy -e FORWARD_HOST=custom -e FORWARD_PORT=1337 -e HTPASSWD="$records"
check_credentials one:first 1337
check_credentials two:second 1337
[[ $(curl --noproxy '*' -s -o /dev/null -w '%{http_code}' --max-time 3 -u foo:bar "$endpoint") == 401 ]]
docker rm -f "$proxy" >/dev/null

start_proxy -e HTPASSWD= -e FORWARD_HOST='[::1]' -e FORWARD_PORT=000080
docker exec "$proxy" grep -Fq 'http://[::1]:000080' /etc/nginx/conf.d/auth.conf
[[ $(curl --noproxy '*' -s -o /dev/null -w '%{http_code}' --max-time 3 -u foo:bar "$endpoint") == 401 ]]

printf 'Legacy defaults, inline authentication, upstream forwarding, and command overrides passed.\n'
