---
name: yeshuman-live-components
description: Make a pack screen or component live, pointable and catalogued. Use whenever you add or change a pack UI component that shows records (a table, a list of cards, a detail page, a section of one), or an agent action that changes what such a screen shows. Covers three things that ship together, the live update (the screen changes by itself and shows what changed and who changed it), the note or callout (an agent can ring the record or section and say one sentence beside it), and the proof (a Storybook story that plays the changes, the coverage check, a browser check).
---

# Live, pointable, catalogued

A pack screen that shows records is finished when three things are true:

1. **It is live.** When a colleague or an agent changes a record, the open screen changes without a reload, and shows what changed and who changed it.
2. **It can be pointed at.** An agent can ring a record or a section on it and show a one-sentence note beside it.
3. **It is proven.** A story plays the changes, the coverage check passes, and you watched it in a browser.

Do all three in the PR that adds or changes the component. Everything below comes from `@yeshuman/sdk` (UI) and `yeshuman.sdk` (API); never import from platform paths. The full reference is `.platform/docs/CHANGE_HISTORY_AND_REVIEW.md` § 4.1 and § 5.3, `.platform/docs/DESIGN_SYSTEM.md` § Live cues, and `.platform/docs/SCREEN_MAP.md` § Pointing. Read the section you are using; they change faster than this skill.

## 0. Decide whether the screen should be live at all

A form the person is filling in, a settings page, or a static explainer stays still. Say so at the top of the file, and stop here:

```tsx
// live-coverage: still (a form; nothing here changes under the reader)
```

Everything that lists or shows records other people or agents can change is live.

## 1. Live update

**API first.** The UI can only show a change the platform recorded.

- Track the model with `track_changes(...)` in the pack app (§ 4.1). Give it a `label` people can read, and `collection` / `refresh` keys that match the React Query keys the screen fetches with, so the screen refetches by itself.
- A child row (a line on a profile, a link row between two records) names its `parent`, so its change shows in the parent's Activity and on the parent's screen. Use `audience_from_parent=True` when the child has no audience of its own.
- A new tracked model needs a migration in the pack app. A model people did not ask to be tracked is a design question first (`yeshuman-ontology-steward`): history copies what it records.
- Records that are not tracked changes (background work, counts) refresh with `refresh_on_save(Model, keys=[...], ...)` (§ 5.3).

**Then the UI.** The rule: **show the part that changed, never its container.**

| What the screen shows | Use |
|---|---|
| A table of records | `DataTable` with `getRowId` and `getRowChangeKey`, or `LiveTableBody` / `LiveTableRow changeKey="type:id"` |
| A list or grid of cards | `ListCard agentHighlight="type:id"`; `LiveList` / `LiveListItem` where cards arrive and leave; `PaneResponsiveCardGrid` (`order="snake"` when order carries no ranking) |
| A page about one record | `PageHeader record={{ type, id }}`; `EntityAboutSection` / `EntityManageSection` with their highlight key |
| Wording that gets rewritten (a bio, a description, a title) | `LiveText`, with `record={{ type, id }}` when it sits inside a row that may be closed |
| A short value (a status, a count) | `LiveValue`; `DashboardMetricCard` does it with no prop |
| Chips on a record (skills, tags) | `LiveChipList` / `LiveChip` inside a `LiveChipScope`: a new chip is tinted, a removed one is struck through and then leaves |
| A row or section you draw yourself | `ChangeHighlight`, or `ChangeCue` + `useChangeCue(key)` inside a positioned surface; `wash={false}` when only the who-changed chip should show |
| A collapsible row that holds records | `useLiveDisclosure` (opens when a record inside changes, or marks itself with a dot) |
| A value background work is still producing | `PendingValue` |

Rules that are easy to get wrong:

- The key is always `"<type>:<id>"`, where `<type>` is the name `track_changes` gave the model, not the React component's or the table's name.
- Only a created or deleted row is tinted as a whole. A changed field tints or rewrites that field.
- Keep a list mounted while it is empty (hide it with CSS). An unmounted list cannot show its last row leaving.
- Do not write your own fade, pulse or highlight. If a look is missing, that is a `platform-request`.
- This tab's own edits are not announced; you test with a change from somewhere else (step 3).

## 2. Notes and callouts

An agent points with `routes.point(target, say?)`, and opens a screen already pointing with `routes.navigate(..., highlight, say)`. Both find their target by the `data-agent-highlight` key on the page. Your part is to make sure the things worth pointing at carry a key.

- **Records.** Any component given `agentHighlight="type:id"` or a `changeKey` is already pointable. A row you draw yourself gets the key through `ChangeHighlight` / `ChangeCue`, which mark it. Use the same `"type:id"` the agent's tools return for that record, so the id an action result names is the id on the page.
- **Sections.** A part of a page that is not one record (a scoring section, a summary block, a step) gets a stable, readable key of its own: `data-agent-highlight="<screen>-section-<name>"`. Keep keys unique on a screen and do not build them from copy that may be reworded.
- **Closed rows.** A record inside a collapsed row is reachable only if the row uses `useLiveDisclosure` with `contains`, so a pointer can open it.
- **The words.** A note is one sentence, at most 240 characters, in the person's words (`config/ui.json` vocabulary, not model names). It says why to look here, not what the control is called.
- **What the agent is told.** If your domain has its own open action (for example one that opens a record's page), let it take `highlight` and `say` like `routes.navigate` does, and say in the action's `description` which section keys exist. Follow `yeshuman-agent-actions`. Do not add prompt text that lists keys; the description is where an agent reads them.
- A pointer never changes data, and nothing shows when the target is not on the open screen. An action that points should say so in its result when it could not.

- **Screen parts** (product contract 6.21+). A fixed part of a screen (a panel, a button, a summary block) is declared on the screen in `screens.ts`, `parts: { <id>: { label, description } }`, and the element is marked with `{...screenPart('<id>')}` from `@yeshuman/sdk`. Every line tab is already the part `tab-<id>`. The agent sees the open screen and its parts with `routes.where`, then calls `routes.point` with `part:<id>` and a one-sentence `say`. Write every part's description in the pack's own words: the agent reads it to the person.
- A pointer with words stays until the agent points again, the person closes it, or they open another screen (6.22+). The app records what became of each pointer (shown, missing, closed) against the agent's call.
- There is no walkthrough player, steps or timers. An agent that shows someone round points at one part at a time and waits for the person.

Check `.platform/docs/SCREEN_MAP.md` § Pointing for what is built at your pin before using screen parts.

## 3. Proof

**A story that plays the changes.** Put `<component>.stories.tsx` beside the component (`yeshuman-pack-feature` § Pack components and stories). For a screen that shows records:

```tsx
const player = useChangesFromElsewhere<Row>({ type: 'thing', initial, make, rename })
return (
  <ChangesFromElsewhereStage player={player}>
    <ThingsTable rows={player.rows} />
  </ChangesFromElsewhereStage>
)
```

It plays a row added, renamed by an agent and removed, with buttons to play one at a time. Export the table or card list on its own (rows in, markup out) so the story renders the real component, not a copy. Add the decorators the component needs (`MemoryRouter` for links, a `QueryClientProvider` if it calls query hooks). Also give the component its plain states: empty, loading, one row, many rows, long text.

**The coverage check.** From `.platform/ui`:

```bash
node scripts/check-live-coverage.mjs --root <pack>/plugin/ui --baseline <pack>/plugin/ui/live-coverage-baseline.json
```

It lists components that load records and draw them with none of the live pieces. Fix the file or mark it still (step 0). Shrink the baseline; never add to it.

**Tests.** A tracked model gets a test that a change is recorded with the right parent and label. An action that takes `highlight` / `say` gets a test for its result. Follow the pack's existing test layout.

**A browser check.** Run the pack, open the screen, and change a record from somewhere else: a second browser window signed in as another person, or the agent. Watch for: the right part changing (not the whole card), the who-changed chip, a new row arriving and a deleted one leaving, and Activity showing the change with its label. Then ask the agent to point at a record and at a section, and check the ring and the note land where you expect. Put a short recording or screenshots in the PR (`yeshuman-linear-evidence`).

## Checklist for the PR

- [ ] Screen is live, or marked `// live-coverage: still (<why>)`
- [ ] The part that changed is what lights up, not its container
- [ ] Records and sections worth pointing at carry a `data-agent-highlight` key the agent's tools can name
- [ ] Fixed parts of the screen are declared in `screens.ts` with a description and marked with `screenPart`
- [ ] Story plays add, change and remove on the real component
- [ ] Coverage check passes with no new baseline entries
- [ ] Watched in a browser with a change from elsewhere, and with the agent pointing
