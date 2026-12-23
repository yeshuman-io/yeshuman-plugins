# Postgres 18 with pgvector and PostGIS: the one database image for deployed tenants and CI.
# Published as ghcr.io/yeshuman-io/postgres by .github/workflows/postgres-image.yml.
#
# The Debian release is pinned on purpose. Text indexes depend on the C library's sort order, so
# moving a database to another Debian release needs a REINDEX (see README.md). The floating
# `pg18` tag changed release without notice.
FROM pgvector/pgvector:pg18-trixie

LABEL org.opencontainers.image.source=https://github.com/yeshuman-io/yeshuman-plugins
LABEL org.opencontainers.image.description="Postgres 18 + pgvector + PostGIS 3 (Debian trixie)"
LABEL org.opencontainers.image.licenses=MIT

# The base image already has the PGDG apt source. No start-up scripts: a database gets PostGIS when
# a migration runs CREATE EXTENSION postgis, and is unchanged until then.
RUN apt-get update \
    && apt-get install -y --no-install-recommends postgresql-18-postgis-3 \
    && rm -rf /var/lib/apt/lists/*

COPY --chmod=755 after-image-change /usr/local/bin/after-image-change
