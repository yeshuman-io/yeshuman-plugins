# deploy/ (managed by Yes Human)

Railway builds this pack's services from these files, with the service settings below. Do not edit them in a pack PR; file an `agent-feedback` issue instead.

| Service | Builds | Health check |
|---------|--------|--------------|
| `<handle>-api` | `deploy/api.Dockerfile` (a Node stage first writes `config/screen-map.json` from platform and pack screens; the pack does not commit it; on staging and PR environments a second Node stage builds the pack's Storybook, which the API serves at `/storybook/` to Platform and Developer people); pre-deploy `sh /app/tenant-pack/deploy/predeploy.sh` | `/ping`, 600 s |
| `<handle>-ui` | `deploy/ui.Dockerfile` | `/`, 300 s |
| `<handle>-jobs` (packs with a `jobs/` board) | `jobs/Dockerfile` (root directory `/jobs`) | `/`, 300 s |

These are settings on each Railway service, not files in this repo: Railway deprecated config files (`railway.toml`), and stops reading them on 2027-01-01. `yeshuman-ops` holds the one copy (`scripts/railway_settings.py`) and writes it when it creates a service or moves one over (`scripts/railway_config_cutover.py`). Builder is Dockerfile, restart policy is on failure, and the start command is each Dockerfile's `CMD` (a shell, so `$PORT` expands). Change a setting there, not in the dashboard, so new packs and production get it too.

The pre-deploy is `sh /app/tenant-pack/deploy/predeploy.sh` (migrate, then `bootstrap_tenant`). It is a script because Railway runs a Dockerfile service's commands in exec form: the earlier `python manage.py migrate && python manage.py bootstrap_tenant` string only ever migrated, so no staging was seeded. `GET /api/health` → `bootstrapped` shows whether `bootstrap_tenant` has run.

## Platform ref

`clone-platform.sh` picks the platform ref to build, first match wins:

1. `YESHUMAN_PLATFORM_REF` on the service. Every **staging** service sets it to `staging`, so staging always builds the platform's newest tested work.
2. `deploy/platform-ref` (first non-comment line). This is **production's pin**: a `prod/<UTC>` tag that `yeshuman-ops` `scripts/promote.py platform` created. Production services leave `YESHUMAN_PLATFORM_REF` unset so this file decides.
3. `master`, when neither is set.

Moving production to a newer platform is a pack change: a PR to `staging` that edits only `deploy/platform-ref` (`yeshuman-ops` `scripts/pin_platform.py <handle>` opens it), then the usual promote. The pack code and the platform version reach production together, and promoting the platform moves no tenant. `deploy/platform-ref` is the pack's own file: template refreshes create it when missing and never overwrite it.

## Seeding by environment

`bootstrap_tenant` reads `RAILWAY_ENVIRONMENT_NAME`. **production** never gets `seeds/demo.yaml` users (their passwords are committed). **staging** and PR environments get them, with their yaml passwords reset on each deploy. `SEED_DEPLOYMENT_USERS` is optional on Railway. Accounts that must exist in production go in `SEED_DEPLOYMENT_USERS` in the dashboard, never in `seeds/demo.yaml`. Full table: platform `docs/TENANT_REPOS.md` (Railway bootstrap).

## Reference variables

Use `${{…}}` references in every environment, production included. PR environments copy `staging`, so its references resolve to each PR's own services and domains:

- api: `DATABASE_URL=${{<handle>-db.DATABASE_URL}}`, `REDIS_URL=${{<handle>-redis.REDIS_URL}}`, `ALLOWED_HOSTS` with `${{RAILWAY_PUBLIC_DOMAIN}}`, `CORS_ALLOWED_ORIGINS` and `FRONTEND_*` bases with `https://${{<handle>-ui.RAILWAY_PUBLIC_DOMAIN}}`.
- ui: `VITE_API_URL=https://${{<handle>-api.RAILWAY_PUBLIC_DOMAIN}}`, `VITE_ALLOWED_HOSTS` with `${{RAILWAY_PUBLIC_DOMAIN}}`, `VITE_CSRF_COOKIE_NAME` when the API uses a non-default `CSRF_COOKIE_NAME` (must match the API value; inlined at build time).
- jobs: `PUBLIC_JOBS_API_ORIGIN=https://${{<handle>-api.RAILWAY_PUBLIC_DOMAIN}}`.

With a custom domain attached, `RAILWAY_PUBLIC_DOMAIN` resolves to it, so the same references give branded URLs in production. Only an extra domain Railway does not resolve is typed, once, as a shared variable (`UI_HOST`) and referenced (`https://${{shared.UI_HOST}}`). PR builds also rewrite the API URL to the PR environment's own API (`RAILWAY_SERVICE_<HANDLE>_API_URL`), which is why `ui.Dockerfile` declares those `ARG`s. `yeshuman-ops` `scripts/railway_refs.py` flags any value typed in where a reference belongs. Full convention: platform `docs/RAILWAY.md` (Reference-variable convention).

## Smoke check

```bash
uv run --with pyyaml deploy/smoke.py --api https://<handle>-api-staging.up.railway.app \
  --ui https://<handle>-ui-staging.up.railway.app
```

This checks health, `bootstrapped`, UI, and one demo login. A pack with a jobs board adds `--record /api/public/opportunities`. Use the PR environment's URLs from the Railway PR comment for a preview.
