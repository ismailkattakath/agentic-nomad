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
        # The repo-shape check: CLAUDE.md, the attribution block, LICENSE, the shared CI jobs
        # and kattakath/.github pins no more than one release behind.
        shape.enable = true;
        # .gitignore is generated: the fleet baseline plus this repo's own lines.
        gitignore = {
          enable = true;
          extra = ''
            # Secrets — never committed (the baseline covers .env and .envrc.local)
            .env.*
            !.env.example
            # Tooling
            __pycache__/
            .ruff_cache/
            .claude/settings.local.json
            .claude/state/
            # The operator's host allowlist lives outside the repo (README § Host allowlist)
            .claude/hooks/hosts.json
          '';
        };
        # .claude/settings.json is generated: these keys plus the kit's attribution block.
        # The PostToolUse matcher must equal page_scope.MATCHER (tests/test_page_scope.py).
        claude = {
          enable = true;
          settings = {
            enabledMcpjsonServers = [
              "fli"
              "kiwi"
              "trivago"
              "airbnb"
              "liteapi"
            ];
            disabledMcpjsonServers = [
              "stripe"
              "bland"
            ];
            # The checklist method (kattakath/skills); this repo's table is CLAUDE.md § Tick evidence.
            enabledPlugins."tick-checklist@kattakath" = true;
            permissions = {
              allow = [
                "mcp__fli__*"
                "mcp__kiwi__*"
                "mcp__trivago__*"
                "mcp__airbnb__*"
                "Read(./docs/**)"
                "Bash(nix flake check *)"
                "Bash(python3 -m unittest *)"
                "Bash(node .claude/tools/fill-secret.mjs *)"
              ];
              deny = [
                "mcp__claude_ai_Google_Drive__share_file"
                "Read(./.env)"
                "Read(./.env.*)"
                "Read(./.envrc.local)"
                "Edit(./.envrc.local)"
                "Bash(curl *api.duffel.com*)"
                "Bash(curl *api.liteapi.travel*)"
                "Bash(curl *api.stripe.com*)"
                "Bash(secret exec *)"
                "Bash(secret reveal *)"
                "Bash(secret copy *)"
                "Bash(secret set *)"
              ];
            };
            hooks.PostToolUse = [
              {
                matcher = "^mcp__plugin_page-tools_(opera|chrome-devtools)__.*";
                hooks = [
                  {
                    type = "command";
                    command = ''python3 "$CLAUDE_PROJECT_DIR"/.claude/hooks/page_scope.py'';
                    timeout = 10;
                  }
                ];
              }
            ];
          };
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
          # and the hooks read. `.env.example` is generated from it (files: drift check);
          # `env-doctor` reports presence only. Left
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
            AGENTIC_NOMAD_HOSTS = {
              need = "optional";
              secret = false;
              note = "Path to the operator's host allowlist (hostpolicy.py, fill-secret.mjs); default ~/.config/agentic-nomad/hosts.json, shape .claude/hooks/hosts.example.json.";
            };
            NOMAD_CDP_URL = {
              need = "optional";
              secret = false;
              note = "CDP endpoint fill-secret.mjs fills over; default http://127.0.0.1:9222 (Opera's opera-cdp port).";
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
          # Generated from envCatalogue, so the example never drifts from env-doctor.
          files.file.".env.example".text = ''
            # Generated by repo-kit (nix run .#write-files) from flake.nix's envCatalogue; change
            # the catalogue, not this file. Copy to .env (git-ignored) or supply the values with
            # `secret exec`. Every variable is optional.
          ''
          + lib.concatMapStrings (
            n:
            let
              e = envCatalogue.${n};
            in
            "\n# ${e.note} (${e.need}, ${if e.secret then "secret" else "plain"})\n${n}=\n"
          ) envNames;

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
