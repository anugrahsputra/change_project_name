# CPN-010 Backup coverage Implementation Plan

> **For agentic workers:** Follow `docs/workspace/executor.md`. Steps use checkbox (`- [ ]`) syntax for tracking. Git is read-only for you, the planner commits.

**Goal:** The backup holds every file the rename can write, and nothing else, so a restore puts the project back exactly. That includes Dart files outside `lib/`, README and CHANGELOG, and the moved Android source tree.

**Architecture:** `createBackup` stops copying all of `android/` and `ios/`, which drags in `Pods/`, `.gradle/` and build output. It copies one directory, `android/app/src`, and a list of single files, all mirrored at their project-relative paths. `restoreBackup` replaces `android/app/src` wholesale and copies every other backed-up file back to the same relative path.

**Tech Stack:** Dart 3.9+, `package:test`, `package:path` (already a dependency).

**Spec:** `backlog/tasks/cpn-010 - Make-backup-and-restore-cover-every-file-the-rename-writes.md`

**Effort:** high

## Global Constraints

- No new dependencies. Use `package:path` (`p.join`, `p.relative`) in new code.
- No `///` doc comments.
- `createBackup(Directory) -> Future<String>` and `restoreBackup(Directory, String) -> Future<void>` keep their signatures.
- The backup folder name stays `.cpn_backup_<timestamp>`.

## What gets backed up

- Directory: `android/app/src`, whole. The Android rename moves package folders inside it.
- Files, when present: `pubspec.yaml`, `README.md`, `CHANGELOG.md`, `.dart_tool/package_config.json`, `android/app/build.gradle`, `android/app/build.gradle.kts`, `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner/Info.plist`.
- Files: everything `findDartFiles(projectDir)` returns.

Keep the fixed file list as one top-level `const` list in `utils.dart`. CPN-014 will add flavor config files to it.

## Review Focus

- A file outside `lib/` (`test/widget_test.dart`) that the imports step rewrote is restored byte for byte. Task 1's test.
- After a restore, the Android package folder is back at its old path and the new path is gone. Task 1's test.
- `ios/Pods/` and `android/.gradle/` are not copied. Task 2's test.
- The existing `CPN-003: Backup creation` and `CPN-RESTORE` tests still pass, because `pubspec.yaml` and `lib/main.dart` keep the same relative paths in the backup.
- A restore when the backup has no `android/app/src` leaves the live `android/app/src` alone. Task 1's restore only replaces the directory if the backup holds it.

---

### Task 1: Back up and restore by relative path

**Files:**
- Modify: `lib/src/utils.dart` (`createBackup`, `restoreBackup`, new `const` file list)
- Test: `test/change_project_name_test.dart` (group `ProjectRenamer Integration`, reusing its `setUp`)

**Interfaces:**
- Produces: nothing new beyond the internal `const` list.

- [ ] **Step 1: Write the failing test**

```dart
test('CPN-010: restore reverts every file the rename touched', () async {
  await Directory('${tempDir.path}/test').create();
  final widgetTest = File('${tempDir.path}/test/widget_test.dart');
  await widgetTest.writeAsString("import 'package:old_name/main.dart';\n");
  final readme = File('${tempDir.path}/README.md');
  await readme.writeAsString('OldTag\n');
  final ktDir = Directory('${tempDir.path}/android/app/src/main/kotlin/com/example/oldname')
    ..createSync(recursive: true);
  await File('${ktDir.path}/MainActivity.kt').writeAsString('package com.example.oldname\n');
  await File('${tempDir.path}/android/app/build.gradle')
      .writeAsString('applicationId "com.example.oldname"\n');

  final before = {
    for (final f in [widgetTest, readme, File('${ktDir.path}/MainActivity.kt')])
      f.path: await f.readAsString(),
  };

  final backupName = await createBackup(tempDir);
  await ProjectRenamer(
    projectDir: tempDir,
    shouldBackup: false,
    shouldRefresh: false,
    customReplacements: {'OldTag': 'NewTag'},
  ).rename('old_name', 'new_name');
  await restoreBackup(tempDir, backupName);

  for (final entry in before.entries) {
    expect(await File(entry.key).readAsString(), entry.value, reason: entry.key);
  }
  expect(
    Directory('${tempDir.path}/android/app/src/main/kotlin/com/example/newname').existsSync(),
    isFalse,
  );
});
```

- [ ] **Step 2: Run it and see it fail**

Run: `dart test test/change_project_name_test.dart --name CPN-010`
Expected: FAIL on `test/widget_test.dart`, which still imports `package:new_name`, and on `README.md`, which still says `NewTag`. The Kotlin checks pass today because `android/` is copied whole.

- [ ] **Step 3: Rewrite `createBackup` and `restoreBackup`**

`createBackup` copies "What gets backed up" into `<backup>/<relative path>`, using `copyDirectory` for `android/app/src`. `restoreBackup` does two things. If `<backup>/android/app/src` exists, it deletes the live `android/app/src` and copies the backup over. Then it walks the backup with `list(recursive: true)`, skips anything under `android/app/src`, and copies each file to `p.join(projectDir.path, p.relative(file.path, from: backupDir.path))`, creating parent folders. Delete the old comment above `restoreBackup` that says `lib/` holds `.dart` files only.

- [ ] **Step 4: Run the integration group**

Run: `dart test test/change_project_name_test.dart`
Expected: PASS, `CPN-003: Backup creation` and `CPN-RESTORE` included.

### Task 2: Leave build caches out

**Files:**
- Test: `test/change_project_name_test.dart` (group `ProjectRenamer Integration`)

**Interfaces:**
- Consumes: `createBackup` from Task 1.

- [ ] **Step 1: Write the test**

```dart
test('CPN-010: backup skips Pods and Gradle caches', () async {
  await Directory('${tempDir.path}/ios/Pods').create(recursive: true);
  await File('${tempDir.path}/ios/Pods/big.txt').writeAsString('x');
  await Directory('${tempDir.path}/android/.gradle').create(recursive: true);
  await File('${tempDir.path}/android/.gradle/cache.bin').writeAsString('x');

  final backupName = await createBackup(tempDir);

  expect(Directory('${tempDir.path}/$backupName/ios/Pods').existsSync(), isFalse);
  expect(Directory('${tempDir.path}/$backupName/android/.gradle').existsSync(), isFalse);
  expect(File('${tempDir.path}/$backupName/pubspec.yaml').existsSync(), isTrue);
});
```

- [ ] **Step 2: Run it**

Run: `dart test test/change_project_name_test.dart --name CPN-010`
Expected: PASS. Task 1 already stopped the whole-folder copies. If this fails, Task 1 still copies `ios/` or `android/` whole. Fix that, not the test.

- [ ] **Step 3: Run the whole suite**

Run: `dart test`
Expected: all tests pass.

### Task 3: Verify and report

- [ ] **Step 1: Analyze**

Run: `dart analyze lib bin test`
Expected: `No issues found!`

- [ ] **Step 2: Dry run**

Run: `dart run bin/change_project_name.dart --dry-run --no-refresh --value cpn_dry_check`
Expected: exits 0, no `.cpn_backup_*` folder appears, and `git status --short` shows nothing new afterwards.

- [ ] **Step 3: Write the report**

Write `.handoff/2026-12-08-cpn-010-backup-coverage/executor.md` as `docs/workspace/executor.md` describes.
