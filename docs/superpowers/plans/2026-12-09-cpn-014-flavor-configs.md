# CPN-014 Flavor configs Implementation Plan

> **For agentic workers:** Follow `docs/workspace/executor.md`. Steps use checkbox (`- [ ]`) syntax for tracking. Git is read-only for you, the planner commits.

**Goal:** A flavored project (flutter_flavorizr layout) gets its per-flavor application ids and app names renamed, keeps each flavor's suffix, and no longer has its `$(BUNDLE_DISPLAY_NAME)` or `@string/app_name` references overwritten with a literal name.

**Architecture:** The Android id rename reads every `*.gradle` and `*.gradle.kts` file directly under `android/app`. A new pure function `renameFlavorNames` finds the words all flavor names share and swaps them for the new app name. `updateAndroidAppName` applies it to `app_name` resValues in those Gradle files, and `updateIOSAppName` applies it to `BUNDLE_NAME` and `BUNDLE_DISPLAY_NAME` in `ios/Flutter/*.xcconfig`. Both leave references (`@string/...`, `$(...)`) alone. The backup picks up the same files.

**Tech Stack:** Dart 3.9+, `package:test`, `package:path`.

**Spec:** `backlog/tasks/cpn-014 - Rename-ids-and-names-in-flavor-configs.md`

**Effort:** high

## Global Constraints

- No new dependencies.
- No `///` doc comments in new code.
- `updateAndroidPackageName`, `updateAndroidAppName` and `updateIOSAppName` keep their signatures.
- Use `_replacePackageId` (CPN-007) for ids. Don't add another id matcher.

## The real layout

From use_me, the target this task exists for:

```kotlin
// android/app/flavorizr.gradle.kts
applicationId = "com.downormal.use_me.latte"
resValue(type = "string", name = "app_name", value = "Use Me Latte")
applicationId = "com.downormal.use_me"
resValue(type = "string", name = "app_name", value = "Use Me")
```

```text
// ios/Flutter/latteDebug.xcconfig
#include "Generated.xcconfig"
ASSET_PREFIX=latte
BUNDLE_NAME=Use Me Latte
BUNDLE_DISPLAY_NAME=Use Me Latte
```

`AndroidManifest.xml` has `android:label="@string/app_name"`. `Info.plist` has `<string>$(BUNDLE_DISPLAY_NAME)</string>` and `<string>$(BUNDLE_NAME)</string>`.

## How flavor names are renamed

`renameFlavorNames(names, newName)` splits each name on spaces and takes the longest run of leading words every name shares. Each name becomes `newName` plus whatever followed that run. With `Use Me`, `Use Me Latte`, `Use Me Macchiato` the shared run is `Use Me`. With one name, the run is the whole name. When the names share no leading word, return every name unchanged: guessing would give two flavors the same name.

## Review Focus

- `com.old.app.latte` in `flavorizr.gradle.kts` becomes `com.new.app.latte`. Task 1's test.
- `@string/app_name` in the manifest and `$(BUNDLE_DISPLAY_NAME)` in `Info.plist` stay byte for byte. Task 3's tests.
- Flavor names with no shared first word stay as they are. Task 2's test.
- A plain project (no flavors, literal label and plist names) still gets its name, as the existing `updateAndroidAppName` and `updateIOSAppName` tests check.
- After a restore, `flavorizr.gradle.kts` and every flavor xcconfig are back. Task 4's test.

---

### Task 1: Every Gradle file under `android/app`

**Files:**
- Modify: `lib/src/utils.dart` (`updateAndroidPackageName`, the `gradleFiles` list)
- Test: `test/platform_rename_test.dart` (group `Android renaming`)

- [ ] **Step 1: Write the failing test**

```dart
test('CPN-014: flavor application ids keep their suffix', () async {
  final app = Directory(p.join(tempDir.path, 'android/app'))..createSync(recursive: true);
  final flavors = File(p.join(app.path, 'flavorizr.gradle.kts'));
  await flavors.writeAsString(
      'applicationId = "com.old.app.latte"\napplicationId = "com.old.app"\n');

  await updateAndroidPackageName(tempDir, 'com.old.app', 'com.new.app');

  expect(await flavors.readAsString(),
      'applicationId = "com.new.app.latte"\napplicationId = "com.new.app"\n');
});
```

- [ ] **Step 2: Run it and see it fail**

Run: `dart test test/platform_rename_test.dart --name CPN-014`
Expected: FAIL, the file is unchanged.

- [ ] **Step 3: List the Gradle files**

Replace the fixed two-file list with the files directly under `android/app` whose name ends in `.gradle` or `.gradle.kts`, when that folder exists. Print each as today, using `p.basename`.

- [ ] **Step 4: Run the file**

Run: `dart test test/platform_rename_test.dart`
Expected: PASS.

### Task 2: `renameFlavorNames`

**Files:**
- Modify: `lib/src/utils.dart` (new function next to `updateAndroidAppName`)
- Modify: `lib/change_project_name.dart` (add `renameFlavorNames` to the `show` list)
- Test: `test/platform_rename_test.dart` (new group `CPN-014`)

**Interfaces:**
- Produces: `Map<String, String> renameFlavorNames(Iterable<String> names, String newName)`, exported. Keys are the distinct input names, values their new names.

- [ ] **Step 1: Write the failing tests**

```dart
test('CPN-014: flavor names keep their suffix', () {
  expect(renameFlavorNames(['Use Me', 'Use Me Latte', 'Use Me Macchiato'], 'Brew'), {
    'Use Me': 'Brew',
    'Use Me Latte': 'Brew Latte',
    'Use Me Macchiato': 'Brew Macchiato',
  });
  expect(renameFlavorNames(['Use Me Dev', 'Use Me Prod'], 'Brew'),
      {'Use Me Dev': 'Brew Dev', 'Use Me Prod': 'Brew Prod'});
  expect(renameFlavorNames(['Use Me'], 'Brew'), {'Use Me': 'Brew'});
});

test('CPN-014: names with nothing in common stay', () {
  expect(renameFlavorNames(['Dev App', 'Prod App'], 'Brew'),
      {'Dev App': 'Dev App', 'Prod App': 'Prod App'});
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `dart test test/platform_rename_test.dart --name CPN-014`
Expected: compile error, `renameFlavorNames` isn't defined.

- [ ] **Step 3: Implement it**

Follow "How flavor names are renamed" above. Words split on single spaces, joined back with single spaces.

- [ ] **Step 4: Run the file**

Run: `dart test test/platform_rename_test.dart`
Expected: PASS.

### Task 3: App names in flavor configs

**Files:**
- Modify: `lib/src/utils.dart` (`updateAndroidAppName`, `updateIOSAppName`)
- Test: `test/platform_rename_test.dart` (group `CPN-014`)

**Interfaces:**
- Consumes: `renameFlavorNames` from Task 2.

- [ ] **Step 1: Write the failing tests**

```dart
test('CPN-014: Android flavor app names, manifest reference kept', () async {
  final app = Directory(p.join(tempDir.path, 'android/app/src/main'))..createSync(recursive: true);
  final manifest = File(p.join(app.path, 'AndroidManifest.xml'));
  await manifest.writeAsString('<application android:label="@string/app_name">\n');
  final flavors = File(p.join(tempDir.path, 'android/app/flavorizr.gradle.kts'));
  await flavors.writeAsString(
      'resValue(type = "string", name = "app_name", value = "Use Me Latte")\n'
      'resValue(type = "string", name = "app_name", value = "Use Me")\n');

  await updateAndroidAppName(tempDir, 'Brew');

  expect(await manifest.readAsString(), '<application android:label="@string/app_name">\n');
  expect(await flavors.readAsString(),
      'resValue(type = "string", name = "app_name", value = "Brew Latte")\n'
      'resValue(type = "string", name = "app_name", value = "Brew")\n');
});

test('CPN-014: iOS flavor xcconfig names, plist references kept', () async {
  final flutterDir = Directory(p.join(tempDir.path, 'ios/Flutter'))..createSync(recursive: true);
  final latte = File(p.join(flutterDir.path, 'latteDebug.xcconfig'));
  await latte.writeAsString('#include "Generated.xcconfig"\nASSET_PREFIX=latte\n'
      'BUNDLE_NAME=Use Me Latte\nBUNDLE_DISPLAY_NAME=Use Me Latte\n');
  final espresso = File(p.join(flutterDir.path, 'espressoRelease.xcconfig'));
  await espresso.writeAsString('BUNDLE_NAME=Use Me\nBUNDLE_DISPLAY_NAME=Use Me\n');
  final runner = Directory(p.join(tempDir.path, 'ios/Runner'))..createSync(recursive: true);
  final plist = File(p.join(runner.path, 'Info.plist'));
  const plistText = '<key>CFBundleDisplayName</key>\n\t<string>\$(BUNDLE_DISPLAY_NAME)</string>\n'
      '<key>CFBundleName</key>\n\t<string>\$(BUNDLE_NAME)</string>\n';
  await plist.writeAsString(plistText);

  await updateIOSAppName(tempDir, 'Brew');

  expect(await plist.readAsString(), plistText);
  expect(await latte.readAsString(), '#include "Generated.xcconfig"\nASSET_PREFIX=latte\n'
      'BUNDLE_NAME=Brew Latte\nBUNDLE_DISPLAY_NAME=Brew Latte\n');
  expect(await espresso.readAsString(), 'BUNDLE_NAME=Brew\nBUNDLE_DISPLAY_NAME=Brew\n');
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `dart test test/platform_rename_test.dart --name CPN-014`
Expected: both FAIL. The manifest label and plist values get overwritten with `Brew`, and the flavor files are unchanged.

- [ ] **Step 3: Implement**

- Manifest and `Info.plist`: replace a value only when it doesn't start with `@` (manifest) or contain `$(` (plist). Use `replaceFirstMapped` and return the match unchanged otherwise.
- Android flavors: in every Gradle file from Task 1, collect the values of
  `RegExp(r'(resValue\s*\(?\s*(?:type\s*=\s*)?"string"\s*,\s*(?:name\s*=\s*)?"app_name"\s*,\s*(?:value\s*=\s*)?")([^"]*)(")')`
  across all files, call `renameFlavorNames` once, then rewrite group 2 in each file. That regex covers both the Kotlin DSL and Groovy `resValue "string", "app_name", "X"` forms.
- iOS flavors: same over every `ios/Flutter/*.xcconfig`, with
  `RegExp(r'^(BUNDLE_(?:DISPLAY_)?NAME\s*=\s*)([^\r\n]*)', multiLine: true)`. Collect values from both keys in all files together, so a flavor's name and display name move the same way.
- Write and print `✅ Updated: <relative path>` only for files whose text changed.

- [ ] **Step 4: Run the whole suite**

Run: `dart test`
Expected: all tests pass, the existing plain-project app name tests included.

### Task 4: Back up the flavor files

**Files:**
- Modify: `lib/src/utils.dart` (`_backupFiles`, `createBackup`)
- Test: `test/change_project_name_test.dart` (group `ProjectRenamer Integration`)

- [ ] **Step 1: Write the failing test**

```dart
test('CPN-014: backup holds flavor Gradle and xcconfig files', () async {
  await Directory('${tempDir.path}/android/app').create(recursive: true);
  await File('${tempDir.path}/android/app/flavorizr.gradle.kts').writeAsString('x');
  await Directory('${tempDir.path}/ios/Flutter').create(recursive: true);
  await File('${tempDir.path}/ios/Flutter/latteDebug.xcconfig').writeAsString('x');

  final backupName = await createBackup(tempDir);

  expect(File('${tempDir.path}/$backupName/android/app/flavorizr.gradle.kts').existsSync(), isTrue);
  expect(File('${tempDir.path}/$backupName/ios/Flutter/latteDebug.xcconfig').existsSync(), isTrue);
});
```

- [ ] **Step 2: Run it and see it fail**

Run: `dart test test/change_project_name_test.dart --name CPN-014`
Expected: FAIL on the first expect.

- [ ] **Step 3: Add the files**

Drop `android/app/build.gradle` and `android/app/build.gradle.kts` from `_backupFiles`. In `createBackup`, add the Gradle files Task 1 lists and every `ios/Flutter/*.xcconfig` to the files it copies. Restore needs no change, it copies by relative path.

- [ ] **Step 4: Run the whole suite**

Run: `dart test`
Expected: all tests pass.

### Task 5: Verify and report

- [ ] **Step 1: Analyze**

Run: `dart analyze lib bin test`
Expected: `No issues found!`

- [ ] **Step 2: Dry run on a flavored copy**

Copy `~/Dev/projects/use_me` without its `build/`, `ios/Pods/` and `.dart_tool/` into a fresh `mktemp -d` folder. From there run
`dart run <repo>/bin/change_project_name.dart --dry-run --no-refresh --value brew --app-name Brew`.
Expected: exits 0, prints the package and bundle id lines and the app name lines, and the copy is unchanged afterwards. Never run it in `use_me` itself.

- [ ] **Step 3: Write the report**

Write `.handoff/2026-12-09-cpn-014-flavor-configs/executor.md` as `docs/workspace/executor.md` describes.
