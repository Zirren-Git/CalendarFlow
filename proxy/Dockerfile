FROM dart:3.13 AS build

WORKDIR /app
COPY packages/gtc /app/packages/gtc
COPY packages/skola24 /app/packages/skola24
COPY proxy /app/proxy

WORKDIR /app/proxy
RUN dart pub get --enforce-lockfile
RUN dart compile exe bin/server.dart -o /app/gtc-proxy

FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install --yes --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 proxy \
    && useradd --system --uid 10001 --gid proxy --no-create-home proxy

COPY --from=build --chown=10001:10001 /app/gtc-proxy /app/gtc-proxy

USER 10001:10001
ENV HOST=0.0.0.0
ENV PORT=8080
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD ["/app/gtc-proxy", "--health-check"]

ENTRYPOINT ["/app/gtc-proxy"]
