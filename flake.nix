{
  description = "Dev environment of pi-agent-kit: the shared nixified/nix-base modules plus Node.js and the package checks";

  inputs = {
    nix-base.url = "git+ssh://forgejo@git.headfirst.cloud/nixified/nix-base";
    # One nixpkgs and one flake-parts for every repository: they move only when nix-base is updated.
    nixpkgs.follows = "nix-base/nixpkgs";
    flake-parts.follows = "nix-base/flake-parts";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.nix-base.flakeModules.default ];

      perSystem =
        { pkgs, lib, ... }:
        let
          src = lib.fileset.toSource {
            root = ./.;
            fileset = lib.fileset.unions [
              ./package.json
              ./extensions
              ./skills
              ./themes
            ];
          };
        in
        {
          headfirst.devShell.packages = [
            pkgs.git
            pkgs.nodejs_24
          ];

          pre-commit.settings.hooks.markdownlint.excludes = [
            # Third-party skills keep their upstream formatting so updates stay diffable (see .agents/skills/THIRD_PARTY.md).
            "^\\.agents/skills/(verification-before-completion|systematic-debugging|test-driven-development|receiving-code-review|grilling)/"
            # The PR template is a form text, not a document: it does not start with a heading.
            "^\\.forgejo/pull_request_template\\.md$"
          ];

          # pi loads the paths in the `pi` block of package.json without reporting a missing one,
          # so a typo or a rename without a manifest edit ships a resource that is silently absent.
          checks.pi-manifest = pkgs.runCommand "pi-manifest" { nativeBuildInputs = [ pkgs.nodejs_24 ]; } ''
            cd ${src}
            node -e "const fs=require('node:fs');const j=JSON.parse(fs.readFileSync('package.json','utf8'));const paths=[...j.pi.extensions,...j.pi.skills,...j.pi.themes];const missing=paths.filter(p=>!fs.existsSync(p));if(missing.length){console.error('pi manifest points at missing paths: '+missing.join(', '));process.exit(1)}console.log('pi manifest ok: '+paths.length+' paths')"
            touch $out
          '';

          # pi lists every skill's name and description in each request; a skill without them is not
          # offered, and non-ASCII characters were removed from all skills on purpose (#37).
          checks.skills = pkgs.runCommand "skills" { } ''
            cd ${src}
            status=0
            for f in skills/*/SKILL.md; do
              head -n 1 "$f" | grep -qx -- '---' || { echo "$f: no frontmatter"; status=1; }
              grep -q '^name: ' "$f" || { echo "$f: no name"; status=1; }
              grep -q '^description: ' "$f" || { echo "$f: no description"; status=1; }
              if LC_ALL=C grep -n '[^[:print:][:space:]]' "$f"; then echo "$f: non-ASCII characters"; status=1; fi
            done
            [ "$status" = 0 ] && touch $out
            exit "$status"
          '';

          # pi rejects a theme with a key outside its token list: the whole theme becomes "Invalid theme" and pi
          # falls back to the system theme. The lists are those of the built-in themes of pi 1.10.0
          # (libexec/pi/theme/dark.json), which pi validates itself. The five optional colours are the only ones a
          # theme may omit. A pi upgrade that changes the lists needs this check updated in the same change.
          checks.themes =
            let
              themeCheck = pkgs.writeText "check-themes.mjs" ''
                import fs from "node:fs";

                const SCHEMA = "https://pi.dev/schemas/theme.schema.json";
                const TOP_LEVEL = ["$schema", "name", "appearance", "vars", "colors", "export"];
                const EXPORT = ["pageBg", "cardBg", "infoBg"];
                const OPTIONAL = ["scrollbarTrack", "scrollbarThumb", "searchMatchBg", "searchMatchText", "thinkingMax"];
                const COLORS = [
                  "accent", "bashMode", "border", "borderAccent", "borderMuted", "customMessageBg", "customMessageLabel",
                  "customMessageText", "dim", "error", "mdCode", "mdCodeBlock", "mdCodeBlockBorder", "mdHeading", "mdHr",
                  "mdLink", "mdLinkUrl", "mdListBullet", "mdQuote", "mdQuoteBorder", "muted", "scrollbarThumb",
                  "scrollbarTrack", "searchMatchBg", "searchMatchText", "selectedBg", "success", "syntaxComment",
                  "syntaxFunction", "syntaxKeyword", "syntaxNumber", "syntaxOperator", "syntaxPunctuation", "syntaxString",
                  "syntaxType", "syntaxVariable", "text", "thinkingHigh", "thinkingLow", "thinkingMax", "thinkingMedium",
                  "thinkingMinimal", "thinkingOff", "thinkingText", "thinkingXhigh", "toolDiffAdded", "toolDiffContext",
                  "toolDiffRemoved", "toolErrorBg", "toolOutput", "toolPendingBg", "toolSuccessBg", "toolTitle",
                  "userMessageBg", "userMessageText", "warning",
                ];
                const REQUIRED = COLORS.filter((c) => !OPTIONAL.includes(c));
                const COLOR_FORM = /^(#[0-9a-fA-F]{3}|#[0-9a-fA-F]{6}|oklch\(.*\)|okhsl\(.*\))$/;

                function checkValue(value, vars, chain) {
                  if (typeof value === "number") {
                    return Number.isInteger(value) && value >= 0 && value <= 255 ? null : "256-colour index out of range: " + value;
                  }
                  if (typeof value !== "string") return "colour must be a string or an integer";
                  if (value === "" || COLOR_FORM.test(value)) return null;
                  if (!Object.hasOwn(vars, value)) return "unknown variable " + JSON.stringify(value);
                  if (chain.includes(value)) return "circular variable " + JSON.stringify(value);
                  return checkValue(vars[value], vars, [...chain, value]);
                }

                function checkTheme(theme) {
                  if (typeof theme !== "object" || theme === null || Array.isArray(theme)) return ["theme must be a JSON object"];
                  const errors = [];
                  for (const key of Object.keys(theme)) {
                    if (!TOP_LEVEL.includes(key)) errors.push("unknown top-level key " + JSON.stringify(key));
                  }
                  if (theme.$schema !== SCHEMA) errors.push("$schema must be " + SCHEMA);
                  if (typeof theme.name !== "string" || theme.name === "" || theme.name.includes("/") || theme.name === "system") {
                    errors.push("name is missing or not allowed");
                  }
                  if (theme.appearance !== undefined && !["dark", "light"].includes(theme.appearance)) {
                    errors.push("appearance must be dark or light");
                  }
                  const vars = theme.vars ?? {};
                  for (const [name, value] of Object.entries(vars)) {
                    const error = checkValue(value, vars, [name]);
                    if (error) errors.push("vars." + name + ": " + error);
                  }
                  const colors = theme.colors ?? {};
                  for (const key of Object.keys(colors)) {
                    if (!COLORS.includes(key)) {
                      errors.push("unknown colour token " + JSON.stringify(key));
                    } else {
                      const error = checkValue(colors[key], vars, []);
                      if (error) errors.push("colors." + key + ": " + error);
                    }
                  }
                  for (const key of REQUIRED) {
                    if (!Object.hasOwn(colors, key)) errors.push("missing colour token " + key);
                  }
                  for (const key of Object.keys(theme.export ?? {})) {
                    if (!EXPORT.includes(key)) {
                      errors.push("unknown export token " + JSON.stringify(key));
                    } else {
                      const error = checkValue(theme.export[key], vars, []);
                      if (error) errors.push("export." + key + ": " + error);
                    }
                  }
                  return errors;
                }

                const files = fs.readdirSync("themes").filter((f) => f.endsWith(".json")).sort();
                if (files.length === 0) {
                  console.error("no theme found in themes/");
                  process.exitCode = 1;
                }
                for (const file of files) {
                  let errors;
                  try {
                    errors = checkTheme(JSON.parse(fs.readFileSync("themes/" + file, "utf8")));
                  } catch (e) {
                    errors = ["not valid JSON: " + e.message];
                  }
                  for (const error of errors) console.error(file + ": " + error);
                  if (errors.length > 0) process.exitCode = 1;
                }
                if (process.exitCode !== 1) console.log("themes ok: " + files.join(", "));
              '';
            in
            pkgs.runCommand "themes" { nativeBuildInputs = [ pkgs.nodejs_24 ]; } ''
              cd ${src}
              node ${themeCheck}
              touch $out
            '';
        };
    };
}
