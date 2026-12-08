import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// Package version. Kept in sync with pubspec.yaml (asserted by CPN-VERSION test).
const packageVersion = '2.1.0';

/// Builds the default `com.example.*` application id / bundle id for [name].
/// Underscores are stripped — iOS bundle identifiers may not contain them.
String defaultAppId(String name) => 'com.example.${name.replaceAll('_', '')}';

Future<List<File>> findDartFiles(Directory dir) async {
  final files = <File>[];
  if (!await dir.exists()) return files;

  await for (final entity in dir.list(recursive: true, followLinks: false)) {
    if (entity is File &&
        entity.path.endsWith('.dart') &&
        !p.split(p.relative(entity.path, from: dir.path)).any((segment) =>
            segment == 'build' ||
            segment == '.dart_tool' ||
            segment.startsWith('.cpn_backup'))) {
      files.add(entity);
    }
  }
  return files;
}

/// Copies a directory recursively to a target location.
Future<void> copyDirectory(Directory source, Directory destination) async {
  await destination.create(recursive: true);
  await for (final entity in source.list(recursive: false)) {
    if (entity is Directory) {
      final newDirectory =
          Directory(p.join(destination.path, p.basename(entity.path)));
      await copyDirectory(entity, newDirectory);
    } else if (entity is File) {
      await entity.copy(
        p.join(destination.path, p.basename(entity.path)),
      );
    }
  }
}

const _backupFiles = [
  'pubspec.yaml',
  'README.md',
  'CHANGELOG.md',
  '.dart_tool/package_config.json',
  'ios/Runner.xcodeproj/project.pbxproj',
  'ios/Runner/Info.plist',
];

/// Creates a backup of the project's critical files.
Future<String> createBackup(Directory projectDir) async {
  final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
  final backupName = '.cpn_backup_$timestamp';
  final backupDir = Directory('${projectDir.path}/$backupName');

  if (await backupDir.exists()) {
    await backupDir.delete(recursive: true);
  }
  await backupDir.create(recursive: true);

  final androidSrc = Directory(p.join(projectDir.path, 'android', 'app', 'src'));
  if (await androidSrc.exists()) {
    await copyDirectory(androidSrc, Directory(p.join(backupDir.path, 'android', 'app', 'src')));
  }

  final files = [
    for (final path in _backupFiles) File(p.join(projectDir.path, path)),
    ..._gradleFiles(projectDir),
    ..._xcconfigFiles(projectDir),
    ...await findDartFiles(projectDir),
  ];
  for (final file in files) {
    if (await file.exists()) {
      final target = File(p.join(backupDir.path, p.relative(file.path, from: projectDir.path)));
      await target.parent.create(recursive: true);
      await file.copy(target.path);
    }
  }

  return backupName;
}

Future<void> restoreBackup(Directory projectDir, String backupName) async {
  final backupDir = Directory('${projectDir.path}/$backupName');
  if (!backupDir.existsSync()) return;

  // Replaced wholesale, because the rename moves package folders inside it.
  final srcBackup = Directory(p.join(backupDir.path, 'android', 'app', 'src'));
  if (srcBackup.existsSync()) {
    final live = Directory(p.join(projectDir.path, 'android', 'app', 'src'));
    if (live.existsSync()) await live.delete(recursive: true);
    await copyDirectory(srcBackup, live);
  }

  // Can't use findDartFiles here, it excludes .cpn_backup paths by design.
  await for (final entity in backupDir.list(recursive: true, followLinks: false)) {
    if (entity is File && !p.isWithin(srcBackup.path, entity.path)) {
      final target = File(p.join(projectDir.path, p.relative(entity.path, from: backupDir.path)));
      await target.parent.create(recursive: true);
      await entity.copy(target.path);
    }
  }
}

/// Validates a Dart package name according to Dart package naming conventions.
bool isValidPackageName(String name) {
  final regex = RegExp(r'^[a-z][a-z0-9_]*$');
  return regex.hasMatch(name);
}

/// Normalizes a string into a valid Dart package name (lowercase, underscores).
String normalizeName(String name) {
  // Insert underscore before uppercase letters (except the first one)
  final camelCaseRegex = RegExp(r'(?<!^)([A-Z])');
  final withUnderscores = name.trim().replaceAllMapped(
        camelCaseRegex,
        (match) => '_${match.group(1)}',
      );

  return withUnderscores
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}

/// Checks if the directory is a git repository.
Future<bool> isGitRepository(Directory dir) async {
  final gitDir = Directory('${dir.path}/.git');
  if (gitDir.existsSync()) return true;

  try {
    final result = await Process.run(
      'git',
      ['rev-parse', '--is-inside-work-tree'],
      workingDirectory: dir.path,
    );
    return result.exitCode == 0;
  } catch (_) {
    return false;
  }
}

Future<bool> isWorkingTreeClean(Directory dir) async {
  try {
    final result = await Process.run(
      'git',
      ['status', '--porcelain', '--untracked-files=normal', '--', ':/', ':(exclude).cpn_backup_*'],
      workingDirectory: dir.path,
    );
    return result.exitCode == 0 && result.stdout.toString().trim().isEmpty;
  } catch (_) {
    return false;
  }
}

/// Creates a git commit with the given message.
Future<bool> createGitCommit(Directory dir, String message) async {
  try {
    // 1. Stage all changes
    final addResult = await Process.run(
      'git',
      ['add', '-A', '--', '.', ':(exclude).cpn_backup_*'],
      workingDirectory: dir.path,
    );
    if (addResult.exitCode != 0) return false;

    // 2. Commit
    final commitResult = await Process.run(
      'git',
      ['commit', '-m', message],
      workingDirectory: dir.path,
    );
    return commitResult.exitCode == 0;
  } catch (_) {
    return false;
  }
}

/// Updates the '.dart_tool/package_config.json' file.
Future<void> updatePackageConfig(
  Directory projectDir,
  String oldName,
  String newName, {
  bool refresh = true,
}) async {
  final configFile = File('${projectDir.path}/.dart_tool/package_config.json');
  if (!configFile.existsSync()) return;

  try {
    final jsonContent = jsonDecode(await configFile.readAsString());

    if (jsonContent is Map && jsonContent.containsKey('packages')) {
      final packages = jsonContent['packages'] as List<dynamic>;
      bool updated = false;

      for (final pkg in packages) {
        if (pkg is Map && pkg['rootUri'] == '../' && pkg['name'] == oldName) {
          pkg['name'] = newName;
          updated = true;
        }
      }

      if (updated) {
        await configFile.writeAsString(
          const JsonEncoder.withIndent('  ').convert(jsonContent),
        );
        print('✅ Updated: .dart_tool/package_config.json');
        if (refresh) {
          await runPubGet(projectDir);
        }
      }
    }
  } catch (e) {
    print('⚠️  Warning: Could not update .dart_tool/package_config.json: $e');
  }
}

bool isFlutterProject(Directory projectDir) {
  try {
    final pubspec = File(p.join(projectDir.path, 'pubspec.yaml'));
    return switch (loadYaml(pubspec.readAsStringSync())) {
      {'dependencies': {'flutter': {'sdk': 'flutter'}}} => true,
      _ => false,
    };
  } catch (_) {
    return false;
  }
}

Future<void> runPubGet([Directory? projectDir]) async {
  final dir = projectDir ?? Directory.current;

  if (!isFlutterProject(dir)) {
    print('\n🚀 Running dart pub get...');
    await runCommand(['pub', 'get'], executable: 'dart', workingDirectory: dir.path);
    return;
  }

  print('\n🚀 Running flutter clean...');
  final cleanExitCode = await runCommand(['clean'], workingDirectory: dir.path);

  if (cleanExitCode == 0) {
    print('\n🚀 Running flutter pub get...');
    await runCommand(['pub', 'get'], workingDirectory: dir.path);
  }
}

Future<int> runCommand(
  List<String> args, {
  String executable = 'flutter',
  String? workingDirectory,
}) async {
  print('Running command: $executable ${args.join(' ')}');

  try {
    final process = await Process.start(
      executable,
      args,
      workingDirectory: workingDirectory,
      runInShell: Platform.isWindows,
    );
    process.stdout.transform(utf8.decoder).listen(stdout.write);
    process.stderr.transform(utf8.decoder).listen(stderr.write);
    final exitCode = await process.exitCode;

    if (exitCode != 0) {
      stderr.writeln('Command failed with exit code: $exitCode');
    } else {
      print('');
    }
    return exitCode;
  } catch (e) {
    stderr.writeln('Failed to run command: $executable ${args.join(' ')}');
    stderr.writeln('Error: $e');
    return -1;
  }
}

/// Extracts the current Android package name from build.gradle or build.gradle.kts
Future<String?> getOldPackageName(Directory projectDir) async {
  final gradleFile = File('${projectDir.path}/android/app/build.gradle');
  final gradleKtsFile = File('${projectDir.path}/android/app/build.gradle.kts');

  File? targetFile;
  if (gradleFile.existsSync()) targetFile = gradleFile;
  if (gradleKtsFile.existsSync()) targetFile = gradleKtsFile;

  if (targetFile == null) return null;

  final content = await targetFile.readAsString();

  // Try to find applicationId or namespace
  // Groovy uses `applicationId "com.example"`
  // Kotlin uses `applicationId = "com.example"`
  final appIdRegex = RegExp(r'applicationId\s*=?\s*["'']([^"'']+)["'']');
  final namespaceRegex = RegExp(r'namespace\s*=?\s*["'']([^"'']+)["'']');

  final appIdMatch = appIdRegex.firstMatch(content);
  if (appIdMatch != null) return appIdMatch.group(1);

  final namespaceMatch = namespaceRegex.firstMatch(content);
  if (namespaceMatch != null) return namespaceMatch.group(1);

  return null;
}

List<File> _filesIn(Directory projectDir, String folder, List<String> extensions) {
  final dir = Directory(p.join(projectDir.path, folder));
  if (!dir.existsSync()) return [];
  return dir
      .listSync()
      .whereType<File>()
      .where((file) => extensions.any(file.path.endsWith))
      .toList();
}

List<File> _gradleFiles(Directory projectDir) =>
    _filesIn(projectDir, 'android/app', ['.gradle', '.gradle.kts']);

List<File> _xcconfigFiles(Directory projectDir) =>
    _filesIn(projectDir, 'ios/Flutter', ['.xcconfig']);

String _replacePackageId(String content, String oldId, String newId) {
  // A trailing `.` is allowed so `com.old.app.MainActivity` still matches,
  // while `com.old.app2` does not.
  final pattern = RegExp('(?<![A-Za-z0-9_.])${RegExp.escape(oldId)}(?![A-Za-z0-9_])');
  return content.replaceAll(pattern, newId);
}

/// Updates the Android package name in all relevant files and renames the directory structure.
Future<void> updateAndroidPackageName(
  Directory projectDir,
  String oldPackageName,
  String newPackageName,
) async {
  // 1. Update every Gradle file in android/app, flavor files included
  for (final file in _gradleFiles(projectDir)) {
    final content = await file.readAsString();
    final updated = _replacePackageId(content, oldPackageName, newPackageName);
    await file.writeAsString(updated);
    print('✅ Updated: android/app/${p.basename(file.path)}');
  }

  // 2. Update AndroidManifest.xml
  final manifestFiles = [
    File('${projectDir.path}/android/app/src/main/AndroidManifest.xml'),
    File('${projectDir.path}/android/app/src/debug/AndroidManifest.xml'),
    File('${projectDir.path}/android/app/src/profile/AndroidManifest.xml'),
  ];

  for (final file in manifestFiles) {
    if (file.existsSync()) {
      final content = await file.readAsString();
      // Only replace if it contains the package name (sometimes it's in the manifest tag)
      if (content.contains(oldPackageName)) {
        final updated = _replacePackageId(content, oldPackageName, newPackageName);
        await file.writeAsString(updated);
        print('✅ Updated: android/app/src/.../${p.basename(file.path)}');
      }
    }
  }

  // 3. Update Kotlin/Java files and rename directories
  final sourceSets = ['main', 'debug', 'profile'];
  final languages = ['kotlin', 'java'];

  for (final sourceSet in sourceSets) {
    for (final lang in languages) {
      final sourceDir =
          Directory('${projectDir.path}/android/app/src/$sourceSet/$lang');
      if (sourceDir.existsSync()) {
        await _processSourceDirectory(
          sourceDir,
          oldPackageName,
          newPackageName,
        );
      }
    }
  }
}

Future<void> _processSourceDirectory(
  Directory sourceDir,
  String oldPackageName,
  String newPackageName,
) async {
  final oldPath = oldPackageName.replaceAll('.', '/');
  final newPath = newPackageName.replaceAll('.', '/');

  final files = sourceDir.listSync(recursive: true).whereType<File>().toList();

  for (final file in files) {
    if (file.path.endsWith('.kt') || file.path.endsWith('.java')) {
      final content = await file.readAsString();
      if (content.contains(oldPackageName)) {
        final updated = _replacePackageId(content, oldPackageName, newPackageName);
        await file.writeAsString(updated);
      }
    }
  }

  // Now rename the directory structure. Going through a temp folder keeps a
  // target that sits inside or above the old path from colliding with it.
  final oldPackageDir = Directory('${sourceDir.path}/$oldPath');
  if (oldPackageDir.existsSync()) {
    final newPackageDir = Directory('${sourceDir.path}/$newPath');
    final tempDir = Directory('${sourceDir.path}/.cpn_pkg_move');

    oldPackageDir.renameSync(tempDir.path);
    _deleteEmptyDirectories(oldPackageDir.parent);
    newPackageDir.parent.createSync(recursive: true);

    if (!newPackageDir.existsSync()) {
      tempDir.renameSync(newPackageDir.path);
    } else {
      final moves = {
        for (final entity in tempDir.listSync())
          entity: '${newPackageDir.path}/${p.basename(entity.path)}',
      };
      for (final target in moves.values) {
        if (FileSystemEntity.typeSync(target) != FileSystemEntityType.notFound) {
          oldPackageDir.parent.createSync(recursive: true);
          tempDir.renameSync(oldPackageDir.path);
          throw FileSystemException('Refusing to overwrite', target);
        }
      }
      moves.forEach((entity, target) => entity.renameSync(target));
      tempDir.deleteSync();
    }
  }
}

void _deleteEmptyDirectories(Directory dir) {
  if (!dir.existsSync()) return;

  final parent = dir.parent;
  if (dir.listSync().isEmpty) {
    dir.deleteSync();
    // Recursively check parent
    if (parent.path.contains('src') && parent.listSync().isEmpty) {
      _deleteEmptyDirectories(parent);
    }
  }
}

Map<String, String> renameFlavorNames(Iterable<String> names, String newName) {
  final words = {for (final name in names) name: name.split(' ')};
  if (words.isEmpty) return {};

  final shared = words.values.reduce((a, b) {
    var i = 0;
    while (i < a.length && i < b.length && a[i] == b[i]) {
      i++;
    }
    return a.sublist(0, i);
  }).length;

  // With no shared word, a guess could give two flavors the same name.
  return {
    for (final MapEntry(:key, :value) in words.entries)
      key: shared == 0 ? key : [newName, ...value.skip(shared)].join(' '),
  };
}

// Group 1 of [pattern] is everything before the name, group 2 is the name.
// All files are read first, so every flavor is renamed against the same set.
// Returns whether any file matched.
Future<bool> _renameFlavorValues(
  Directory projectDir,
  List<File> files,
  RegExp pattern,
  String appName,
) async {
  final contents = {for (final file in files) file: await file.readAsString()};
  final names = renameFlavorNames([
    for (final content in contents.values)
      for (final match in pattern.allMatches(content))
        if (match[2] case final name?
            when name.isNotEmpty && !name.startsWith('@') && !name.contains(r'$'))
          name,
  ], appName);

  for (final MapEntry(key: file, value: content) in contents.entries) {
    final updated = content.replaceAllMapped(
      pattern,
      (match) => '${match[1] ?? ''}${names[match[2]] ?? match[2] ?? ''}',
    );
    if (updated == content) continue;
    await file.writeAsString(updated);
    print('✅ Updated: ${p.relative(file.path, from: projectDir.path)}');
  }
  return contents.values.any(pattern.hasMatch);
}

/// Updates the Android app display name in AndroidManifest.xml
Future<void> updateAndroidAppName(Directory projectDir, String appName) async {
  final manifestFile =
      File('${projectDir.path}/android/app/src/main/AndroidManifest.xml');
  String? labelReference;
  if (manifestFile.existsSync()) {
    final content = await manifestFile.readAsString();
    final labelRegex = RegExp(r'android:label="([^"]+)"');
    final updated = content.replaceFirstMapped(labelRegex, (match) {
      final label = match[1] ?? '';
      if (label.startsWith('@')) {
        labelReference = label;
      } else if (!label.contains(r'$')) {
        return 'android:label="$appName"';
      }
      return match[0] ?? '';
    });
    if (updated != content) {
      await manifestFile.writeAsString(updated);
      print('✅ Updated app name in AndroidManifest.xml');
    }
  }

  // The closing quote is a lookahead, so it must match the opening one and stays put.
  final hasFlavorName = await _renameFlavorValues(
    projectDir,
    _gradleFiles(projectDir),
    RegExp(
      r'''((?:^|[{;])(?<!//.*)[ \t]*resValue\s*\(?\s*(?:type\s*=\s*)?["']string["']\s*,\s*(?:name\s*=\s*)?["']app_name["']\s*,\s*(?:value\s*=\s*)?["'])'''
      r'''((?<=")[^"\r\n]*(?=")|(?<=')[^'\r\n]*(?='))''',
      multiLine: true,
    ),
    appName,
  );
  if (labelReference != null && !hasFlavorName) {
    print('⚠️  android:label points to $labelReference, update it in res/values/strings.xml.');
  }
}

String rewriteBundleIds(String pbxproj, String newBase) {
  final pattern = RegExp(r'PRODUCT_BUNDLE_IDENTIFIER\s*=\s*("?)([^";]+)\1;');
  final ids = {
    for (final match in pattern.allMatches(pbxproj))
      if (match[2] case final id? when !id.contains(r'$')) id,
  };
  // Flavor, extension and test ids extend their app's id, so an id that
  // extends no other one is a base.
  final bases = ids.where((id) => !ids.any((b) => id.startsWith('$b.')));

  return pbxproj.replaceAllMapped(pattern, (match) {
    final unchanged = match[0] ?? '';
    final id = match[2] ?? '';
    if (!ids.contains(id)) return unchanged;
    final base = bases.firstWhere((b) => id == b || id.startsWith('$b.'));
    // A test target left on an old id is its own base and must stay distinct.
    final suffix = base.endsWith('.RunnerTests') ? '.RunnerTests' : '';
    final updated = '$newBase$suffix${id.substring(base.length)}';
    if (updated == id) return unchanged;
    return 'PRODUCT_BUNDLE_IDENTIFIER = ${match[1]}$updated${match[1]};';
  });
}

/// Updates the iOS bundle identifier in project.pbxproj
Future<void> updateIOSBundleId(Directory projectDir, String bundleId) async {
  final pbxprojFile =
      File('${projectDir.path}/ios/Runner.xcodeproj/project.pbxproj');
  if (pbxprojFile.existsSync()) {
    final content = await pbxprojFile.readAsString();
    final updated = rewriteBundleIds(content, bundleId);
    if (updated == content) return;
    await pbxprojFile.writeAsString(updated);
    print('✅ Updated: ios/Runner.xcodeproj/project.pbxproj');
  }
}

/// Updates the iOS app display name in Info.plist
Future<void> updateIOSAppName(Directory projectDir, String appName) async {
  final infoPlistFile = File('${projectDir.path}/ios/Runner/Info.plist');
  if (infoPlistFile.existsSync()) {
    final content = await infoPlistFile.readAsString();

    var updated = content;
    for (final key in ['CFBundleDisplayName', 'CFBundleName']) {
      updated = updated.replaceFirstMapped(
        RegExp('<key>$key</key>\\s*<string>[^<]+</string>'),
        (match) {
          final found = match[0] ?? '';
          return found.contains(r'$')
              ? found
              : '<key>$key</key>\n\t<string>$appName</string>';
        },
      );
    }

    if (updated != content) {
      await infoPlistFile.writeAsString(updated);
      print('✅ Updated: ios/Runner/Info.plist');
    }
  }

  await _renameFlavorValues(
    projectDir,
    _xcconfigFiles(projectDir),
    RegExp(r'^(BUNDLE_(?:DISPLAY_)?NAME[ \t]*=[ \t]*)([^\r\n]*)', multiLine: true),
    appName,
  );
}
