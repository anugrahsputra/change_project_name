# CPN-013 Housekeeping Implementation Plan

> **For agentic workers:** Follow `docs/workspace/executor.md`. Steps use checkbox (`- [ ]`) syntax for tracking. Git is read-only for you, the planner commits.

**Goal:** The code is `dart format` clean, has no `///` comments, and runs on the latest `yaml` and `lints`.

**Architecture:** No behavior changes. Runs last in the queue, after CPN-011, 012 and 014, so the format pass doesn't collide with their diffs.

**Tech Stack:** Dart 3.9+.

**Spec:** `backlog/tasks/cpn-013 - Housekeeping-format-drop-doc-comments-bump-deps.md`

**Effort:** low

## Global Constraints

- No logic changes. If the new `lints` adds a finding that needs more than a mechanical fix, stop and report it.
- Only `lib/`, `bin/`, `test/`, `pubspec.yaml` and `pubspec.lock` change.

## Review Focus

- Every `///` comment that held a real reason survives as `//`. The rest are gone.
- The test count is the same before and after.

---

### Task 1: Comments

**Files:**
- Modify: `lib/src/utils.dart` (17 `///` lines today, more if CPN-011 to 014 left any)

- [ ] **Step 1: Note the test count**

Run: `dart test`
Expected: all pass. Write down the count.

- [ ] **Step 2: Drop or demote each `///` comment**

A comment that only restates the function name goes. A comment that says why (`defaultAppId` strips underscores because iOS bundle ids can't hold them, `packageVersion` must match `pubspec.yaml`) becomes `//`.

Run: `grep -rn "///" lib bin`
Expected: no output.

### Task 2: Format and dependencies

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock`, and whatever `dart format` touches in `lib/`, `bin/`, `test/`

- [ ] **Step 1: Bump the constraints**

In `pubspec.yaml` set `yaml: ^3.1.4` and `lints: ^6.1.0`. Run `dart pub get --no-example`.
Expected: `pubspec.lock` resolves `yaml 3.1.4` and `lints 6.1.0` or newer within those majors.

- [ ] **Step 2: Format**

Run: `dart format lib bin test`, then `dart format --output=none --set-exit-if-changed lib bin test`.
Expected: the second command exits 0.

- [ ] **Step 3: Analyze and test**

Run: `dart analyze lib bin test` and `dart test`
Expected: `No issues found!`, and the same test count as Task 1 Step 1.

### Task 3: Verify and report

- [ ] **Step 1: Dry run**

Run: `dart run bin/change_project_name.dart --dry-run --no-refresh --value cpn_dry_check`
Expected: exits 0, and `git status --short` shows only the files this plan changed.

- [ ] **Step 2: Write the report**

Write `.handoff/2026-12-09-cpn-013-housekeeping/executor.md` as `docs/workspace/executor.md` describes.
