# CPN-012 Dart pub get Implementation Plan

> **For agentic workers:** Follow `docs/workspace/executor.md`. Steps use checkbox (`- [ ]`) syntax for tracking. Git is read-only for you, the planner commits.

**Goal:** The refresh step runs `dart pub get` for a pure Dart package and keeps `flutter clean` + `flutter pub get` for a Flutter app, and the dry run names the command it would run.

**Architecture:** A new `isFlutterProject(Directory)` reads `pubspec.yaml` with `package:yaml`. `runPubGet` takes the project folder and picks the commands. `runCommand` gains a named `executable` (default `flutter`) and runs in the project folder. Both stay backward compatible because they are exported.

**Tech Stack:** Dart 3.9+, `package:test`, `package:yaml` (already a dependency), `dart:async` (`runZoned` in one test).

**Spec:** `backlog/tasks/cpn-012 - Use-dart-pub-get-for-pure-Dart-projects-on-refresh.md`

**Effort:** medium

## Global Constraints

- No new dependencies.
- No `///` doc comments in new code.
- Exported signatures stay compatible: `runPubGet([Directory? projectDir])`, `runCommand(List<String> args, {String executable = 'flutter', String? workingDirectory})`. A missing `projectDir` means `Directory.current`.
- Keep `runInShell: Platform.isWindows` from CPN-011 on the `Process.start` call.

## Review Focus

- A pubspec with `flutter: sdk: flutter` under `dependencies` is Flutter. One with `flutter` only under `dev_dependencies`, or none at all, is not. Task 1's tests.
- A missing or unparsable `pubspec.yaml` returns false and does not throw. Task 1's test.
- The dry run prints `dart pub get` for a pure Dart project. Task 2's test.
- The commands run in the project folder, not the shell's current folder.

---

### Task 1: `isFlutterProject`

**Files:**
- Modify: `lib/src/utils.dart` (new function next to `runPubGet`)
- Modify: `lib/change_project_name.dart` (add `isFlutterProject` to the `show` list)
- Test: `test/platform_rename_test.dart` (new group `CPN-012` with its own temp-dir `setUp`/`tearDown`)

**Interfaces:**
- Produces: `bool isFlutterProject(Directory projectDir)`, exported. True only when `dependencies.flutter` is a map whose `sdk` is `flutter`.

- [ ] **Step 1: Write the failing tests**

```dart
Future<void> pubspec(String text) =>
    File(p.join(tempDir.path, 'pubspec.yaml')).writeAsString(text);

test('CPN-012: flutter sdk dependency means a Flutter project', () async {
  await pubspec('name: app\ndependencies:\n  flutter:\n    sdk: flutter\n');
  expect(isFlutterProject(tempDir), isTrue);
});

test('CPN-012: pure Dart and dev-only flutter are not Flutter projects', () async {
  await pubspec('name: app\ndependencies:\n  path: ^1.9.0\n');
  expect(isFlutterProject(tempDir), isFalse);
  await pubspec('name: app\ndev_dependencies:\n  flutter:\n    sdk: flutter\n');
  expect(isFlutterProject(tempDir), isFalse);
});

test('CPN-012: missing or broken pubspec is not a Flutter project', () async {
  expect(isFlutterProject(tempDir), isFalse);
  await pubspec('name: [unclosed\n');
  expect(isFlutterProject(tempDir), isFalse);
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `dart test test/platform_rename_test.dart --name CPN-012`
Expected: compile error, `isFlutterProject` isn't defined.

- [ ] **Step 3: Implement it**

Read the file synchronously, `loadYaml`, check `doc['dependencies']['flutter']['sdk'] == 'flutter'` with type checks at each level. Catch any error and return false.

- [ ] **Step 4: Run the file**

Run: `dart test test/platform_rename_test.dart`
Expected: PASS.

### Task 2: Pick the command

**Files:**
- Modify: `lib/src/utils.dart` (`runPubGet`, `runCommand`, the `runPubGet()` call in `updatePackageConfig`)
- Modify: `lib/src/renamer.dart` (`_updatePackageConfig`, the dry-run branch)
- Test: `test/change_project_name_test.dart` (new group `CPN-012` at the end of `main`, with its own temp-dir `setUp`/`tearDown`)

**Interfaces:**
- Consumes: `isFlutterProject` from Task 1.

- [ ] **Step 1: Write the failing test**

```dart
test('CPN-012: dry run names dart pub get for a pure Dart project', () async {
  await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
  await Directory('${tempDir.path}/.dart_tool').create();
  await File('${tempDir.path}/.dart_tool/package_config.json').writeAsString(
      '{"configVersion":2,"packages":[{"name":"app","rootUri":"../"}]}');

  final lines = <String>[];
  await runZoned(
    () => ProjectRenamer(projectDir: tempDir, isDryRun: true).rename('app', 'new_app'),
    zoneSpecification: ZoneSpecification(print: (_, _, _, line) => lines.add(line)),
  );

  expect(lines, contains('   → Would also run dart pub get'));
});
```

- [ ] **Step 2: Run it and see it fail**

Run: `dart test test/change_project_name_test.dart --name CPN-012`
Expected: FAIL, the line reads `Would also run flutter clean and pub get`.

- [ ] **Step 3: Implement**

- `runCommand`: start `executable` with `workingDirectory`, and use `executable` in its two printed lines.
- `runPubGet([Directory? projectDir])`: for a Flutter project keep today's `flutter clean` then `flutter pub get`. Otherwise print `\n🚀 Running dart pub get...` and run `runCommand(['pub', 'get'], executable: 'dart', ...)`. Pass the project path as `workingDirectory` in every call.
- `updatePackageConfig` calls `runPubGet(projectDir)`.
- Dry run prints `   → Would also run flutter clean and flutter pub get` or `   → Would also run dart pub get`.

- [ ] **Step 4: Run the whole suite**

Run: `dart test`
Expected: all tests pass.

### Task 3: Verify and report

- [ ] **Step 1: Analyze**

Run: `dart analyze lib bin test`
Expected: `No issues found!`

- [ ] **Step 2: Dry run**

Run: `dart run bin/change_project_name.dart --dry-run --value cpn_dry_check`
Expected: exits 0, prints `→ Would also run dart pub get` (this repo is pure Dart), and `git status --short` shows nothing new afterwards.

- [ ] **Step 3: Write the report**

Write `.handoff/2026-12-09-cpn-012-dart-pub-get/executor.md` as `docs/workspace/executor.md` describes.
