# CPN-011 Windows paths Implementation Plan

> **For agentic workers:** Follow `docs/workspace/executor.md`. Steps use checkbox (`- [ ]`) syntax for tracking. Git is read-only for you, the planner commits.

**Goal:** File discovery skips `build/`, `.dart_tool/` and backups by whole folder name on every OS, file names come out right on Windows, and `flutter` starts on Windows.

**Architecture:** `findDartFiles` checks the path segments relative to the folder it scans, so a project that lives under a folder called `build` still gets scanned and `lib/rebuild/` is not skipped. Every place that cuts a file name out of a path uses `p.basename`. `runCommand` passes `runInShell: Platform.isWindows`, because `flutter` is a `.bat` file there.

**Tech Stack:** Dart 3.9+, `package:test`, `package:path` (already imported in `lib/src/utils.dart`).

**Spec:** `backlog/tasks/cpn-011 - Use-package-path-for-file-paths-so-the-tool-works-on-Windows.md`

**Effort:** medium

## Global Constraints

- No new dependencies.
- No `///` doc comments in new code.
- Public signatures in `lib/change_project_name.dart` stay as they are.
- Leave the `'${dir.path}/name'` joins alone. Windows accepts `/` in paths, so changing them is churn. Only the checks and file-name cuts below change.

## Review Focus

- A project under `/x/build/app` still has its Dart files found. Task 1's second test.
- `lib/rebuild/a.dart` is found, `build/`, `.dart_tool/` and `.cpn_backup_*` contents are not. Task 1's first test.
- `example/build/` and other nested `build` folders stay skipped, because any segment named `build` counts.
- No `split('/')` or `split(Platform.pathSeparator)` remains in `lib/`. Task 2's grep.

---

### Task 1: Segment-based exclusion in `findDartFiles`

**Files:**
- Modify: `lib/src/utils.dart` (`findDartFiles`)
- Test: `test/platform_rename_test.dart` (new group `CPN-011` with its own temp-dir `setUp`/`tearDown`)

- [ ] **Step 1: Write the failing tests**

```dart
Future<void> touch(String root, String rel) async {
  final f = File(p.join(root, rel));
  await f.parent.create(recursive: true);
  await f.writeAsString('');
}

test('CPN-011: findDartFiles skips excluded folders by whole name', () async {
  for (final rel in ['lib/rebuild/a.dart', 'lib/b.dart', 'build/c.dart',
      '.dart_tool/d.dart', '.cpn_backup_x/lib/e.dart']) {
    await touch(tempDir.path, rel);
  }
  final found = (await findDartFiles(tempDir))
      .map((f) => p.relative(f.path, from: tempDir.path))
      .toSet();
  expect(found, {p.join('lib', 'rebuild', 'a.dart'), p.join('lib', 'b.dart')});
});

test('CPN-011: findDartFiles works for a project inside a build folder', () async {
  final root = p.join(tempDir.path, 'build', 'app');
  await touch(root, 'lib/main.dart');
  expect(await findDartFiles(Directory(root)), hasLength(1));
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `dart test test/platform_rename_test.dart --name CPN-011`
Expected: both FAIL. The first misses `lib/rebuild/a.dart`, the second finds nothing.

- [ ] **Step 3: Rewrite the filter**

Split `p.relative(entity.path, from: dir.path)` with `p.split`. Skip the file when any segment is `build` or `.dart_tool`, or starts with `.cpn_backup`. Replace the old `///` comment above the function with nothing, the code says it.

- [ ] **Step 4: Run the file**

Run: `dart test test/platform_rename_test.dart`
Expected: PASS.

### Task 2: File names and `runInShell`

**Files:**
- Modify: `lib/src/utils.dart` (`copyDirectory`, `updateAndroidPackageName`, `_processSourceDirectory`, `runCommand`)

No new test. These only differ on Windows, and CI runs on Linux.

- [ ] **Step 1: Use `p.basename`**

Replace every `x.path.split('/').last` and `x.path.split(Platform.pathSeparator).last` with `p.basename(x.path)`. In `copyDirectory` build the target with `p.join(destination.path, p.basename(entity.path))`.

- [ ] **Step 2: Start processes through the shell on Windows**

In `runCommand`, call `Process.start('flutter', args, runInShell: Platform.isWindows)`. `git` is a real `.exe`, so the `Process.run('git', ...)` calls stay as they are.

- [ ] **Step 3: Check nothing is left**

Run: `grep -n "split('/')\|split(Platform.pathSeparator)" lib/`
Expected: no output.

- [ ] **Step 4: Run the whole suite**

Run: `dart test`
Expected: all tests pass.

### Task 3: Verify and report

- [ ] **Step 1: Analyze**

Run: `dart analyze lib bin test`
Expected: `No issues found!`

- [ ] **Step 2: Dry run**

Run: `dart run bin/change_project_name.dart --dry-run --no-refresh --value cpn_dry_check`
Expected: exits 0, still lists the same 3 Dart files as before, and `git status --short` shows nothing new afterwards.

- [ ] **Step 3: Write the report**

Write `.handoff/2026-12-09-cpn-011-windows-paths/executor.md` as `docs/workspace/executor.md` describes.
