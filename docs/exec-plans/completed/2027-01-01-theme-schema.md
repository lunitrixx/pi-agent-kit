# The theme loads in Pi 1.10

Agent profile: claude-haiku
Status: review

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
- 2027-01-01: Reproduced in pi 1.10.0 in a pseudo-terminal (`--approve --tui-mode regular`, scratch agent directory):
  `Invalid theme` with `/symbols`, `/colors/pythonMode` and the `statusLine*` errors, then `Theme not found`.
  `pi -p`, `--mode json` and `--mode rpc` print no theme error, so the check cannot ask pi without a terminal.
- 2027-01-01: Step 1. `checks.themes` in `flake.nix` checks every theme against the token lists of pi 1.10.0
  (the built-in `dark.json`: 56 colour tokens, five optional), the `$schema` URL of pi's theme documentation,
  the allowed top-level and `export` keys, and variable references. On main it fails with 15 unknown colour tokens,
  `symbols` and the wrong `$schema`. The built-in `dark.json` and `light.json` pass it; a theme with a missing
  required colour, an undefined variable or a malformed value fails it.
- 2027-01-01: Step 2. Removed `symbols`, `colors.pythonMode` and the 14 `colors.statusLine*` keys, set `$schema` to
  `https://pi.dev/schemas/theme.schema.json`. No other value changed (checked against `main`). `checks.themes` is green.
- 2027-01-01: Verification with pi 1.10.0 (pseudo-terminal, scratch directory outside the repository, not `/tmp`):
  the fixed file via `--theme` and via a `themes` setting that points at the checkout's `themes/` directory, both
  without an error; the control with an unknown name prints `Theme not found`. The raw terminal output uses the lunitrixx palette (for example
  `38;2;228;192;15`, `#e4c00f`), which the built-in `dark` theme does not. The dev-shell pi 1.7.0 also starts with the
  fixed file and no error.
- 2027-01-01: Docs: `docs/ARCHITECTURE.md` "Theme" describes the rule and the check; the tech-debt row about the
  invalid theme is removed; `README.md` no longer says "nerd font symbols" (the `symbols` preset was the only source).
  Changelog fragment `changelog.d/20270101-8220.md`.
- 2027-01-01: `nix flake check -L` exit 0 (hooks, treefmt, pi-manifest, skills, themes); `nix fmt` changed nothing;
  `npm pack --dry-run` lists the theme file.

## Open questions

- For the maintainer: which pi version is the reference for the kit. Three are in use: pi 1.10.0 (the owner's global
  install, the target of this plan and of the check's token lists), pi 1.7.0 (the dev shell, from the `llm-agents`
  input of nix-base) and `@earendil-works/pi-coding-agent` 0.80.2 (the version in `package-lock.json`). The theme loads
  in 1.7.0 and 1.10.0. The check follows 1.10.0; if the reference changes, its token lists change with it. Not blocking
  this change.
