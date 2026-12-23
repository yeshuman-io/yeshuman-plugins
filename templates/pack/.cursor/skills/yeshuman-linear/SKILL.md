---
name: yeshuman-linear
description: Write, report on and close Linear issues. Use when creating or editing an issue, reporting a bug, or posting progress or evidence on an issue, including before a PR tied to an issue is marked ready or merged.
---

# Linear issues

## Purpose

A Linear issue records intended behaviour: what a person can do, see or rely on once the work is done. Stakeholders read the board as much as developers do, and the implementation underneath may change faster than issues are updated. An issue should stay accurate and readable for all of them.

## Principles

1. Describe behaviour, not implementation.
2. Keep only what will remain true and what the reader needs.
3. Use Linear's own fields (status, priority, labels, relations, sub-issues) rather than restating them in the description.
4. Prefer brevity. Structure is a tool, not a requirement; use judgement about how much an issue needs.

## Titles

A title should let anyone scanning the board, technical or not, understand the gist and the outcome for the application without opening the issue. Brief, but complete enough to stand alone.

- State the outcome from the side of the person affected: "Interviewer confirms their own ratings before anyone else sees the report", not "Scorecard draft state".
- Name who it is for and what changes for them. Leave out component names, internal terms and type prefixes such as "Bug:".
- If a title cannot say what will be true when the issue is Done, the issue probably needs splitting.

## Descriptions

- Open with one or two sentences of intent: what changes and why it matters.
- Where it helps, follow with scenarios in a BDD style (Given / When / Then), using the words people see in the application. A few scenarios usually say more than a list of requirements.
- A rule that must hold everywhere can be written as a scenario that must never fail.
- Open questions belong in the description only while they are open.

## Grouping

- Group feature work with project milestones. A milestone can be finished and reported on. A theme held as a parent issue never finishes, and it clutters the board and its reports.
- Labels describe the type of work (feature, bug, improvement and similar), so reports show where time went. Don't use them for themes or features.
- Sub-issues break down one issue: tasks, spikes or technical steps that developers find while doing it. The parent stays a finishable piece of behaviour.

## Bug reports

Give someone else what they need to see the problem for themselves:

- where it happened, and as which role or account
- steps to reproduce
- expected and actual behaviour
- a screenshot or recording where possible

Report what was observed. Leave diagnosis to the work.

## Evidence

Before moving an issue to Done, or reporting it as shipped, post evidence on the issue that a person can check without reading code:

- a screenshot or short recording for anything visible; a result, output or before-and-after for anything that is not
- how to verify it, by replaying the issue's scenarios where they exist
- anything that could not be verified, stated plainly

The pull request carries the same "how to verify". A PR link on its own is not evidence. Never include secrets or real personal data.

Uploading: use the Linear MCP attachment tools if present, otherwise `linear_evidence.py` beside this skill (`--issue ABC-123 --file <path> --comment <markdown>`; `--check` tests the key; the key comes from `LINEAR_API_KEY` or `<HANDLE>_LINEAR_API_KEY`). If Linear cannot be reached, put the evidence in the PR body with `Linear evidence pending: <issue>: <reason>` and post it to the issue once access works.

## Technical detail

File paths, models, endpoints and proposed fixes belong in pull requests and code, where they are kept current. Include them in an issue only when they will stay accurate and the reader needs them. This should be rare.
