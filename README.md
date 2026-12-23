# Yes Human plugins

Cursor plugins for teams building on the Yes Human platform.

## `yeshuman-pack`

For agents working in a Yes Human **tenant pack** (a repo with `yeshuman.yaml` at its root):

| Piece | What it does |
|-------|--------------|
| Rule `platform-readonly` | `.platform/` is a read-only platform checkout; never commit from it. |
| Rule `agent-actions` | On `actions.py`, `facts.py` and `config/*.json`: agent capabilities are declared domain actions; follow `yeshuman-agent-actions`. |
| Rule `ontology-steward` | Always on: before a new model, app, config key, hardcoded list or UI noun, follow `yeshuman-ontology-steward` and record a design record. |
| Skill `yeshuman-pack-orientation` | The pack/platform split, install and run, "what is it?" before the pack-or-platform decision. |
| Skill `yeshuman-ontology-steward` | Design review before code: restate the request, map it onto existing platform abstractions, name the shortcut, offer choices, append a design record to the pack's `docs/ontology/decisions.md`, then hand off (build, `platform-request` or `design-review`). Tenant-neutral; each pack keeps its own words in `docs/ontology/vocabulary.md`. |
| Skill `yeshuman-pack-feature` | Building through config and the Django / UI plugin contracts, then verifying. |
| Skill `yeshuman-agent-actions` | Agent capabilities as declared domain actions: `actions.py` per app, listed in `PLUGIN.actions`; kinds, scopes, typed inputs and results, context from `ctx`; `domain.action` references in prompts and config; the pack's `check_actions` and terminology tests. |
| Skill `yeshuman-platform-request` | Raising a platform change as a `platform-request` issue (template in the pack's `.github/ISSUE_TEMPLATE/`), or a `## Platform request` PR-body section when issue creation fails; what to do when the platform PR lands. |
| Skill `yeshuman-platform-upgrade` | Catching the pack's `requires_product` pin up to the latest platform minor in its own PR (a feature PR raises it only when the feature needs it, with a `## Platform pin` note) (`contract_status.py`, reinstall, test, squash-merge to `staging`); staying pinned with `platform_pin:`; majors are never self-upgraded. |
| Skill `yeshuman-plan-to-make-a-plan` | Planning a Linear issue with the user (discovery, pack vs platform, where it lives) before any build. Slash command `/yeshuman-plan-to-make-a-plan`. |
| Skill `yeshuman-linear` | Writing Linear issues for stakeholders (outcome titles that stand alone, BDD-style scenarios where useful, no implementation detail), reporting bugs so others can reproduce them, and posting evidence with how to verify; includes `linear_evidence.py` for the no-MCP path. |

### Install

Cursor Dashboard → **Plugins & MCPs** → **Add Marketplace** → **Import from Repo** → `https://github.com/yeshuman-io/yeshuman-plugins`. Then set `yeshuman-pack` to **Default On** (or **Required**) for the team.

## Pack template

`templates/pack/` holds the files a pack needs to be a runnable Cursor Cloud workspace: `AGENTS.md`, `.cursor/install.sh` (clones the platform into `.platform/` with the `YESHUMAN_PLATFORM_TOKEN` secret), `.cursor/environment.json`, `.cursor/Dockerfile` (one `FROM` line, see below), `deploy/` (Railway Dockerfiles that clone the platform, a `README.md` with config paths, seeding by environment and the reference-variable convention, and `smoke.py` for checking a deployed environment), `.dockerignore`, `.gitignore`, `CLAUDE.md` (imports `AGENTS.md` and the always-on rules for Claude Code), `.github/pull_request_template.md` (with the `## Design record` section), and `.github/ISSUE_TEMPLATE/` (`platform-request.md`, `design-review.md`). `apply_pack_template.sh` also creates the `platform-request`, `agent-feedback` and `design-review` labels from `.github/labels.tsv` through `scripts/ensure_pack_labels.sh` when its `gh` login has Issues: write; otherwise it prints the command to run.

**Interim (until team marketplace Cloud attach works):** the template also copies `yeshuman-*` project skills into `.cursor/skills/` and the `platform-readonly`, `ontology-steward` and `agent-actions` rules into `.cursor/rules/`. Cloud Agents load those from the pack clone, so a Teams account is not required for this fallback. Canonical skill and rule source remains `plugins/yeshuman-pack/`; keep `templates/pack/.cursor/skills` and `.cursor/rules` byte-identical copies of it. Do not bake the plugin into `install.sh`, `Dockerfile`, or `environment.json`. Drop this copy once team marketplace Cloud attach is reliable.

```bash
scripts/apply_pack_template.sh <pack_dir>   # fills handle and ports from yeshuman.yaml
```

Optional `origin_url` in `yeshuman.yaml` (a plain `https://` URL) adds a sentence to `AGENTS.md` telling agents to open and review pull requests on Origin at that URL. Without it, nothing is added.

Cloud secrets for the pack's Cursor team: `YESHUMAN_PLATFORM_TOKEN` (read access to the platform repo), `OPENAI_API_KEY`, optional `YESHUMAN_PLATFORM_REF` (default `master`) and `YESHUMAN_SEED_DEPLOYMENT_USERS`.

## Pack CI

Two reusable workflows run every pack's checks the same way. A pack calls them from `.github/workflows/ci.yml`, which the pack template writes (`templates/pack/.github/workflows/ci.yml`).

| Workflow | When | What | Time |
|----------|------|------|------|
| `pack-checks.yml` | Pull requests | The contribution check: `yeshuman check <handle> --quick` from the platform CLI (design drift, live lists, naming, SDK imports, the platform pin, doc links). Fails on any finding, since packs are kept at zero. | about 1 min |
| `pack-suite.yml` | PRs, push to `staging`, nightly, by hand | The pack's own tests (`yeshuman test <handle> --pack`) with Postgres 18 + pgvector, twice in parallel (a candidate and a baseline), then a compare job that fails only on new failures. A failed test is rerun once. Tests listed in the pack's `.github/ci/known-failures.txt` never block. | about 3 to 10 min |

The pack's `ci.yml` picks the two sides per event (a platform ref of `pin` means the tag in that checkout's `deploy/platform-ref`):

| Event | Job (check name) | Candidate | Baseline |
|-------|------------------|-----------|----------|
| Pull request (unless `CI_ON_PRS=off`) | `Tests vs base branch` | PR head on platform `staging` | base branch on platform `staging` |
| Push to `staging`, by hand | `Promotion gate` | this commit on its pin | `master` on its pin |
| Nightly | `Platform staging compatibility` | `staging` on platform `staging` | `master` on its pin |

`yeshuman-ops` `promote.py` reads the `Promotion gate` check on the commit it promotes. Pull requests run nothing by default, so merges to `staging` never wait on CI; the suite runs on the way to `master` instead. Set the repo or organisation variable `CI_ON_PRS=on` to run the fast checks and `Tests vs base branch` on PRs, and add `CI_PR_TESTS=off` to keep only the fast checks.

The helpers are in `ci/` (standard library Python). Callers pin `@main`.

Setup, once per organisation or repo:

- Variable `CI_RUNNER`: the `runs-on` label, such as `blacksmith-4vcpu-ubuntu-2404` or `ubuntu-latest`. Until it is set, every job is skipped. Optional `CI_RUNNER_SMALL` for the fast checks (such as `blacksmith-2vcpu-ubuntu-2404`).
- Secret `YESHUMAN_PLATFORM_TOKEN`: read access to the platform repo, the same kind of token the pack's Cloud workspace uses.

Switching runner provider is a change to `CI_RUNNER`, not to any workflow.

## Cloud base image

`images/cloud-base/Dockerfile` is the Cloud VM toolchain (Ubuntu 24.04, Postgres 18 + pgvector, Node 22 + pnpm 9, uv + Python 3.13). No platform or pack code. `.github/workflows/cloud-base.yml` publishes it to `ghcr.io/yeshuman-io/cloud-base` on merges to `main` that touch it, or by hand (**Actions** → **cloud-base image** → **Run workflow**).

`images/offsite-copy/` is a small job that dumps one Postgres database, encrypts it and uploads it to S3-compatible storage outside the host, for example Cloudflare R2. Run it nightly as a cron service next to the database, built from this folder and pinned to a commit. It holds only the public encryption key, so it cannot read a copy back. The settings and the restore command are at the top of `copy.sh`.

| Tag | Meaning |
|-----|---------|
| `:1` | Current toolchain; moves on non-breaking updates. Packs use this. |
| `:1.YYYYMMDD` | Immutable build, for rollback. |
| `:2` | Next breaking change (for example a new Postgres major); bump `MAJOR` in the workflow and move packs deliberately. |

Cursor picks up a moved tag on the next environment build.

## Contributing

This repo is public. It holds generic guidance only: no tenant names, no people's names (name the role, such as "platform owner" or "tenant owner"), no credentials or deployment details. `scripts/check_no_client_names.sh` and `scripts/check_no_people_names.sh` enforce the first two against Yes Human's private fleet list.
