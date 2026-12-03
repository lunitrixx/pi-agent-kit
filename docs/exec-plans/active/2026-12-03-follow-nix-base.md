# Follow nix-base for nixpkgs

Agent profile: claude-haiku
Status: running

## Goal and non-goals

One nixpkgs (and with it one Composer, one PHP, one Node) for every repository, owned by `nixified/nix-base`
(requester, 2026-12-02: "alle folgen nix-base: die Apps, die Dev-Umgebungen, alles"). This repository stops pinning its
own nixpkgs: `nixpkgs` (and `flake-parts`, `treefmt-nix`, `git-hooks` where present) follow nix-base's inputs, so its
nixpkgs only moves when nix-base is updated.

Non-goals: no other dependency changes, no feature work, no deployment.

## Current state

Measured 2026-12-02 by the orchestrator: every repository pins its own nixpkgs and nix-base follows it
(`nix-base.inputs.nixpkgs.follows = "nixpkgs"`); for example headfirst-fleet `2786a2a7`, hoppe-ganter/tippwerft
`ac588ef1`, clowder/clowder-dev `5b31ff94`. An app's CI and the fleet therefore built the Composer vendor with different
Composer versions and got different `vendorHash` values (headfirst-fleet #415). The nix-base side is prepared in
nixified/nix-base `feat/composer-vendor-from-cache` (consumer pattern and a check that nix-base never follows).

## Research

1. Read this repository's `flake.nix` and `flake.lock`: every input that has its own `nixpkgs`, `flake-parts`,
   `treefmt-nix`, `git-hooks` or `systems`, and every `follows`.
2. Read nix-base's `flake.nix` on its main to see which inputs it has (the names to follow).

## Design

- `flake.nix`: remove the own `nixpkgs.url`; declare `nixpkgs.follows = "nix-base/nixpkgs"` (and the same for
  `flake-parts`, `treefmt-nix`, `git-hooks`, `systems` if nix-base has them). Remove `nix-base.inputs.<x>.follows` lines
  that pointed nix-base at this repository's inputs (they would make a cycle). Other inputs that take nixpkgs keep
  `inputs.nixpkgs.follows = "nixpkgs"` (which now resolves to nix-base's).
- Lock with `nix flake lock` (not `nix flake update`, which would move unrelated inputs); then the only nixpkgs node in
  `flake.lock` is nix-base's.
- Fixed-output hashes that change because nixpkgs changed (`vendorHash`, `npmDepsHash`, `cargoHash`, ...): recompute
  with a forced rebuild (`nix build --rebuild`), never copy a value from another repository.
- If the repository documents its inputs (AGENTS.md, docs/ARCHITECTURE.md, a design record), update that text.

## Files to touch

`flake.nix`, `flake.lock`, hash files the rebuild changes, the docs that describe the inputs, `changelog.d/` (one
fragment), this plan.

## Steps

1. Research 1 and 2. Outcome: list of inputs and follows in the progress log.
2. Edit `flake.nix`, `nix flake lock`. Outcome: `nix flake metadata` shows nixpkgs from nix-base; `flake.lock` holds
   no other nixpkgs node unless an input needs its own (named with the reason).
3. Build what the repository builds (`nix flake check -L`, packages, dev shell `nix develop -c true`), recompute changed
   fixed-output hashes with `--rebuild`. Heavy NixOS VM tests run on build-01 if the repository documents that.
   Outcome: green.
4. Hooks (`nix develop -c prek run --all-files` or the repository's equivalent), commit, move the plan to completed with
   status review, push the branch and report. Do not open the PR.

## Verification

- `nix flake metadata --json | jq '.locks.nodes.root.inputs.nixpkgs'` resolves to nix-base's nixpkgs.
- `nix flake check -L` (or the repository's documented check) passes.
- Every changed fixed-output hash was confirmed with a forced rebuild.

## Risks and rollback

- nix-base's nixpkgs may be older or newer than this repository's pin; packages move with it. Rollback: revert the PR.

## Progress log

- 2026-12-02: plan written by the orchestrator (requester: every repository follows nix-base).

## Open questions

None.

## Addendum 2026-12-02 (requester): enforce the rule and document it

- Nobody may change this again. nix-base (`feat/composer-vendor-from-cache`) ships a flake check `follows-nix-base`
  and a git hook of the same name in its shared hooks; both fail when the root `nixpkgs` input does not resolve to
  nix-base's. They become active here once this repository's `nix-base` lock includes that change. In this branch:
  add a test that proves the rule today without waiting for nix-base: a flake check (for example
  `checks.<system>.follows-nix-base`, a `runCommand` reading `flake.lock` with `jq`) that fails if
  `.nodes.root.inputs.nixpkgs` is not a follows path into `nix-base`. If the repository has CI that runs
  `nix flake check`, the check makes CI red; if it has CI that does not, say so in the report (do not change workflows
  without the local run rule of AGENTS.md).
- `AGENTS.md`: add to the "Boundaries" section, in the template's wording style: "nixpkgs, flake-parts, treefmt-nix and
  git-hooks follow nix-base (`<input>.follows = "nix-base/<input>"`). Never add an own nixpkgs input or pin; the check
  `follows-nix-base` enforces it. This rule is permanent and is never changed: that every repository builds with the same
  nixpkgs is one of the reasons NixOS is used at all."

## Addendum 2026-12-02 (requester): no Forgejo MCP anywhere

- Remove every use of the Forgejo MCP server from this repository: the "Orga wiki" section and every "Read it via the MCP
  server `forgejo`" sentence in `AGENTS.md`, skills under `.agents/skills/` and any docs, replaced by the `orga-wiki`
  text from nix-base's README (word for word); generated or committed MCP configuration (`.mcp.json` entries, Pi/Claude
  settings) that names `forgejo`. Forgejo itself is used with `fj` and git. `grep -rni "mcp" -- . ':!flake.lock'` at
  the end shows no Forgejo MCP reference.
  Use this "Orga wiki" section in AGENTS.md word for word (it replaces the MCP-only section):

  ## Orga wiki (shared knowledge)

  Shared standards and decisions across all projects live in the Forgejo repository `headfirst-msp/orga-wiki-en`. Read
  and change it only with the `orga-wiki` command from the nix-base dev shell; it keeps one clone per machine in the
  system temp directory and updates it itself.

  - Read: `orga-wiki index` first, then only the pages you need with `orga-wiki show <page>`; search with
    `orga-wiki grep <pattern>`.
  - Read the wiki's `AGENTS.md` (`orga-wiki show AGENTS.md`) before proposing a change. Its rules override anything
    here.
  - Change: `orga-wiki edit <topic>` gives a worktree on the branch `wiki/<topic>`; write the page, update `index.md` and
    `CHANGELOG.md` there, commit, then `orga-wiki submit <topic> "<title>"` opens the pull request (only after the user
    confirms) and prints its URL. Never write to `main`.
  - Write only what applies beyond this project. Project-specific details stay in `docs/`.

  Sentences elsewhere in AGENTS.md that say "Read it via the MCP server `forgejo` (`get_file_contents`)" become
  "Read it with `orga-wiki show <page>`". If the `orga-wiki` command is not yet in this repository's dev shell (nix-base
  lock older than the orga-wiki release), still write the text; the command arrives with the next nix-base update.

## Addendum 2026-12-02 (orchestrator): update nix-base first

nix-base main moved to nixos-unstable on 2026-12-02 (nixified/nix-base #20). An older nix-base in this repository's lock
still carries nixos-26.05, so following it without updating would downgrade nixpkgs. Run `nix flake update nix-base`
first, then `nix flake lock`. Check afterwards that `nix eval --raw .#<any nixosConfiguration or package>` or
`nix flake metadata` shows a nixos-unstable nixpkgs (27.05pre or later 26.11), not 26.05.

## Addendum 2026-12-02 (orchestrator): nix-base #21 merged

nix-base no longer generates a Forgejo MCP server and ships `orga-wiki`. Update nix-base; add no local workaround
against the MCP server (no `mcpServers` override, no own check, no own record); remove `FORGEJO_TOKEN` from
secretspec.toml unless a script here uses it; the lock must not contain `nixpkgs-test-composer`.

## Addendum 2026-12-02 (requester): reading order and where knowledge goes

Add these two rules to the "Orga wiki" section of AGENTS.md, word for word, as its first two bullets:

- Read this repository's own docs first (`AGENTS.md`, `docs/`), then the orga wiki with `orga-wiki`. The repository's
  docs win for this project; the wiki holds what applies to every project.
- Write what applies to every project into the orga wiki (`orga-wiki edit`); write what applies only to this project
  into this repository's docs. Never duplicate one in the other.

Answered in advance (orchestrator): if removing FORGEJO_TOKEN leaves secretspec.toml without any secret, delete secretspec.toml (as nix-base #21 did) and rewrite the AGENTS.md rule and docs/SECRETS.md; deployment secrets stay in sops/age.
