# CPN-007 Android package collisions Implementation Plan

> **For agentic workers:** Follow `docs/workspace/executor.md`. Steps use checkbox (`- [ ]`) syntax for tracking. Git is read-only for you, the planner commits.

**Goal:** Rename the Android package id only where it appears as a whole id, and move the sources correctly when the new id sits under or above the old one.

**Architecture:** One private helper in `lib/src/utils.dart` does a bounded replace and replaces the three `replaceAll(oldPackageName, newPackageName)` calls in `updateAndroidPackageName` and `_processSourceDirectory`. The directory move goes through a temp folder so moving into a child or a parent of the old path works.

**Tech Stack:** Dart 3.9+, `package:test`, `package:path` (already used by the tests).

**Spec:** `backlog/tasks/cpn-007 - Fix-Android-package-rename-collisions-and-nested-package-moves.md`

**Effort:** high

## Global Constraints

- No new dependencies.
- No `///` doc comments.
- Keep `updateAndroidPackageName(Directory, String, String)` and its public signature as they are.

## Review Focus

- Fully qualified class names like `com.old.app.MainActivity` in the manifest still get renamed, since a `.` after the id is allowed. Task 1's test asserts it.
- `import com.old.app2.Helper` in a Kotlin file stays untouched. Task 1's test.
- Renaming to a child (`com.old.app` to `com.old.app.dev`) and to a parent (`com.old.app.dev` to `com.old.app`) both move the files. Task 2's tests.
- Empty old directories get removed after the move, but `src/main/kotlin` itself stays. Task 2's child test checks `kotlin/` still exists.
- The temp folder never survives the move. Task 2's tests assert no `.cpn_pkg_move` remains.

---

### Task 1: Whole-id replacement

**Files:**
- Modify: `lib/src/utils.dart` (`updateAndroidPackageName` lines 288-344, `_processSourceDirectory` lines 346-384)
- Test: `test/platform_rename_test.dart` (group `Android renaming`)

**Interfaces:**
- Produces: `String _replacePackageId(String content, String oldId, String newId)` in `lib/src/utils.dart`, private.

- [ ] **Step 1: Write the failing test**

```dart
test('CPN-007: leaves ids that only share a prefix', () async {
  final src = Directory(p.join(tempDir.path, 'android/app/src/main/kotlin/com/old/app'))
    ..createSync(recursive: true);
  await File(p.join(src.path, 'MainActivity.kt'))
      .writeAsString('package com.old.app\n\nimport com.old.app2.Helper\n');
  final gradle = File(p.join(tempDir.path, 'android/app/build.gradle'));
  await gradle.writeAsString('applicationId "com.old.app"\n// com.old.app2\n');
  final manifest = File(p.join(tempDir.path, 'android/app/src/main/AndroidManifest.xml'));
  await manifest.writeAsString('<activity android:name="com.old.app.MainActivity"/>\n');

  await updateAndroidPackageName(tempDir, 'com.old.app', 'com.new.app');

  expect(await gradle.readAsString(), 'applicationId "com.new.app"\n// com.old.app2\n');
  expect(await manifest.readAsString(), contains('com.new.app.MainActivity'));
  final kt = await File(p.join(tempDir.path,
          'android/app/src/main/kotlin/com/new/app/MainActivity.kt'))
      .readAsString();
  expect(kt, 'package com.new.app\n\nimport com.old.app2.Helper\n');
});
```

- [ ] **Step 2: Run it and see it fail**

Run: `dart test test/platform_rename_test.dart --name CPN-007`
Expected: FAIL, the gradle text contains `com.new.app2`.

- [ ] **Step 3: Add `_replacePackageId` and use it in all three places**

Match `oldId` with `RegExp.escape`, a lookbehind `(?<![A-Za-z0-9_.])` and a lookahead `(?![A-Za-z0-9_])`. A trailing `.` stays allowed so `com.old.app.MainActivity` matches. Keep the existing `contains(oldPackageName)` guards as they are.

- [ ] **Step 4: Run it and see it pass**

Run: `dart test test/platform_rename_test.dart`
Expected: PASS, the existing `updateAndroidPackageName and directory structure` test included.

### Task 2: Move through a temp folder

**Files:**
- Modify: `lib/src/utils.dart` (`_processSourceDirectory`, the "rename the directory structure" block)
- Test: `test/platform_rename_test.dart` (group `Android renaming`)

**Interfaces:**
- Consumes: `_replacePackageId` from Task 1.
- Produces: nothing new.

- [ ] **Step 1: Write the failing tests**

```dart
String kotlinPath(String pkg) =>
    p.join(tempDir.path, 'android/app/src/main/kotlin', p.joinAll(pkg.split('.')));

test('CPN-007: moves sources into a child package', () async {
  Directory(kotlinPath('com.old.app')).createSync(recursive: true);
  await File(p.join(kotlinPath('com.old.app'), 'MainActivity.kt'))
      .writeAsString('package com.old.app\n');

  await updateAndroidPackageName(tempDir, 'com.old.app', 'com.old.app.dev');

  final moved = File(p.join(kotlinPath('com.old.app.dev'), 'MainActivity.kt'));
  expect(await moved.readAsString(), 'package com.old.app.dev\n');
  expect(File(p.join(kotlinPath('com.old.app'), 'MainActivity.kt')).existsSync(), isFalse);
  expect(Directory(p.join(tempDir.path, 'android/app/src/main/kotlin/.cpn_pkg_move')).existsSync(), isFalse);
});

test('CPN-007: moves sources into a parent package', () async {
  Directory(kotlinPath('com.old.app.dev')).createSync(recursive: true);
  await File(p.join(kotlinPath('com.old.app.dev'), 'MainActivity.kt'))
      .writeAsString('package com.old.app.dev\n');

  await updateAndroidPackageName(tempDir, 'com.old.app.dev', 'com.old.app');

  final moved = File(p.join(kotlinPath('com.old.app'), 'MainActivity.kt'));
  expect(await moved.readAsString(), 'package com.old.app\n');
  expect(Directory(kotlinPath('com.old.app.dev')).existsSync(), isFalse);
  expect(Directory(p.join(tempDir.path, 'android/app/src/main/kotlin/.cpn_pkg_move')).existsSync(), isFalse);
});
```

Put `kotlinPath` inside the `Android renaming` group so it sees `tempDir`.

- [ ] **Step 2: Run them and see them fail**

Run: `dart test test/platform_rename_test.dart --name CPN-007`
Expected: the child test throws a `FileSystemException` from `renameSync`. The parent test fails too, on the moved file or the leftover `dev` folder.

- [ ] **Step 3: Rewrite the move block in `_processSourceDirectory`**

In this order:

1. Rename `oldPackageDir` to `<sourceDir>/.cpn_pkg_move`.
2. Call `_deleteEmptyDirectories(oldPackageDir.parent)` to clear the emptied parents.
3. Create `newPackageDir.parent` with `recursive: true`.
4. If `newPackageDir` does not exist, rename the temp folder to it. Otherwise move each child of the temp folder into `newPackageDir`, then delete the temp folder.

`_deleteEmptyDirectories` stays as is. Its `contains('src')` guard already stops it at the source set.

- [ ] **Step 4: Run the whole suite**

Run: `dart test`
Expected: all tests pass.

### Task 3: Verify and report

- [ ] **Step 1: Analyze**

Run: `dart analyze lib bin test`
Expected: `No issues found!`

- [ ] **Step 2: Dry run**

Run: `dart run bin/change_project_name.dart --dry-run --no-refresh --value cpn_dry_check`
Expected: exits 0, and `git status --short` shows nothing new afterwards. The repo has no `android/`, so the Android step prints its skip line.

- [ ] **Step 3: Write the report**

Write `.handoff/2026-12-08-cpn-007-android-package-collisions/executor.md` as `docs/workspace/executor.md` describes.
