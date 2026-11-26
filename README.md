# agentic-nomad

[![ci](https://github.com/ismailkattakath/agentic-nomad/actions/workflows/ci.yml/badge.svg)](https://github.com/ismailkattakath/agentic-nomad/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/github/license/ismailkattakath/agentic-nomad)](LICENSE)
[![Nix flake](https://img.shields.io/badge/Nix-flake-5277C3.svg?logo=nixos&logoColor=white)](flake.nix)

A Claude Code travel planner: search, book, pay, change, cancel, refund and support, with a human gate on every spend

## Background

It plans cheap trips and handles the booking lifecycle. **Every spend needs a human approval.**
Bookings are made on the supplier's own site (the `book-trip` skill), which needs no key.

## Install

You need [Nix](https://nixos.org/download) with flakes, [direnv](https://direnv.net) and Claude Code.

```bash
gh repo clone ismailkattakath/agentic-nomad && cd agentic-nomad
direnv allow                 # or: nix develop
nix run .#env-doctor         # which keys are set (names only)
claude                       # approve the project MCP servers when prompted
```

**Search works with no keys** (fli, Kiwi, Trivago, Airbnb). Apify needs the user-scope `apify`
plugin. LiteAPI rates (and its optional sandbox booking rail) need a free **LiteAPI sandbox** key
(`LITEAPI_API_KEY`); until it is set, Claude Code warns at startup and the `liteapi` server fails
to authenticate — expected.

### Secrets

Keys reach MCP servers only through `${VAR}` expansion in [`.mcp.json`](.mcp.json). Supply them from
`.envrc.local` (computed from the Keychain) or by launching under a wrapper such as
`secret exec LITEAPI_API_KEY=<keychain handle> -- claude`. Nothing secret is committed.
Stripe connects over **OAuth**, not a key (why: [`docs/adr/0001-stack.md`](docs/adr/0001-stack.md) § Money).

### Host allowlist

Where the browser may fill a passport field, and whose emails count as sign-in codes, is **your**
data, so it is not in the repo. Copy the shape and put your own domains in it:

```bash
mkdir -p ~/.config/agentic-nomad
cp .claude/hooks/hosts.example.json ~/.config/agentic-nomad/hosts.json   # then edit
```

Another path: set `AGENTIC_NOMAD_HOSTS`. If the file is missing or malformed,
`hostpolicy.py` (and so `fill-secret.mjs`) **refuses every fill**. It never falls back to allow.

## Usage

Ask Claude Code: *"Cheapest way from <home> to <destination>, <dates>, one adult, hostel or budget hotel."*

| Read | For |
|---|---|
| [`CLAUDE.md`](CLAUDE.md) | project memory: start here |
| [`docs/adr/`](docs/adr/) | why this stack and what it beat; the operating model (who does what) |
| [`.claude/`](.claude/) | the skills, subagents, rules, and the redaction and host-policy hooks with their tests |

## Contributing

See the [contributing guide](https://github.com/ismailkattakath/.github/blob/main/.github/CONTRIBUTING.md)
and the [Code of Conduct](https://github.com/ismailkattakath/.github/blob/main/.github/CODE_OF_CONDUCT.md).
Report security issues privately, as the [security policy](https://github.com/ismailkattakath/.github/blob/main/.github/SECURITY.md)
describes.

## License

[MIT](LICENSE) © 2026 Ismail Kattakath
