FROM nginx:1.31.10-alpine@sha256:7fc0fb4af7bf006aeb31aea88069976060f8f0a0a86b667126742cc17f4e31ae

ENV HTPASSWD='foo:$apr1$odHl5EJN$KbxMfo86Qdve2FH4owePn.' \
    FORWARD_PORT=80 \
    FORWARD_HOST=web

WORKDIR /opt

# Apply Alpine security fixes available ahead of the pinned nginx image refresh.
RUN apk upgrade --no-cache busybox busybox-binsh libcrypto3 libssl3 libxml2 zlib \
    && apk add --no-cache gettext

COPY auth.conf auth.htpasswd launch.sh ./

# Preserve the published file permissions and disable root login.
RUN chmod 0644 auth.conf auth.htpasswd \
    && chmod 0755 launch.sh \
    && sed -i -e 's/^root::/root:!:/' /etc/shadow

CMD ["./launch.sh"]
