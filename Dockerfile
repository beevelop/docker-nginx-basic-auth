FROM nginx:1.30.8-alpine-slim@sha256:e9eaa7298465eab06d618c51556fdcf3fb5061f9ff40bd28ee898fbd7ee7f900

ENV FORWARD_HOST=web \
    FORWARD_PORT=80

COPY auth.conf /opt/nginx-basic-auth/auth.conf.template
COPY --chmod=0755 launch.sh /usr/local/bin/launch.sh

ENTRYPOINT ["/usr/local/bin/launch.sh"]
CMD ["nginx", "-g", "daemon off;"]
