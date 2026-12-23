# One nightly, encrypted copy of a Postgres database to S3-compatible storage outside the host.
FROM postgres:18-bookworm
RUN apt-get update \
    && apt-get install -y --no-install-recommends age ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*
COPY copy.sh /usr/local/bin/offsite-copy
USER postgres
ENTRYPOINT ["bash", "/usr/local/bin/offsite-copy"]
