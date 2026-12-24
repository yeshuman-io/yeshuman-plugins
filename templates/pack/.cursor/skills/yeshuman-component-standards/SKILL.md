---
name: yeshuman-component-standards
description: The bar every pack UI component meets before it ships, and how to turn designs or a group of issues into shared components first. Use when building or changing a component or screen in plugin/ui, when working from a design file (Figma) or a batch of UI issues, or when reviewing a UI PR.
---

# Component standards

A component is done when a person can see every state it can be in, an agent can point at it, and it stays true when someone else changes the data. Storybook is where that is shown and checked.

Read with: `yeshuman-pack-feature` § Pack components and stories (where stories live, how to run Storybook), `.platform/docs/SCREEN_MAP.md` § Pointing (parts, rows, menu), `.platform/docs/STORYBOOK_CATALOG.md`, `.platform/docs/DESIGN_SYSTEM.md`.

## Workflow: designs and issues in batches

Do not build a design issue by issue, screen by screen. Batch it.

1. **Review the batch.** Read the issues or design frames together (one area, for example the employer pipeline). Note what is already built.
2. **Sort each item.** A look and layout; B small functional change on data we have; C new functionality; or **different here**: the design misses how the product works, so we keep our behaviour and match the look only. Write the "different here" points into the issue in plain words (a "Design vs how it works" section), not only in agent notes.
3. **Find the components.** List the pieces that appear more than once across the batch (a card, a row menu, a summary card, a table, an empty state, a list widget). Check the platform SDK and the pack first; reuse or extend before adding. One component per idea, used everywhere it appears.
4. **Build the components first**, each to the bar below, in Storybook, with fixtures. No screen wiring yet.
5. **Then build the issues** in the batch on top of those components, one PR per batch or per issue, each linking its issues.
6. **Evidence**: screenshots or a short video from Storybook and the running app, posted per `yeshuman-linear-evidence`.

## The bar

Every reusable component in `plugin/ui/` has a `*.stories.tsx` beside it that covers all of the below that apply. A screen's story composes its components with fixtures.

### 1. Every state has a story

| State | What it shows |
|-------|---------------|
| Loading | The first load uses a skeleton the shape of the content; later loads keep the content and show the shared working state. No raw spinners, no "Loading..." text. |
| Empty | The product's empty state: icon, one line on what's missing, one on what to do, one action. Wording in `config/ui.json`. |
| Error | What the person sees when the request fails, with a way to try again. |
| One, many | One record, and enough to wrap, scroll or page. |
| Long text | Longest realistic names and titles: truncation and wrapping hold. |
| Each variant | Every status, badge, signal and role the component can show (for example each stage, each warning). |
| Phone width | `parameters.viewport` at 390 px: nothing overflows sideways. |
| Dark mode | If the pack theme has dark colours. |

### 2. Every story has a `play` check

Use `storybook/test` to assert what a person would check: the text is there, the menu opens, the button calls its handler. `node scripts/check-stories.mjs --filter pack-` (from `.platform/ui`, with Storybook running) opens every story and fails on render errors, failed `play` steps and console errors. It passes before the PR is ready.

### 3. Live: changes from elsewhere arrive

Any component that shows records keeps itself current when someone else (a colleague, the agent, a connected agent) changes them, and cues the change.

* Draw records through the SDK live pieces (`LiveList`, `LiveListItem`, `LiveTableRow`, `LiveValue`, `PendingValue`) keyed `type:id`, not your own animation.
* Give it a live story: `simulateChange('<type>', '<id>', { actor, label })` from `@yeshuman/sdk`, in a story or a button the story presses, and assert the changed record shows its cue.
* Server side, the record either has change tracking or sends a refresh signal on save (`refresh_on_save`), so open pages refetch.

### 4. Pointers: an agent can show it

An agent shows people round with `routes.point`, `routes.expand` and `routes.scroll`. Make every component pointable at the level a person would ask about.

* **Records**: the element drawn for a record carries its key (`data-agent-highlight="type:id"`; the live pieces do this).
* **Parts**: a region that is not a record (a section, a widget, a toolbar) is a screen part. Declare it in `plugin/ui/screens.ts` `parts` (id, label, one-line description in the person's words) and mark it with `screenPart(id)`; components take an optional `part` prop for this. A tab's own parts go on the tab.
* **Rows**: a row or section that opens and closes uses `useLiveDisclosure` with `contains` naming the records inside, so `expand` and pointing at a child open it.
* **Menu**: a screen in the navigation is pointable as `menu:<screen id>`; nothing to add unless the entry is custom.
* Give it a parts story: assert each declared part renders its `data-screen-part` attribute, and each record its highlight key.

### 5. Words and naming

* Words people read live in `config/ui.json`, in the stakeholder's language; no hardcoded copy.
* Follow the platform terminology rule (`check_terminology.py`): the pack's own words on screen, the platform's names in code.
* Show only what the data supports. If a design shows something the product doesn't record, leave it out and say so in the issue.

### 6. Reuse

* Import platform pieces from `@yeshuman/sdk` only. Never copy a platform component to change it; ask for a variant (`yeshuman-platform-request`).
* Inside the pack, one component per idea. Before writing a card, table, menu or empty state, search `plugin/ui/components/` for the existing one.

## Review checklist (paste in the PR)

```
- [ ] Stories: loading, empty, error, one/many, long text, variants, phone, dark (where they apply)
- [ ] play check on every story; check:stories passes for the pack
- [ ] Live story (simulateChange) for every component that shows records
- [ ] Parts declared in screens.ts and marked; parts story passes
- [ ] Copy in config/ui.json; terminology check passes
- [ ] No copied platform components; shared pieces reused
- [ ] Evidence posted (Storybook + running app)
```
