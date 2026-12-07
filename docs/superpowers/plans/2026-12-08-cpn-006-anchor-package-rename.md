# CPN-006 Anchor package rename Implementation Plan

> **For agentic workers:** Follow `docs/workspace/executor.md`. Steps use checkbox (`- [ ]`) syntax for tracking. Git is read-only for you, the planner commits.

**Goal:** Rename only the exact package in Dart imports and the top-level `name:` line of `pubspec.yaml`.

**Architecture:** Two private methods in `ProjectRenamer` change their match. Imports match `package:<old>/` instead of `package:<old>`. The pubspec step swaps `replaceFirst('name: <old>')` for a line-anchored regex that keeps the original spacing and quotes.

**Tech Stack:** Dart 3.9+, `package:test`.

**Spec:** `backlog/tasks/cpn-006 - Anchor-package-import-rewrite-to-the-exact-package-name.md`

**Effort:** medium

## Global Constraints

- No new dependencies. Stdlib `RegExp` only.
- No `///` doc comments.
- Dry run stays write-free: the `if (!isDryRun)` gates in both methods stay where they are.

## Review Focus

- Imports written with double quotes (`"package:app/x.dart"`) get rewritten like single-quoted ones. Covered by Task 1's test.
- `export` and `part of 'package:app/...'` lines get rewritten too. The substring match covers them, no extra test.
- A pubspec with CRLF line endings still gets its name rewritten. Task 2's quoted-name test uses `\r\n`.
- A comment line that contains `name: <old>` before the real `name:` line stays untouched. Task 2's comment test.
- `name:app` with no space after the colon still matches. Task 2's regex allows zero spaces.

---

### Task 1: Exact-match package imports

**Files:**
- Modify: `lib/src/renamer.dart` (`_updateImports`, lines 265-296)
- Test: `test/change_project_name_test.dart` (new group `CPN-006` at the end of `main`)

**Interfaces:**
- Consumes: `ProjectRenamer(projectDir:, shouldBackup: false, shouldRefresh: false)` and `rename(old, new)`, unchanged.
- Produces: nothing new.

- [ ] **Step 1: Write the failing test**

Add a `group('CPN-006', ...)` with its own `setUp` that creates a temp dir (`Directory.systemTemp.createTemp('cpn_006_')`) and a `tearDown` that deletes it. The project has no `android/` or `ios/`, which the renamer skips.

```dart
test('CPN-006: rewrites only exact package imports', () async {
  await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
  await Directory('${tempDir.path}/lib').create();
  await File('${tempDir.path}/lib/main.dart').writeAsString(
    "import 'package:app/a.dart';\n"
    'import "package:app/b.dart";\n'
    "import 'package:app_utils/c.dart';\n",
  );

  await ProjectRenamer(projectDir: tempDir, shouldBackup: false, shouldRefresh: false)
      .rename('app', 'my_app');

  final main = await File('${tempDir.path}/lib/main.dart').readAsString();
  expect(main, contains("package:my_app/a.dart"));
  expect(main, contains('"package:my_app/b.dart"'));
  expect(main, contains("package:app_utils/c.dart"));
  expect(main, isNot(contains('package:my_app_utils')));
});
```

- [ ] **Step 2: Run it and see it fail**

Run: `dart test --name "CPN-006: rewrites only exact"`
Expected: FAIL, the actual text contains `package:my_app_utils/c.dart`.

- [ ] **Step 3: Match `package:$oldName/` in `_updateImports`**

Use `'package:$oldName/'` for the `contains` check, the `replaceAll` (replacement `'package:$newName/'`), and the verbose occurrence count.

- [ ] **Step 4: Run it and see it pass**

Run: `dart test --name CPN-006`
Expected: PASS

### Task 2: Line-anchored pubspec name

**Files:**
- Modify: `lib/src/renamer.dart` (`_updatePubspec`, lines 243-263)
- Test: `test/change_project_name_test.dart` (same `CPN-006` group)

**Interfaces:**
- Consumes: the `CPN-006` group's `setUp` from Task 1.
- Produces: nothing new.

- [ ] **Step 1: Write the failing tests**

```dart
test('CPN-006: rewrites quoted pubspec name with CRLF', () async {
  await File('${tempDir.path}/pubspec.yaml')
      .writeAsString('name: "app"\r\nversion: 1.0.0\r\n');

  await ProjectRenamer(projectDir: tempDir, shouldBackup: false, shouldRefresh: false)
      .rename('app', 'my_app');

  expect(
    await File('${tempDir.path}/pubspec.yaml').readAsString(),
    'name: "my_app"\r\nversion: 1.0.0\r\n',
  );
});

test('CPN-006: leaves comments and dependencies alone', () async {
  await File('${tempDir.path}/pubspec.yaml').writeAsString(
    '# old name: app\nname: app\ndependencies:\n  app_utils: ^1.0.0\n',
  );

  await ProjectRenamer(projectDir: tempDir, shouldBackup: false, shouldRefresh: false)
      .rename('app', 'my_app');

  expect(
    await File('${tempDir.path}/pubspec.yaml').readAsString(),
    '# old name: app\nname: my_app\ndependencies:\n  app_utils: ^1.0.0\n',
  );
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `dart test --name CPN-006`
Expected: the quoted test FAILS (pubspec unchanged). The comment test FAILS (the comment line changes and `name: app` stays).

- [ ] **Step 3: Replace the `replaceFirst` in `_updatePubspec`**

Use `replaceFirstMapped` with this regex, and write back `name:<spacing><quote><newName><quote>`:

```dart
RegExp(
  '^name:([ \\t]*)(["\']?)${RegExp.escape(oldName)}\\2(?![A-Za-z0-9_])',
  multiLine: true,
)
```

Group 1 is the spacing and group 2 the optional quote. Delete the four-line comment block above the old `replaceFirst`. The regex explains itself.

- [ ] **Step 4: Run the whole suite**

Run: `dart test`
Expected: all tests pass, the 3 new ones included.

### Task 3: Verify and report

- [ ] **Step 1: Analyze**

Run: `dart analyze lib bin test`
Expected: `No issues found!`

- [ ] **Step 2: Dry run**

Run: `dart run bin/change_project_name.dart --dry-run --no-refresh --value cpn_dry_check`
Expected: lists `Would update: pubspec.yaml` and the Dart files that import `package:change_project_name/`. `git status --short` shows no new changes afterwards.

- [ ] **Step 3: Write the report**

Write `.handoff/2026-12-08-cpn-006-anchor-package-rename/executor.md` as `docs/workspace/executor.md` describes.
