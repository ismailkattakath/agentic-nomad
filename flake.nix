# agentic-nomad toolkit, on the fleet's shared repo shape (github:ismailkattakath/repo-kit).
#
#   nix develop           → uv/uvx, node/npx, python3, jq, gh, git
#   nix fmt               → treefmt (nixfmt + ruff-format)
#   nix flake check       → treefmt + toolchain-complete + the generated-file drift checks
#                           + project-gate (hook tests, OFFLINE)
#                           + every package (writeShellApplication shellchecks it at build)
#   nix run .#env-doctor  → which catalogued secrets are set (NAMES only, never values)
#   nix run .#write-files → regenerate .envrc, .editorconfig, devcontainer.json, LICENSE
#
# Dropped from the nix-dev-toolkit template on purpose: the Postgres stack and runner
# provisioning. Records live in Google (ADR-0002); this repo holds rules, skills and hooks only.
{
  description = "agentic-nomad — a Claude Code travel agent that runs unattended up to the payment page";

  inputs = {
    repo-kit.url = "github:ismailkattakath/repo-kit";
    nixpkgs.follows = "repo-kit/nixpkgs";
    flake-parts.follows = "repo-kit/flake-parts";
  };

  outputs =
    inputs@{ flake-parts, repo-kit, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ repo-kit.flakeModules.default ];

      repoKit = {
        name = "agentic-nomad";
        license = {
          spdx = "MIT";
          year = "2026";
          holder = "Ismail Kattakath";
        };
      };

      perSystem =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        let
          # ── Env catalogue: the single source of truth for every operator-set variable .mcp.json
          # and the hooks read. `.env.example` mirrors it; `env-doctor` reports presence only. Left
          # out on purpose: CLAUDE_PROJECT_DIR (set by Claude Code) and NOMAD_STATE_DIR (a
          # test-only override of page_scope.py's state directory).
          envCatalogue = {
            LITEAPI_API_KEY = {
              need = "optional";
              secret = true;
              note = "LiteAPI SANDBOX key (keys are environment-specific): rates search.";
            };
            DUFFEL_ACCESS_TOKEN = {
              need = "optional";
              secret = true;
              note = "Duffel duffel_test_ token, for the unbuilt fallback rail (ADR-0001). Use test tokens only; nothing checks the prefix any more.";
            };
            BLAND_API_KEY = {
              need = "optional";
              secret = true;
              note = "Bland voice MCP, for later; the server is disabled in settings.json.";
            };
            NOMAD_ALLOW_LIVE = {
              need = "optional";
              secret = false;
              note = "No effect since the spend guard was removed (2026-10-27); kept so .env.example stays in sync.";
            };
          };
          envNames = lib.attrNames envCatalogue;
          envTsv = lib.concatMapStringsSep "\n" (
            n:
            let
              e = envCatalogue.${n};
            in
            lib.concatStringsSep "\t" [
              n
              e.need
              (if e.secret then "secret" else "plain")
              e.note
            ]
          ) envNames;
          envTsvFile = pkgs.writeText "agentic-nomad-env-catalogue.tsv" envTsv;

          gateSrc = lib.fileset.toSource {
            root = ./.;
            fileset = lib.fileset.unions [
              ./.claude
              ./.mcp.json
            ];
          };
        in
        {
          repoKit = {
            devPackages = with pkgs; [
              uv
              nodejs_22
              python3
              jq
              gh
              git
            ];
            # Binaries .mcp.json, the hook and the skills shell out to. A package name is not a
            # binary name (uv ships uvx; nodejs_22 ships npx) — that map is what this check guards.
            requiredBins = [
              "uv"
              "uvx"
              "node"
              "npx"
              "python3"
              "jq"
              "gh"
              "git"
            ];
            shellHook = ''
              echo "agentic-nomad — ${toString (builtins.length envNames)} catalogued vars; nix run .#env-doctor"
            '';
          };

          packages.env-doctor = pkgs.writeShellApplication {
            name = "env-doctor";
            text = ''
              # PRESENCE ONLY. Never prints a value.
              printf '%-22s %-9s %-7s %s\n' VARIABLE NEED KIND STATUS
              while IFS=$'\t' read -r n need kind _note; do
                [ -z "$n" ] && continue
                if [ -n "''${!n:-}" ]; then st="set"; else st="MISSING"; fi
                printf '%-22s %-9s %-7s %s\n' "$n" "$need" "$kind" "$st"
              done < ${envTsvFile}
            '';
          };

          apps.env-doctor = {
            type = "app";
            program = "${config.packages.env-doctor}/bin/env-doctor";
            meta.description = "agentic-nomad env-doctor";
          };

          treefmt = {
            programs.ruff-format.enable = true;
            settings.global.excludes = [
              "*.lock"
              "flake.lock"
              "result"
              "result-*"
            ];
          };

          checks = {
            # Promote the package from evaluated to built: writeShellApplication shellchecks it.
            inherit (config.packages) env-doctor;

            # The real gate, offline: stdlib-only hook tests. Two commands, NOT `a && b`: under
            # the builder's `set -e` a failing `a` in an && list does not stop the script, so the
            # gate went green with a failing unittest (measured 2026-11-01).
            project-gate =
              pkgs.runCommandLocal "project-gate"
                {
                  nativeBuildInputs = [
                    pkgs.python3
                    pkgs.nodejs_22
                  ];
                }
                ''
                  mkdir gate
                  cp -R ${gateSrc}/. gate/
                  chmod -R u+w gate
                  cd gate
                  python3 -m unittest discover -s .claude/hooks/tests -v
                  node --test .claude/tools/tests/*.test.mjs
                  touch "$out"
                '';
          };
        };
    };
}
