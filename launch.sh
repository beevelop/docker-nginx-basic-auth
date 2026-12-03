#!/bin/sh
set -eu

if [ "$1" != nginx ]; then
    exec "$@"
fi

case "$FORWARD_HOST" in
    ''|*[!a-zA-Z0-9._-]*)
        echo 'FORWARD_HOST must be a DNS name or IPv4 address.' >&2
        exit 1
        ;;
esac

case "$FORWARD_PORT" in
    ''|*[!0-9]*|??????*)
        echo 'FORWARD_PORT must be an integer from 1 to 65535.' >&2
        exit 1
        ;;
esac
if [ "$FORWARD_PORT" -lt 1 ] || [ "$FORWARD_PORT" -gt 65535 ]; then
    echo 'FORWARD_PORT must be an integer from 1 to 65535.' >&2
    exit 1
fi

if [ -n "${HTPASSWD:-}" ] && [ -n "${HTPASSWD_FILE:-}" ]; then
    echo 'Set only one of HTPASSWD or HTPASSWD_FILE.' >&2
    exit 1
fi
if [ -z "${HTPASSWD:-}" ] && [ -z "${HTPASSWD_FILE:-}" ]; then
    echo 'Set HTPASSWD or HTPASSWD_FILE before starting the proxy.' >&2
    exit 1
fi

umask 077
password_file=$(mktemp /etc/nginx/.auth.htpasswd.XXXXXX)
trap 'rm -f "$password_file"' EXIT
if [ -n "${HTPASSWD_FILE:-}" ]; then
    cat "$HTPASSWD_FILE" > "$password_file"
else
    printf '%s\n' "$HTPASSWD" > "$password_file"
fi
if ! grep -qE '^[^:#[:space:]][^:]*:[^[:space:]]+' "$password_file"; then
    echo 'Supply at least one htpasswd entry.' >&2
    exit 1
fi
chgrp nginx "$password_file"
chmod 0640 "$password_file"
mv -f "$password_file" /etc/nginx/auth.htpasswd
trap - EXIT

rm -f /etc/nginx/conf.d/default.conf
umask 022
envsubst '${FORWARD_HOST} ${FORWARD_PORT}' \
    < /opt/nginx-basic-auth/auth.conf.template \
    > /etc/nginx/conf.d/auth.conf

exec "$@"
