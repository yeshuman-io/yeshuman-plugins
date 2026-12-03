---
name: yeshuman-pack-feature
description: Build a feature or change inside a Yes Human tenant pack using the platform's extension points — yeshuman.yaml, config/api.json and config/ui.json, and the Django and UI plugin contracts — then run and verify it against the read-only platform, open the PR with evidence (yeshuman-linear-evidence), and self-merge to staging only when the high-confidence bar is met. When the change renders UI, read DESIGN_SYSTEM.md and the matching PLATFORM_UI_PATTERNS.md row, match the closest existing surface, reuse platform components, and name that pattern with a screenshot in the PR. A new model, app, migration, classifier profile, config key, hardcoded list or UI noun first goes through yeshuman-ontology-steward and needs a design record. Use once yeshuman-pack-orientation has decided the work is a pack change.
---

# Build in a Yes Human pack

## Before you start: design record

If the change adds a model, app or migration, a classifier profile, a config key, a hardcoded list or copy in code, a `plugin/shared` spec, an agent tool, or a new UI noun, run `yeshuman-ontology-steward` first. Build only from a design record with status `accepted` or `accepted_shortcut` in `docs/ontology/decisions.md` (or one handed to you in the kickoff, which you then append there). With no record, or one still `proposed`, stay in plan mode and say what is missing.

## Before you start: the platform pin

If `yeshuman-pack-orientation` reported the pack as `behind` or `mismatch` and this feature does not need anything newer than the current floor, the catch-up (`yeshuman-platform-upgrade`) goes first, in its own PR, merged to `staging` before this work starts.

**A feature PR may raise the floor only when the feature itself needs the newer contract** (it uses a slot, hook, export or field that first shipped in that version). Run `contract_status.py --write` in the feature PR, and add a `## Platform pin` section to the PR body: old pin → new pin, and what in this PR needs it (for example "uses `app.canvas.register`, contract 2.5"). A pure catch-up, where nothing in the feature needs the new version, still goes in its own PR first (`yeshuman-platform-upgrade`).

## Layout

```
yeshuman.yaml        # handle, domain, ports, modules, plugin, seeds, services, flags, compositions
config/api.json      # API slice: features, prompts, integrations
config/ui.json       # UI slice: theme, copy, nav, landing
plugin/django/       # PLUGIN = PluginConfig(...) in __init__.py; tenant-owned apps in plugin/django/<app>/
plugin/ui/           # register(app) in index.ts; tenant-owned pages in plugin/ui/<app>/
```

## Prefer config over code

Theme, copy, nav, landing content and feature flags are **config**. Reach for `plugin/` only when config cannot express the change.

Word lists, regexes, screen enums and user-facing copy are data (a database-authored standard or `config/ui.json`), not code. A `features.*` key must be read by something (`feature_enabled` / `feature_config` or pack code); do not add config nothing reads.

## Django plugin — `plugin/django/__init__.py`

```python
from yeshuman.sdk import PluginConfig

PLUGIN = PluginConfig(
    apps=(),          # extra INSTALLED_APPS (tenant-owned apps under plugin/django/<app>/)
    routers=(),       # Ninja routers mounted by the host
    actions=(),       # dotted modules that declare agent actions ("<app>.actions")
    foci={},          # core domain -> { focus: scope }, to give a core domain to a pack focus
    facts=(),         # chat-suggestion and MCP resource providers
    hooks={},         # core extension points (names in .platform/api/yeshuman/extensions.py)
    requires_product=">=4.0,<5",   # contract floor and ceiling; see yeshuman-platform-upgrade
)
```

When the change adds or edits an agent capability, follow `yeshuman-agent-actions`: declared domain actions in `plugin/django/<app>/actions.py`, never a hand-written tool.

Seeds are listed in `yeshuman.yaml` `seeds:`, not here.

A new model, app or classifier profile needs an accepted design record (`yeshuman-ontology-steward`) that says why no platform noun fits; a table named after a screen or a stakeholder word is the shortcut to avoid. Then put its migrations in the app's own `migrations/` folder. Generate them with the platform's manage.py pointed at this pack (`TENANT_ROOT` is set by the install).

## UI plugin — `plugin/ui/index.ts`

```ts
export function register(app: YeshumanPluginApi) {
  app.screens.add(screens)                       // plugin/ui/screens.ts: every screen, as data (.platform/docs/SCREEN_MAP.md)
  app.screens.mount('patient.example', ExamplePage)
  app.dashboard.section('patient', 'example')   // DashboardSectionName in .platform/ui/src/plugin/types.ts
  app.chrome.card({ hideDescription: true })
  app.publicShare.route({ path: '/s/:slug', element: PublicExamplePage })
}
```

The slots are defined by `YeshumanPluginApi` in `.platform/ui/src/plugin/types.ts`; read it for the current list. UI builds alias `@tenant/plugin` and `@tenant/ui-config` to this pack.

## When the change renders UI

When a change renders UI, read `.platform/docs/DESIGN_SYSTEM.md` and the matching row of `.platform/docs/PLATFORM_UI_PATTERNS.md`. Match the closest existing surface. Reuse the platform's shared components and design tokens; do not copy platform components into the pack. Do not invent a control where a platform pattern already exists (`window.confirm`, raw UUIDs, CSV pasted into a textarea).

### Pack components and stories

Your components start in the pack. A pack diverges from the platform's look by theme (`config/ui.json` `theme`), then by composing `@yeshuman/sdk` components into its own, then by hiding a platform screen (`overrides.<id>.hidden`) and adding its own with `screens.add`. It never replaces or copies a platform component to change it: when a platform component needs a different look, ask for a variant or a token with `yeshuman-platform-request`. When a component of yours has no domain words in it and the platform could use it too, say so in a platform request in neutral terms; do not hand over the pack's code. Rule: `.platform/docs/PLATFORM_PACK_BOUNDARY.md` § UI components.

Give each reusable pack component a `*.stories.tsx` next to it in `plugin/ui/`, importing only `@yeshuman/sdk` (plus `@storybook/react-vite` and your own files). The platform Storybook shows it under **Pack** for this tenant, in this pack's theme: `cd .platform/ui && VITE_CLIENT_CONFIG=<handle> TENANT_ROOT=$PWD/../.. pnpm storybook`. Stories get a signed-out `useAuth` and a query client; add a `MemoryRouter` decorator yourself when the component renders links. Story titles follow the platform's (`Catalog/<Group>/<Name>`), and Storybook adds the `Pack/` prefix.

A component that shows records other people or agents can change also has to be live, pointable by an agent and proven with a story that plays the changes: follow `yeshuman-live-components`.

If the slot you need does not exist, stop: that is a platform request. Follow `yeshuman-platform-request`: a `platform-request` issue on this pack, or a `## Platform request` section in this PR's body if issue creation fails.

## Canvases on pages you do not own (product contract 2.5.0)

To add a canvas or a full-page report or view to a platform-owned page (for example `/platform/skills-catalog`) or to an entity the platform shows, register it. Do not edit the page in `.platform/`, and do not rebuild the page in the pack.

```ts
app.canvases?.register({
  id: '<handle>.skill-pool',                         // prefix with your handle
  title: 'Skill pool',
  targets: [{ page: '/platform/skills-catalog' }, { entity: 'skill-domain' }],
  page: { screen: 'platform.skill_pool' },           // optional: full page at a screen declared in plugin/ui/screens.ts
  requiresProduct: '>=5,<6',
  render: SkillPoolCanvas,                           // gets canvasId, mode, params, entity, data, pagePath, close
  glance: SkillPoolGlance,                           // optional summary strip under the page header; gets open(), pagePath
})
```

- A `page` target (a route pattern; `:id` params reach the canvas) adds a launcher to that page's header and renders your `glance` under it, and `?canvas=<id>` opens it. Set `launcher: false` when the glance has its own button. An `entity` target adds a launcher wherever the platform renders `PluginCanvasLaunchers` for that kind. The current kinds and pages are listed in `.platform/docs/TENANT_REPOS.md` § Pack canvases.
- `render` fetches its own data from your pack routes or existing platform APIs with `authorizedFetch`. Lay it out with `ArtifactCanvasBody` when `mode` is `canvas`, and as page content when `mode` is `page`.
- Open a registered canvas from your own pages with `useOpenPluginCanvas()(id, { entity, data })`. Prefer this to calling `openCanvas` with ad hoc content when the same view is offered from more than one place.
- Raise `requiresProduct` (in the manifest and in `plugin/ui/index.ts`) to the contract that added any target you use. A manifest the platform cannot satisfy is skipped, not an error.
- Need a target the platform does not render yet (a new entity kind or row)? That is a platform request for a launcher placement, not a new slot.

## Verify

1. Restart the stack: `bash .platform/scripts/pack_workspace/run.sh`.
2. `cd .platform/cli && uv run yeshuman verify <handle>`.
3. UI type-check: `cd .platform/ui && pnpm type-check`.
4. Exercise the change in the browser on `ui_port`, and capture evidence as you go (`yeshuman-linear-evidence`: screenshot or video for UI, request/response or test output for backend).

## Ship

Commit only pack files (`.platform/` is git-ignored). Open a PR against `staging` describing the change, how you verified it (commands and results), the Railway preview link, and any platform request it depends on. Include the Given/When/Then "How to verify" block from `yeshuman-linear-evidence`, and fill the `## Design record` section from `.github/pull_request_template.md` (or write "No new nouns" when the steward did not apply). If the work is tied to a Linear issue, post the evidence comment on the issue too. When the change renders UI, the PR body names the pattern followed and includes a screenshot of the rendered UI.

## Skill tiers

Pack `.cursor/skills/` has three tiers:

| Tier | Names | Owner | On template refresh |
|------|-------|-------|--------------------|
| Yes Human | `yeshuman-*` (never `yh-*`) | Yes Human, from `yeshuman-plugins` | Overwritten |
| Adopted third-party | Original name, on the approved list (currently empty) | Yes Human approves | Kept |
| Pack-owned | Unprefixed, written for this pack | The pack | Never touched |

A pack-owned skill must not duplicate or override a `yeshuman-*` skill. Extend it by linking to the `yeshuman-*` skill and adding pack-specific detail, and do not restate or contradict its rules. You may write pack-owned skills. If one looks reusable across packs, also suggest it as a platform request (`yeshuman-platform-request`) or a skill request (an `agent-feedback` issue on this pack naming the skill). This is a recommendation, not a merge requirement. A copy of a platform skill (`.platform/.cursor/skills`) is not pack-owned: it needs approval as an adopted skill.

## Merge

You may squash-merge your own PR to `staging` only when **all** of these hold. CI is not required; your own runs are the evidence.

**`master` is production, and you never touch it.** Do not open a PR into `master`, merge to it, push to it or cherry-pick onto it, even when asked to "promote" or "release". Promotion is not a PR: Yes Human fast-forwards `master` to a `staging` commit that Railway staging has already built, using the ops promote tool. A hotfix is a normal PR into `staging`. If someone asks you to promote, say that it is a Yes Human step and leave it there. If a PR you find is based on `master`, retarget it to `staging` or leave a comment. Rule: platform `docs/TENANT_REPOS.md` § Promotion.

- Base is `staging`; the branch is cut from current `staging` with no unmerged parent PR (not stacked); the PR is not draft.
- Small: roughly 15 files and 800 changed lines or fewer, excluding tests.
- Pack files only (`plugin/`, `config/`, `seeds/`, `yeshuman.yaml`, `docs/ontology/`, pack-owned skills in `.cursor/skills/<unprefixed>/`). No `.platform/`, no copied platform code, no managed files (`.cursor/*` other than pack-owned skills, `deploy/*`, `.dockerignore`, `AGENTS.md`, `CLAUDE.md`, `.github/ISSUE_TEMPLATE/*`, `.github/pull_request_template.md`), no edits to `yeshuman-*` skills, and no new adopted skill without approval (see Skill tiers).
- Any platform slot it needs is already on platform `staging`. The pin covers it: either it already did, or this PR raises the floor because the feature needs it, with a `## Platform pin` section in the body saying why. A pin change with no feature need belongs in a catch-up PR instead.
- On the final head SHA, in your Cloud environment: install, `run.sh`, `yeshuman verify <handle>`, the pack tests for touched apps (new behaviour has a test), and `pnpm type-check` plus a browser check if UI changed.
- New migrations are additive, take the next number after `staging`, and no other open PR on this repo uses the same app and number.
- The Railway PR preview is deployed on the head SHA, every service is green (api, ui, jobs if present), and `deploy/smoke.py` passes against it (health, `bootstrapped`, UI loads, a demo login works). If PR previews do not deploy for this pack, say so in the PR and run the smoke check against `staging` after merging. A pin-only catch-up PR (`yeshuman-platform-upgrade`) may merge on its local tests while PR environments can't deploy, followed by the post-merge `staging` smoke check. Feature PRs still need the preview.
- No open review or comment asks for changes or a hold.
- The PR body has a `## Design record` section. Any new model, app, migration, classifier profile, config key or hardcoded list cites a decision in `docs/ontology/decisions.md` with status `accepted` or `accepted_shortcut`; a `proposed` record means leave the PR open.
- User-visible change (anything a person sees or does differently in the UI, the API or agent chat): the evidence comment from `yeshuman-linear-evidence` is posted on the Linear issue for the head SHA, and the PR body has the same "How to verify" block. When the change renders UI, that evidence names the pattern followed and includes a screenshot of the rendered UI. If Linear is unreachable (no MCP, bad key), the full evidence plus "How to verify" in the PR body counts instead. The PR must state `Linear evidence pending: <issue>: <reason>`, and the evidence is posted to Linear once access works. With no Linear issue, the PR body carries the evidence. "Not verified" items are fine to list, but no evidence for the change itself blocks a self-merge.

**Squash only.** Merge with `gh pr merge <n> --squash`, or through the API with `merge_method=squash`. The PR title becomes the commit title. Never use a merge commit or a rebase merge; `staging` history stays one commit per PR.

Otherwise leave the PR open and say what is missing. Always ask first for: auth, billing, outbound email or SMS, integrations or secrets, migrations that alter or drop existing data, or anything you are unsure about. After merging, confirm the `staging` deploy is green; if it is not, open a revert or fix PR straight away.
