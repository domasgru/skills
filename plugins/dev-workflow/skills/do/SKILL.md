---
name: do
description: Do any task in the repo.
disable-model-invocation: true
metadata:
  internal: true
---

Do any type of task in the repo - implement new features, change existing features, fix malfunctioning features, do any non-behaviour technical change or non-technical change.

The skill files below name their plugin root with a placeholder; it resolves to `${CLAUDE_PLUGIN_ROOT}`.

Route the request by what it changes:
- Changes nothing (a question, an investigation): answer and stop. No plan, no worktree.
- Everything else goes to one of two lanes. **Strict** when the change does any of these: adds a new feature or a new product rule; changes an on-disk or stored format (file formats, schemas, persisted keys); changes concurrency (actors, locks, threads, scheduling); adds a module or changes the boundaries or interfaces between modules. **Quick** otherwise: prose, configuration, a bug fix, an improvement or polish of an existing feature, a refactor inside a module. Judge from the code, not only the request; a Quick change that turns out to need any Strict trigger stops and moves to Strict. When in doubt between the two, Quick.

## Quick lane

For small changes the human accepts may occasionally break something minor. No `plans/` documents, no development log, no subagent reviews, no hand verification unless asked.

1. Start a worktree following `${CLAUDE_PLUGIN_ROOT}/skills/worktree/SKILL.md`, with a slug derived from the request. A request with several items is one batch: one worktree, one Finish, however many items.
2. For each item in turn: a bug is first reproduced as close to how the user meets it as is cheap (a test, a log, a run of the app), so the fix lands on its real cause. Make the change. Add or update a test where the item changes a rule or fixes a bug and a package-level test is cheap. Update the product doc that states a behaviour the item changes. Run the repo's per-change check for what the item touched, then commit the item on its own, its message naming it. An item you cannot finish is reverted or left uncommitted and reported; it does not block the others.
3. Items of the batch that hit a Strict trigger are not done in this lane: list them in the report and leave them for their own `/do`.
4. Finish following the worktree skill, in the Quick lane: it runs the repo's quick check instead of the merge check. The finish context lists every item with its outcome (done, not done and why, moved to Strict).

## Strict lane

A Strict change starts a worktree the same way, then writes a plan and runs the loop below. Every plan speaks in `R<N>` requirements, whatever the kind of change. A batch with several Strict items runs one at a time.

Pick the planning skill by the size of the design: a new feature or a significant change — one that introduces a new module, data shape, or interface, or reshapes ownership or boundaries between existing ones — goes to `${CLAUDE_PLUGIN_ROOT}/skills/architect/SKILL.md`. A less complex feature or change that fits within existing modules and interfaces goes to `${CLAUDE_PLUGIN_ROOT}/skills/plan/SKILL.md`.

If the human asks for a new feature or a change to an existing feature, specify the requirements, ask the human to review and confirm them, then implement them:
1. Follow the steps in the `${CLAUDE_PLUGIN_ROOT}/skills/specify/SKILL.md` skill for the human's request. Once done, show the user the plan and ask for confirmation to proceed.
2. After confirmation, follow the planning skill picked above with the pointer to the plan.
3. Once planning is done, follow the `${CLAUDE_PLUGIN_ROOT}/skills/implement/SKILL.md` skill, without human review until its Finish asks for approval to merge.

If the human asks to fix a malfunctioning feature, first reproduce the bug in the worktree, in an end-to-end setting as close as possible to how the user encounters it. Then debug to find the root cause of why the feature is not working as expected. Additionally, check whether an existing test should have covered this case. If the root cause is that the product requirement itself was wrong or missing, treat it as a change in existing feature. Otherwise frame it and proceed as a technical change: restate the violated behaviour as a requirement and the reproduction as its scenario.

If the human asks for a technical change, plan and implement it without human review until Finish asks for approval to merge:
1. Write the technical change to `plans/<NNN-slug>/plan.md` using the template below. When the request links a design, record it under **Design references** first, as `${CLAUDE_PLUGIN_ROOT}/skills/specify/SKILL.md` step 5 says: you have the Figma tools, the agents after you usually do not.
2. Follow the planning skill picked above with the pointer to the plan.
3. Once planning is done, follow the `${CLAUDE_PLUGIN_ROOT}/skills/implement/SKILL.md` skill for it.

<technical-change-template>

# Plan: <technical change title>

## Problem statement

What is wrong or missing today and why it matters. Include the root cause when this is a bug fix.

## Requirements

What must hold when the change is done, in engineering terms, so a reader who has not seen the request can judge whether the implementation matches it. Same format as a feature plan: `### R<N>. <name>` with a MUST statement, numbered `R1`, `R2`, ... Scenarios (`#### Scenario:` with GIVEN/WHEN/THEN) are optional here; add one where the outcome is observable, such as a bug reproduction. Length scales with the change: a config update may be one requirement, a cleanup may be "Observable behaviour MUST not change".

<requirements-example>
### R1. CI runs the test suite on every push to main
Every push to `main` MUST run the full test suite and report its result.
</requirements-example>

## Non-goals

What a reader would reasonably assume is in this change and is not, each with the reason.

## Design references

"None" when the request links no design. Otherwise recorded as `${CLAUDE_PLUGIN_ROOT}/skills/specify/SKILL.md` step 5 says, before planning.

</technical-change-template>
