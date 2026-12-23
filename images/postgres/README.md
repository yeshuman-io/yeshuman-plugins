# Database image

Postgres 18 with pgvector and PostGIS, on Debian trixie. Deployed databases and CI use the same image.

- `ghcr.io/yeshuman-io/postgres:18` follows the latest build. Use it for CI.
- `ghcr.io/yeshuman-io/postgres:18.<yyyymmdd>` is one build. Use it for deployed databases, so a
  redeploy never changes the image.

PostGIS does nothing until a migration runs `CREATE EXTENSION postgis`.

## Moving a deployed database onto it

It must already run Postgres 18. The data volume stays where it is; nothing is dumped or restored.

1. Back up the volume.
2. Set the database service's image to the dated tag and deploy. The database is down while it restarts.
3. Run `railway ssh --service <handle>-db -- after-image-change`. It rebuilds the indexes if the sort
   order changed, which it does when the old image was Debian bookworm. Tables are locked while their
   indexes rebuild. Running it again changes nothing.
4. Check the API's health endpoint and sign in.

## Going back

Set the image to `pgvector/pgvector:pg18-bookworm` or `pg18-trixie`, whichever the database came from.
If the Debian release differs, run the `after-image-change` script from this folder there too: that
image does not contain it. Nothing written since the change is lost.

This works until a table uses a PostGIS column. After that, restore the backup or fix forward.
