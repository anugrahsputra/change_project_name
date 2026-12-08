# AGENTS.md

Guidance for AI Agents when working in this repository.

## Overview

**change_project_name** is a Dart CLI that renames a Flutter/Dart project. It updates `pubspec.yaml`, every `package:` import, the Android package name and app label, and the iOS bundle id and display name. It ships on pub.dev as the `change-project-name` executable.

`example/` is a Flutter app used as a rename target. It is not part of the package, and CI skips it so no Flutter SDK is needed.

## Commands

```bash
dart pub get --no-example                     # skip example/, it needs Flutter
dart analyze lib bin test                     # package:lints/recommended
dart fix --apply                              # mechanical lint fixes
dart test                                     # all
dart test test/platform_rename_test.dart      # one file
dart test --name CPN-004                      # one test, tests are tagged CPN-###

dart run bin/change_project_name.dart --help
dart run bin/change_project_name.dart --dry-run --value my_new_app
```

Check behavioral changes with `--dry-run` before a real run.

## Architecture

Three layers under `lib/src/`, re-exported by `lib/change_project_name.dart`.

- `bin/change_project_name.dart` is the CLI entry. It parses args with `package:args`, loads config, and resolves the new name in this order: `--value`, then the `--config` positional, then the config file, then an interactive prompt. It normalizes and validates the name, builds a `ProjectRenamer`, and calls `.rename()`. All prompting and precedence logic lives here.
- `src/renamer.dart` (`ProjectRenamer`) runs the fixed pipeline: backup, pubspec, imports, Android, iOS, `package_config.json`, custom replacements, git commit. It decides what runs and honors `isDryRun`. File mutations are delegated to `utils.dart`.
- `src/utils.dart` holds every filesystem and process side effect: file discovery, backups, Android/iOS rewriting, git, and the refresh step (`flutter clean` + `flutter pub get` for a Flutter app, `dart pub get` otherwise). Pure helpers (`isValidPackageName`, `normalizeName`) live here too.
- `src/config.dart` (`ProjectConfig`) parses `rename.json` (`name`, `app_name`, `package_name`, `custom_replacements`, `options.{backup,commit,refresh}`) and writes the `--init` template.

**Precedence.** CLI flags beat config, config beats defaults. In `bin/` that reads `argResults.wasParsed('x') ? argResults['x'] : (config?.x ?? default)`. Keep this pattern for new options. A flag left at its default must not clobber a config value.

**Mutations are string and regex `replaceAll`**, not structured editors. That's deliberate, it keeps the tool robust and dependency-light. The pubspec name uses a regex anchored to a top-level `name:` line, so comments and dependencies stay untouched. Imports match `package:<name>/`, never the bare prefix.

**Dry run.** `ProjectRenamer` gates every write. Helpers just do the work. New steps guard side effects behind `!isDryRun` and print a `Would ...` message otherwise.

**File walks.** `findDartFiles` excludes `build/`, `.dart_tool/`, and the `.cpn_backup` prefix. New walks must skip backups too.

**Android** rename also moves the Kotlin/Java package directory tree and removes the empty directories left behind.

## Testing

`package:test`. Tests carry IDs (`CPN-001`...) and build throwaway project trees in temp dirs. `dart:io` only, no mocks. They run real file operations, so assert on the resulting file contents.

## Code style

`analysis_options.yaml` is the authority on lints. The rules here are the things it can't enforce.

- **Naming:** `PascalCase` types, `camelCase` members, `snake_case` files.
- **Null safety:** avoid `!`. Prefer `?` and flow analysis.
- **Dependencies:** `path`, `yaml`, `args` only. Prefer the stdlib over a new dep.
- **Comments:** no `///` doc comments. Write a `//` comment only when the reason behind the code isn't obvious from reading it.
- **SDK:** `^3.9.0`. Don't use language features newer than that.

## Release

Conventional Commits (`chore:`, `fix:`, `ci:`, `deps:`, `docs:`). `git-cliff` builds `CHANGELOG.md` from them via `cliff.toml`. On a version bump, update `pubspec.yaml` and the `packageVersion` const together. CI (`.github/workflows/ci.yml`) runs analyze and test, and `publish.yml` publishes to pub.dev.

Tasks live in `backlog/` (Backlog.md, prefix `CPN`).

## Working guidelines

Adapted from [Karpathy's notes on LLM coding pitfalls](https://x.com/karpathy/status/2015883857489522876). Bias toward caution over speed; use judgment on trivial tasks.

- **Think before coding.** State assumptions explicitly; if uncertain, ask. Surface multiple interpretations and their tradeoffs instead of silently picking one. Push back when a simpler approach exists, and propose bold ideas when they'd meaningfully help.
- **Simplicity first.** Minimum code that solves the problem: no speculative features, single-use abstractions, unrequested configurability, or handling for impossible cases. If 200 lines could be 50, rewrite it. Would a senior engineer call this overcomplicated?
- **Surgical changes.** Touch only what the request requires. Don't refactor, reformat, or "improve" adjacent code; match existing style even if you'd do it differently. Mention unrelated dead code rather than deleting it. Remove only the orphans your own changes created. Every changed line should trace to the request. Be careful with destructive actions nobody asked for.
- **Goal-driven execution.** Turn tasks into verifiable goals. "Fix the bug" becomes "write a failing test that reproduces it, then make it pass". For multi-step work state a brief plan with a verification check per step, then loop until each is verified.

## Questions are read-only

A question asks for an answer, not for changes. If a message opens with "how hard would it be", "is it possible", "can X do Y", or otherwise asks rather than instructs, answer it and don't edit files.

If the answer is obvious and the change is trivial, still answer first and offer. Ask before making it.

## Match ceremony to the task

Don't spawn subagents or a multi-agent panel for work a single agent finishes in one pass. Delegation is for breadth or adversarial review, not ordinary tasks.

When several agents work in parallel, state file ownership upfront so they don't collide.

## Skills to load

Every AI agent loads these skills at the start of a session.

- `/antislop`
- `/unslop`
- `/karpathy-guidelines`
- `/in-your-own-words`

## Workspace

Facts for the multi-agent setup in `WORKSPACE.md`. Any agent can use them.

- Analyze: `dart analyze lib bin test` reports `No issues found!`
- Test: `dart test <test files for the change>`, then `dart test` before reporting done.
- Done when: a change to the rename pipeline or CLI flags is checked with `dart run bin/change_project_name.dart --dry-run --value <name>` and the `Would ...` output matches the intent.
- Source: `lib/`, `bin/`, `test/`. `example/` changes only when a task names it.
- Commits: Conventional Commits. `cliff.toml` lists the types that reach the changelog.
