[![Docker Image CI](https://github.com/beevelop/docker-nginx-basic-auth/actions/workflows/docker.yml/badge.svg)](https://github.com/beevelop/docker-nginx-basic-auth/actions/workflows/docker.yml)
[![Docker Pulls](https://img.shields.io/docker/pulls/beevelop/nginx-basic-auth)](https://hub.docker.com/r/beevelop/nginx-basic-auth)
[![GitHub release](https://img.shields.io/github/v/release/beevelop/docker-nginx-basic-auth)](https://github.com/beevelop/docker-nginx-basic-auth/releases)

# Nginx Basic Auth proxy

Protect an HTTP service behind nginx with HTTP Basic authentication. This image uses nginx 1.30.8 stable on Alpine and listens on container port 80. The nginx master initializes the configuration and workers run as the `nginx` user.

## Quickstart

Use Docker Compose and an `htpasswd` file. On Debian and Ubuntu, install `apache2-utils` if `htpasswd` is missing.

```sh
git clone https://github.com/beevelop/docker-nginx-basic-auth.git
cd docker-nginx-basic-auth
(umask 077; htpasswd -cB users.htpasswd alice)
docker compose -f docker-stack.yml up -d
curl -u alice http://127.0.0.1:8080/
```

Run `htpasswd -B users.htpasswd another-user` to add users. Omit `-c` when updating an existing file. The example proxies a welcome page on the Compose network, where only the proxy is exposed to the host. Change the `web` service to your upstream and set `FORWARD_PORT` if it listens on another port. Run `docker compose -f docker-stack.yml down` to stop the example. This example binds to loopback in Compose. Swarm ingress publishes on all host interfaces even when a loopback address is specified.

## Configuration

| Variable | Default | Description |
| --- | --- | --- |
| `HTPASSWD_FILE` | | Path inside the container to a readable `htpasswd` file. Prefer a Compose secret or a read-only mount. |
| `HTPASSWD` | | Inline `htpasswd` records separated by newlines. Single-quote literal records to protect `$` characters in hashes. |
| `FORWARD_HOST` | `web` | Upstream hostname or IPv4 address, resolvable inside the container. |
| `FORWARD_PORT` | `80` | Upstream HTTP port. |

Supply exactly one credential option. Upgrading from an older image requires configuring your own credentials if the deployment used the previous `foo` / `bar` default. Existing `HTPASSWD` records continue to work. Recreate the proxy to apply credential changes or resolve a replaced upstream hostname again.

For plain `docker run`, attach both containers to the same user-defined network and use the upstream container name as `FORWARD_HOST`. Mount the credentials file with `--mount type=bind,src="$(pwd)/users.htpasswd",dst=/run/secrets/proxy_users,readonly` and set `-e HTPASSWD_FILE=/run/secrets/proxy_users`. For remote clients, terminate HTTPS at a trusted gateway in front of this proxy. The proxy consumes the Basic credentials and omits the `Authorization` header when forwarding upstream.

## Build and test

```sh
docker build -t nginx-basic-auth:local .
bash .github/scripts/smoke.sh nginx-basic-auth:local
```

Pull requests build and exercise the proxy without registry credentials. GitHub Actions publishes from `latest` and `v*.*.*` release tags, with a weekly scheduled refresh of `nightly` and `latest`. Prefer a release tag or image digest when deploying.

---

## Related Beevelop images

| Badge | Pulls | Build Status | Release Date | Release |
| --- | --- | --- | --- | --- |
| [![base](https://img.shields.io/badge/beevelop%2Fbase-grey?style=flat-square&logo=github)](https://github.com/beevelop/docker-base) | ![Docker Pulls](https://img.shields.io/docker/pulls/beevelop/base.svg?style=flat-square) | ![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/beevelop/docker-base/docker.yml?style=flat-square) | ![GitHub Release Date](https://img.shields.io/github/release-date/beevelop/docker-base?style=flat-square) | ![GitHub release](https://img.shields.io/github/release/beevelop/docker-base.svg?style=flat-square) |
| [![java](https://img.shields.io/badge/beevelop%2Fjava-grey?style=flat-square&logo=github)](https://github.com/beevelop/docker-java) | ![Docker Pulls](https://img.shields.io/docker/pulls/beevelop/java.svg?style=flat-square) | ![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/beevelop/docker-java/docker.yml?style=flat-square) | ![GitHub Release Date](https://img.shields.io/github/release-date/beevelop/docker-java?style=flat-square) | ![GitHub release](https://img.shields.io/github/release/beevelop/docker-java.svg?style=flat-square) |
| [![android](https://img.shields.io/badge/beevelop%2Fandroid-grey?style=flat-square&logo=github)](https://github.com/beevelop/docker-android) | ![Docker Pulls](https://img.shields.io/docker/pulls/beevelop/android.svg?style=flat-square) | ![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/beevelop/docker-android/docker.yml?style=flat-square) | ![GitHub Release Date](https://img.shields.io/github/release-date/beevelop/docker-android?style=flat-square) | ![GitHub release](https://img.shields.io/github/release/beevelop/docker-android.svg?style=flat-square) |
| [![android-nodejs](https://img.shields.io/badge/beevelop%2Fandroid_nodejs-grey?style=flat-square&logo=github)](https://github.com/beevelop/docker-android-nodejs) | ![Docker Pulls](https://img.shields.io/docker/pulls/beevelop/android-nodejs.svg?style=flat-square) | ![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/beevelop/docker-android-nodejs/docker.yml?style=flat-square) | ![GitHub Release Date](https://img.shields.io/github/release-date/beevelop/docker-android-nodejs?style=flat-square) | ![GitHub release](https://img.shields.io/github/release/beevelop/docker-android-nodejs.svg?style=flat-square) |
| [![cordova](https://img.shields.io/badge/beevelop%2Fcordova-grey?style=flat-square&logo=github)](https://github.com/beevelop/docker-cordova) | ![Docker Pulls](https://img.shields.io/docker/pulls/beevelop/cordova.svg?style=flat-square) | ![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/beevelop/docker-cordova/docker.yml?style=flat-square) | ![GitHub Release Date](https://img.shields.io/github/release-date/beevelop/docker-cordova?style=flat-square) | ![GitHub release](https://img.shields.io/github/release/beevelop/docker-cordova.svg?style=flat-square) |
| [![ionic](https://img.shields.io/badge/beevelop%2Fionic-grey?style=flat-square&logo=github)](https://github.com/beevelop/docker-ionic) | ![Docker Pulls](https://img.shields.io/docker/pulls/beevelop/ionic.svg?style=flat-square) | ![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/beevelop/docker-ionic/docker.yml?style=flat-square) | ![GitHub Release Date](https://img.shields.io/github/release-date/beevelop/docker-ionic?style=flat-square) | ![GitHub release](https://img.shields.io/github/release/beevelop/docker-ionic.svg?style=flat-square) |
| [![nginx-basic-auth](https://img.shields.io/badge/beevelop%2Fnginx_basic_auth-grey?style=flat-square&logo=github)](https://github.com/beevelop/docker-nginx-basic-auth) | ![Docker Pulls](https://img.shields.io/docker/pulls/beevelop/nginx-basic-auth.svg?style=flat-square) | ![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/beevelop/docker-nginx-basic-auth/docker.yml?style=flat-square) | ![GitHub Release Date](https://img.shields.io/github/release-date/beevelop/docker-nginx-basic-auth?style=flat-square) | ![GitHub release](https://img.shields.io/github/release/beevelop/docker-nginx-basic-auth.svg?style=flat-square) |
