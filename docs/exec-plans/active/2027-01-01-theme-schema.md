# The theme loads in Pi 1.10

Agent profile: claude-haiku
Status: running

## Goal and non-goals

Owner, 2027-01-01: "Was ist los mit meinem Pi" (spelling corrected), with the message `Failed to load theme "lunitrixx":
Theme not found: lunitrixx`. Goal: the theme loads again with the same colours.

Non-goals: new colours, the header and footer extensions.

## Current state (measured by the orchestrator, 2027-01-01, pi 1.10.0)

- `themes/lunitrixx.json` names the schema of another program (`can1357/oh-my-pi`) and has keys that Pi does not know:
  top level `symbols`, colours `pythonMode` and every `statusLine*`. Pi validates strictly and drops the whole theme:
  "/symbols: schema is false", "/colors/pythonMode: schema is false", and so on.
- A copy without these keys loads without an error (`pi --theme <file> --use-theme <name>`).
- Nothing in `extensions/` reads `symbols`, `pythonMode` or `statusLine*`.

## Design

Remove the unknown keys and point `$schema` at the theme schema of the Pi that is used: take the URL from Pi's own theme
documentation for that version, not from memory. All other values stay as they are.

## Files to touch

`themes/lunitrixx.json`, a test, the changelog in this repository's form, docs that mention the keys, this plan.

## Steps

1. Test first: every theme under `themes/` loads in the installed Pi, or is valid against its schema if Pi can be asked
   without a terminal; it fails on main. Use the repository's existing test setup and add no dependency. If there is no
   sensible place for it, say so and show the manual run.
2. Theme change; the test is green.
3. The repository's checks, changelog, commit, push, report.

## Verification

Pi starts from `/tmp` without the message and shows the theme.

## Risks and rollback

None: the removed keys had no reader. Rollback: revert.

## Progress log

- 2027-01-01: plan written by the orchestrator with the measurements above.

## Open questions

None.
