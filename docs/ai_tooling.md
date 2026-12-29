# AI tooling

Detailed AI tooling contract for `prro`. Operating rules, package policy and
critical invariants live in [`../AGENTS.md`](../AGENTS.md); architecture and
flows in [`architecture.md`](architecture.md).

These tools are available-when-needed, not mandatory for every task. The only
mandatory rule is the hot reload/restart check below when a debug app is
running.

## Skills

- Official Flutter/Dart/Google skills live in `.agents/skills/` (restored from
  the tracked `skills-lock.json`; the directory is git-ignored).
- Load the relevant skill before a matching task.
- If skills are missing, run `npx skills install`; advance versions with
  `npx skills update`.
- Package-shipped skills are optional and package-specific.
- Skills are procedural guides, not permission to ignore this repo's stack or
  architecture — see `AGENTS.md`.

## Dart MCP

Use the Dart MCP tools when available, falling back to the CLI targets in
`AGENTS.md` otherwise:

- `run_tests` instead of shell `flutter test` when the tool is available;
  `analyze_files` for analysis.
- `pub_dev_search`, `read_package_uris`, `rip_grep_packages` for package
  research and inspection.
- `lsp`, `dtd`, `hot_reload`, `hot_restart`, `widget_inspector` when relevant.

## Developer Knowledge MCP

Use for current official Flutter/Dart docs and API changes; inspect search
snippets before fetching full pages.

## Hot reload rule

Official Flutter rule adapted for this repo: after edits under `lib/**/*.dart`,
when a debug app is running, discover/connect with `dtd` and:

- call `hot_reload` for UI/simple changes;
- use `hot_restart` for `main`, `initState`, globals/static state,
  DI/router/generated code.

Skip for `test/`, `integration_test/`, and comment/whitespace-only changes. If
no app is running, continue without blocking.
