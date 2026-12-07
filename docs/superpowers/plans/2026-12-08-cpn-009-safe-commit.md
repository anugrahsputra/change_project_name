# CPN-009 Safe --commit Implementation Plan

> **For agentic workers:** Follow `docs/workspace/executor.md`. Steps use checkbox (`- [ ]`) syntax for tracking. Git is read-only for you, the planner commits. The tests run git inside temp dirs only, which is fine.

**Goal:** `--commit` never stages the `.cpn_backup_*` folder, and skips the commit when the user had uncommitted work before the rename.

**Architecture:** `createGitCommit` stages with a pathspec that excludes `.cpn_backup_*`. A new `isWorkingTreeClean` helper runs `git status --porcelain`. `ProjectRenamer.rename` records that state before it writes anything, and `_handleGitCommit` skips with a warning when it was dirty.

**Tech Stack:** Dart 3.9+, `package:test`, `git` on PATH (the existing git test already needs it).

**Spec:** `backlog/tasks/cpn-009 - Stop-commit-from-committing-backups-and-unrelated-work.md`

**Effort:** medium

## Global Constraints

- No new dependencies.
- No `///` doc comments.
- `createGitCommit(Directory, String)` keeps its signature.

## Review Focus

- A project with `.cpn_backup*` in its `.gitignore` still commits fine. The planner checked: `git add -A -- . ':(exclude).cpn_backup_*'` exits 0 with and without that ignore line.
- A folder that isn't a git repo still prints `Not a git repository, skipping commit.`, not the dirty-tree warning. Task 2's order of checks.
- A dry run never calls `git status`. Task 2 only records the state when `!isDryRun && shouldCommit`.
- Untracked files count as dirty, since `git status --porcelain` lists them. Task 2's test uses an untracked file.

---

### Task 1: Exclude backups from staging

**Files:**
- Modify: `lib/src/utils.dart` (`createGitCommit`, line 166 onward)
- Test: `test/platform_rename_test.dart` (group `Git integration`)

**Interfaces:**
- Produces: nothing new.

- [ ] **Step 1: Write the failing test**

Move the `git init` + `user.email` + `user.name` setup from the existing `createGitCommit` test into a local `Future<void> initRepo()` inside the group, and use it there and here.

```dart
test('CPN-009: createGitCommit leaves backups unstaged', () async {
  await initRepo();
  await File(p.join(tempDir.path, 'a.txt')).writeAsString('a');
  final backup = Directory(p.join(tempDir.path, '.cpn_backup_2026-01-01T00-00-00'))
    ..createSync();
  await File(p.join(backup.path, 'pubspec.yaml')).writeAsString('name: x\n');

  expect(await createGitCommit(tempDir, 'rename'), isTrue);

  final tracked = await Process.run('git', ['ls-files'], workingDirectory: tempDir.path);
  expect(tracked.stdout.toString().trim(), 'a.txt');
});
```

- [ ] **Step 2: Run it and see it fail**

Run: `dart test test/platform_rename_test.dart --name CPN-009`
Expected: FAIL, `ls-files` also lists `.cpn_backup_.../pubspec.yaml`.

- [ ] **Step 3: Stage with an exclude pathspec**

Change the `git add` args to `['add', '-A', '--', '.', ':(exclude).cpn_backup_*']`.

- [ ] **Step 4: Run the group**

Run: `dart test test/platform_rename_test.dart`
Expected: PASS.

### Task 2: Skip the commit when the tree was dirty

**Files:**
- Modify: `lib/src/utils.dart` (new function next to `isGitRepository`)
- Modify: `lib/change_project_name.dart` (add `isWorkingTreeClean` to the `show` list)
- Modify: `lib/src/renamer.dart` (`rename` at line 24, `_handleGitCommit` at line 147)
- Test: `test/change_project_name_test.dart` (new group `CPN-009` at the end of `main`, with its own temp-dir `setUp` and `tearDown`)

**Interfaces:**
- Produces: `Future<bool> isWorkingTreeClean(Directory dir)` in `lib/src/utils.dart`, exported. Returns true only when `git status --porcelain` exits 0 with empty output. Any error returns false.
- Produces: `_handleGitCommit(String oldName, String newName, {required bool wasClean})`.

- [ ] **Step 1: Write the failing tests**

```dart
Future<void> initRepo() async {
  for (final args in [
    ['init'],
    ['config', 'user.email', 'test@example.com'],
    ['config', 'user.name', 'Tester'],
  ]) {
    await Process.run('git', args, workingDirectory: tempDir.path);
  }
}

Future<int> commitCount() async {
  final r = await Process.run('git', ['rev-list', '--count', 'HEAD'], workingDirectory: tempDir.path);
  return r.exitCode == 0 ? int.parse(r.stdout.toString().trim()) : 0;
}

test('CPN-009: skips commit when the tree was dirty', () async {
  await initRepo();
  await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
  await Process.run('git', ['add', '.'], workingDirectory: tempDir.path);
  await Process.run('git', ['commit', '-m', 'init'], workingDirectory: tempDir.path);
  await File('${tempDir.path}/notes.txt').writeAsString('wip');

  await ProjectRenamer(projectDir: tempDir, shouldBackup: false, shouldRefresh: false, shouldCommit: true)
      .rename('app', 'my_app');

  expect(await commitCount(), 1);
});

test('CPN-009: commits when the tree was clean', () async {
  await initRepo();
  await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
  await Process.run('git', ['add', '.'], workingDirectory: tempDir.path);
  await Process.run('git', ['commit', '-m', 'init'], workingDirectory: tempDir.path);

  await ProjectRenamer(projectDir: tempDir, shouldBackup: true, shouldRefresh: false, shouldCommit: true)
      .rename('app', 'my_app');

  expect(await commitCount(), 2);
  final tracked = await Process.run('git', ['ls-files'], workingDirectory: tempDir.path);
  expect(tracked.stdout.toString(), isNot(contains('.cpn_backup_')));
});
```

- [ ] **Step 2: Run them and see the dirty test fail**

Run: `dart test test/change_project_name_test.dart --name CPN-009`
Expected: the dirty test FAILS with 2 commits, and `notes.txt` gets committed. The clean test fails on `isWorkingTreeClean` not being defined only if you reference it. Otherwise it may already pass after Task 1.

- [ ] **Step 3: Implement `isWorkingTreeClean` and wire it in**

In `rename`, before the backup step: `final wasClean = !isDryRun && shouldCommit ? await isWorkingTreeClean(projectDir) : true;`. Pass it to `_handleGitCommit`. In `_handleGitCommit`, keep the `isGitRepository` check first. Then, when `!wasClean`, print `⚠️  Skipping git commit: there were uncommitted changes before the rename.` and return.

- [ ] **Step 4: Run the whole suite**

Run: `dart test`
Expected: all tests pass.

### Task 3: Verify and report

- [ ] **Step 1: Analyze**

Run: `dart analyze lib bin test`
Expected: `No issues found!`

- [ ] **Step 2: Dry run**

Run: `dart run bin/change_project_name.dart --dry-run --no-refresh --commit --value cpn_dry_check`
Expected: exits 0, prints no git lines, and `git status --short` shows nothing new afterwards.

- [ ] **Step 3: Write the report**

Write `.handoff/2026-12-08-cpn-009-safe-commit/executor.md` as `docs/workspace/executor.md` describes.
