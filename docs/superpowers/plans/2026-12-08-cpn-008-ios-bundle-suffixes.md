# CPN-008 iOS bundle id suffixes Implementation Plan

> **For agentic workers:** Follow `docs/workspace/executor.md`. Steps use checkbox (`- [ ]`) syntax for tracking. Git is read-only for you, the planner commits.

**Goal:** Rename the base iOS bundle id and keep every suffix that hangs off it (`.dev`, `.widget`, `.RunnerTests`), and say nothing in a dry run when the id doesn't change.

**Architecture:** A new pure function `rewriteBundleIds` in `lib/src/utils.dart` works out the base ids and rewrites them in the `project.pbxproj` text. `updateIOSBundleId` calls it. `ProjectRenamer._updateIOS` calls it on the file text to decide whether there is anything to report before it writes.

**Tech Stack:** Dart 3.9+, `package:test`, `dart:async` (`runZoned` to capture `print` in one test).

**Spec:** `backlog/tasks/cpn-008 - Preserve-iOS-bundle-id-suffixes-for-flavors-and-extensions.md`

**Effort:** high

## Global Constraints

- No new dependencies.
- No `///` doc comments.
- `updateIOSBundleId(Directory, String)` keeps its signature.

## How base ids are chosen

Apple requires an extension's bundle id to start with its host app's id, and flavors are built the same way. So in the set of `PRODUCT_BUNDLE_IDENTIFIER` values:

- Skip any value containing `$` (build-setting variables).
- A value is a **base** when no other value `b` in the set has it as `b` followed by `.` and more text.
- Each value equal to a base, or starting with `<base>.`, becomes `newBase` plus the rest of the value.

A project can have more than one base. use_me has both `com.downormal.use_me` and `com.downormal.useMe`, and both are the same app, so both become the new id.

Values may be quoted (`"com.x.app"`). Keep the quotes.

## Review Focus

- Flavor (`.dev`), extension (`.widget`) and test (`.RunnerTests`) suffixes survive. Task 1's test.
- Two different bases in one project both move to the new id. Task 1's test.
- `$(PRODUCT_BUNDLE_IDENTIFIER).ext` stays byte-for-byte. Task 1's test.
- A quoted value keeps its quotes. Task 1's test.
- A dry run with an unchanged id prints no `Bundle ID` line. Task 2's test.

---

### Task 1: `rewriteBundleIds`

**Files:**
- Modify: `lib/src/utils.dart` (`updateIOSBundleId`, line 413 onward)
- Modify: `lib/change_project_name.dart` (add `rewriteBundleIds` to the `show` list)
- Test: `test/platform_rename_test.dart` (group `iOS renaming`)

**Interfaces:**
- Produces: `String rewriteBundleIds(String pbxproj, String newBase)` in `lib/src/utils.dart`, exported. Returns the input unchanged when nothing differs.
- Produces: `updateIOSBundleId` now reads the file, calls `rewriteBundleIds`, and writes and prints only when the text changed.

- [ ] **Step 1: Write the failing tests**

```dart
test('CPN-008: keeps suffixes and rewrites every base', () {
  const input = '''
PRODUCT_BUNDLE_IDENTIFIER = com.x.my_app;
PRODUCT_BUNDLE_IDENTIFIER = com.x.my_app.dev;
PRODUCT_BUNDLE_IDENTIFIER = "com.x.my_app.widget";
PRODUCT_BUNDLE_IDENTIFIER = com.x.myApp;
PRODUCT_BUNDLE_IDENTIFIER = com.x.myApp.RunnerTests;
PRODUCT_BUNDLE_IDENTIFIER = "\$(PRODUCT_BUNDLE_IDENTIFIER).ext";
''';
  expect(rewriteBundleIds(input, 'com.y.new'), '''
PRODUCT_BUNDLE_IDENTIFIER = com.y.new;
PRODUCT_BUNDLE_IDENTIFIER = com.y.new.dev;
PRODUCT_BUNDLE_IDENTIFIER = "com.y.new.widget";
PRODUCT_BUNDLE_IDENTIFIER = com.y.new;
PRODUCT_BUNDLE_IDENTIFIER = com.y.new.RunnerTests;
PRODUCT_BUNDLE_IDENTIFIER = "\$(PRODUCT_BUNDLE_IDENTIFIER).ext";
''');
});

test('CPN-008: unchanged id returns the same text', () {
  const input = 'PRODUCT_BUNDLE_IDENTIFIER = com.x.app;\nPRODUCT_BUNDLE_IDENTIFIER = com.x.app.dev;\n';
  expect(rewriteBundleIds(input, 'com.x.app'), input);
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `dart test test/platform_rename_test.dart --name CPN-008`
Expected: compile error, `rewriteBundleIds` isn't defined.

- [ ] **Step 3: Implement `rewriteBundleIds` and route `updateIOSBundleId` through it**

Follow "How base ids are chosen" above. Match values with `RegExp(r'PRODUCT_BUNDLE_IDENTIFIER\s*=\s*("?)([^";]+)\1;')`. Delete the old `.RunnerTests` special case and its comment, since the general rule covers it. `updateIOSBundleId` skips the write and the `Updated:` line when the result equals the input.

- [ ] **Step 4: Run the iOS group**

Run: `dart test test/platform_rename_test.dart`
Expected: PASS, the two existing `updateIOSBundleId` tests included.

### Task 2: Quiet dry run when the id is unchanged

**Files:**
- Modify: `lib/src/renamer.dart` (`_updateIOS`, lines 211-241)
- Test: `test/change_project_name_test.dart` (new group `CPN-008` at the end of `main`, with its own temp-dir `setUp` and `tearDown`)

**Interfaces:**
- Consumes: `rewriteBundleIds` from Task 1.

- [ ] **Step 1: Write the failing test**

```dart
test('CPN-008: dry run says nothing about an unchanged bundle id', () async {
  await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
  await Directory('${tempDir.path}/ios/Runner.xcodeproj').create(recursive: true);
  await File('${tempDir.path}/ios/Runner.xcodeproj/project.pbxproj')
      .writeAsString('PRODUCT_BUNDLE_IDENTIFIER = com.x.app;\n');

  final lines = <String>[];
  await runZoned(
    () => ProjectRenamer(projectDir: tempDir, isDryRun: true, shouldRefresh: false)
        .rename('app', 'app', newPackageName: 'com.x.app'),
    zoneSpecification: ZoneSpecification(print: (_, _, _, line) => lines.add(line)),
  );

  expect(lines.where((l) => l.contains('Bundle ID')), isEmpty);
});
```

Add `import 'dart:async';` to the test file.

- [ ] **Step 2: Run it and see it fail**

Run: `dart test test/change_project_name_test.dart --name CPN-008`
Expected: FAIL, one `Bundle ID: com.x.app (would change)` line was printed.

- [ ] **Step 3: Compare before reporting in `_updateIOS`**

Read `ios/Runner.xcodeproj/project.pbxproj` when it exists. If `rewriteBundleIds(content, targetBundleId)` equals `content`, skip the `Bundle ID` line and the write. Otherwise keep today's print and the `if (!isDryRun) updateIOSBundleId(...)` call. A missing pbxproj means no line and no call.

- [ ] **Step 4: Run the whole suite**

Run: `dart test`
Expected: all tests pass.

### Task 3: Verify and report

- [ ] **Step 1: Analyze**

Run: `dart analyze lib bin test`
Expected: `No issues found!`

- [ ] **Step 2: Dry run**

Run: `dart run bin/change_project_name.dart --dry-run --no-refresh --value cpn_dry_check`
Expected: exits 0, and `git status --short` shows nothing new afterwards.

- [ ] **Step 3: Write the report**

Write `.handoff/2026-12-08-cpn-008-ios-bundle-suffixes/executor.md` as `docs/workspace/executor.md` describes.
