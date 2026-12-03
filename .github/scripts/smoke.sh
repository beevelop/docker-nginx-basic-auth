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

cat > "$scratch/backend.conf" <<'NGINX'
server {
    listen 8081;
    location / {
        return 200 "auth=$http_authorization uri=$request_uri";
    }
}
NGINX
record="smoke:$(openssl passwd -apr1 smoke-password)"
# bcrypt fixture for smoke-password, matching the README’s htpasswd -B example.
printf '%s\n' 'smoke:$2y$05$ABCDEFGHIJKLMNOPQRSTUOAkTpB.z20KXyNR5j2rJdcYl4myGhdKu' > "$scratch/users.htpasswd"

# Without credentials, require the specific configuration error.
if result=$(docker run --rm "$image" 2>&1); then
    echo 'The proxy started without credentials.' >&2
    exit 1
fi
[[ "$result" == *'Set HTPASSWD or HTPASSWD_FILE'* ]]

# Reject a value that would terminate the proxy_pass directive.
if result=$(docker run --rm -e FORWARD_HOST='backend;#' -e HTPASSWD="$record" "$image" 2>&1); then
    echo 'The proxy accepted an invalid upstream hostname.' >&2
    exit 1
fi
[[ "$result" == *'FORWARD_HOST must be'* ]]

docker network create "$network" >/dev/null
docker run -d --name "$backend" --network "$network" --network-alias backend \
    --mount "type=bind,src=$scratch/backend.conf,dst=/etc/nginx/conf.d/default.conf,readonly" \
    --entrypoint nginx "$image" -g 'daemon off;' >/dev/null

for credential_mode in file inline; do
    if [[ "$credential_mode" == file ]]; then
        credential_args=(
            -e HTPASSWD_FILE=/run/secrets/proxy_users
            --mount "type=bind,src=$scratch/users.htpasswd,dst=/run/secrets/proxy_users,readonly"
        )
    else
        credential_args=(-e HTPASSWD="$record")
    fi
    docker run -d --name "$proxy" --network "$network" -p 127.0.0.1::80 \
        -e FORWARD_HOST=backend -e FORWARD_PORT=8081 "${credential_args[@]}" "$image" >/dev/null
    endpoint="http://$(docker port "$proxy" 80/tcp)/probe?one=two"

    for _ in {1..20}; do
        if status=$(curl --noproxy '*' -s -o /dev/null -w '%{http_code}' --max-time 2 "$endpoint"); then
            break
        fi
        sleep 1
    done
    [[ "$status" == 401 ]]
    [[ $(curl --noproxy '*' -s -o /dev/null -w '%{http_code}' --max-time 3 \
        -u smoke:wrong-password "$endpoint") == 401 ]]
    [[ $(curl --noproxy '*' -fsS --max-time 3 -u smoke:smoke-password "$endpoint") \
        == 'auth= uri=/probe?one=two' ]]
    docker rm -f "$proxy" >/dev/null
    printf 'Proxy passed with %s credentials.\n' "$credential_mode"
done
