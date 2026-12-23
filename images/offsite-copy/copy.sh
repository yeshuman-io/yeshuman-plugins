#!/usr/bin/env bash
# Dump DATABASE_URL, encrypt it to AGE_RECIPIENT, upload it, and check that it arrived.
# The private key is never here: this job can write copies but cannot read one.
#
#   DATABASE_URL           the database to copy
#   COPY_NAME              folder in the bucket, for example acme/production
#   AGE_RECIPIENT          age public key (age1...)
#   S3_ENDPOINT, S3_BUCKET https://<account>.r2.cloudflarestorage.com and the bucket's name
#   S3_ACCESS_KEY_ID, S3_SECRET_ACCESS_KEY, S3_REGION (default auto)
#
# To read a copy back:
#   age -d -i key.txt copy.dump.age | pg_restore --no-owner -d <empty database>
set -euo pipefail
umask 077

for name in DATABASE_URL COPY_NAME AGE_RECIPIENT S3_ENDPOINT S3_BUCKET S3_ACCESS_KEY_ID S3_SECRET_ACCESS_KEY; do
  [ -n "${!name:-}" ] || { echo "Missing $name" >&2; exit 2; }
done

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

s3() {
  # s3 <sha256 of the body> <curl arguments>. Storage refuses a body that does not match the hash.
  # Credentials go in through a file, so they never show in the process list.
  local hash="$1"
  shift
  curl --silent --show-error --fail --retry 4 --retry-delay 5 --connect-timeout 20 \
    --aws-sigv4 "aws:amz:${S3_REGION:-auto}:s3" --header "x-amz-content-sha256: $hash" \
    --config "$work/curl.conf" "$@"
}
printf 'user = "%s:%s"\n' "$S3_ACCESS_KEY_ID" "$S3_SECRET_ACCESS_KEY" > "$work/curl.conf"

pg_dump --format=custom --compress=zstd:3 --file="$work/copy.dump" "$DATABASE_URL"
tables="$(pg_restore --list "$work/copy.dump" | grep -c ' TABLE DATA ' || true)"
[ "$tables" -gt 0 ] || { echo "The dump holds no table data; nothing uploaded" >&2; exit 1; }

age --recipient "$AGE_RECIPIENT" --output "$work/copy.dump.age" "$work/copy.dump"
size="$(stat -c %s "$work/copy.dump.age")"

key="$COPY_NAME/$(date -u +%Y-%m-%dT%H%M%SZ).dump.age"
url="${S3_ENDPOINT%/}/$S3_BUCKET/$key"
s3 "$(sha256sum "$work/copy.dump.age" | cut -d' ' -f1)" --upload-file "$work/copy.dump.age" --output /dev/null "$url"

stored="$(s3 "$(sha256sum < /dev/null | cut -d' ' -f1)" --head "$url" | tr -d '\r' | awk 'tolower($1) == "content-length:" { print $2 }')"
[ "$stored" = "$size" ] || { echo "Uploaded $size bytes but storage reports ${stored:-none}" >&2; exit 1; }

echo "Copied $tables tables to $key ($size bytes, encrypted)"
