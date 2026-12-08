import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:change_project_name/change_project_name.dart';
import 'package:test/test.dart';

void main() {
  group('ProjectConfig', () {
    test('CPN-004: Parse from JSON', () {
      final json = {
        "name": "new_name",
        "app_name": "New App",
        "package_name": "com.example.new",
        "custom_replacements": {"Old": "New"},
        "options": {"backup": false, "commit": true, "refresh": false},
      };

      final config = ProjectConfig.fromJson(json);

      expect(config.name, equals('new_name'));
      expect(config.appName, equals('New App'));
      expect(config.packageName, equals('com.example.new'));
      expect(config.customReplacements, equals({'Old': 'New'}));
      expect(config.backup, isFalse);
      expect(config.commit, isTrue);
      expect(config.refresh, isFalse);
    });

    test('CPN-004: Partial JSON', () {
      final json = {"name": "only_name"};

      final config = ProjectConfig.fromJson(json);

      expect(config.name, equals('only_name'));
      expect(config.appName, isNull);
      expect(config.customReplacements, isEmpty);
      expect(config.backup, isNull);
    });

    test('CPN-004: Generate template', () async {
      final tempDir = await Directory.systemTemp.createTemp('cpn_config_test_');
      final configPath = '${tempDir.path}/rename.json';
      await ProjectConfig.generateTemplate(configPath);

      final file = File(configPath);
      expect(await file.exists(), isTrue);

      final content = await file.readAsString();
      final json = jsonDecode(content);
      expect(json['name'], equals('new_project_name'));
      expect(json['options']['backup'], isTrue);

      await tempDir.delete(recursive: true);
    });
  });

  group('isValidPackageName', () {
    test('valid names', () {
      expect(isValidPackageName('myapp'), isTrue);
      expect(isValidPackageName('my_app'), isTrue);
      expect(isValidPackageName('my_app_v2'), isTrue);
      expect(isValidPackageName('a'), isTrue);
    });

    test('invalid names', () {
      expect(isValidPackageName('MyApp'), isFalse); // Uppercase
      expect(isValidPackageName('my-app'), isFalse); // Hyphen
      expect(isValidPackageName('1app'), isFalse); // Starts with number
      expect(
        isValidPackageName('_app'),
        isFalse,
      ); // Starts with underscore (Wait, is underscore allowed at start?)
      // The regex was r'^[a-z][a-z0-9_]*$'
      // So it must start with a letter.
    });

    test('names starting with underscore', () {
      // The regex `r'^[a-z][a-z0-9_]*$'` enforces starting with a lowercase letter.
      // Standard Dart package convention says "all lowercase, with underscores to separate words".
      // It generally implies starting with a letter.
      expect(isValidPackageName('_private'), isFalse);
    });
  });

  group('normalizeName', () {
    test('converts spaces to underscores', () {
      expect(normalizeName('my app'), equals('my_app'));
    });

    test('converts to lowercase', () {
      expect(normalizeName('MyApp'), equals('my_app'));
    });

    test('removes special characters', () {
      expect(normalizeName('my-app!'), equals('my_app'));
    });

    test('trims underscores from ends', () {
      expect(normalizeName('  _my_app_  '), equals('my_app'));
    });

    test('handles multiple separators', () {
      expect(normalizeName('my---app'), equals('my_app'));
      expect(normalizeName('my   app'), equals('my_app'));
    });
  });

  group('ProjectRenamer Integration', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cpn_test_');

      // Create a mock Flutter project
      await File(
        '${tempDir.path}/pubspec.yaml',
      ).writeAsString('name: old_name\nversion: 1.0.0\n');
      await Directory('${tempDir.path}/lib').create();
      await File('${tempDir.path}/lib/main.dart').writeAsString(
        'import "package:old_name/old_name.dart";\n// CustomReplaceTag\n',
      );
      await Directory('${tempDir.path}/android/app').create(recursive: true);
      await File(
        '${tempDir.path}/android/app/build.gradle',
      ).writeAsString('applicationId "com.example.old_name"\n');
      await Directory('${tempDir.path}/ios/Runner').create(recursive: true);
      await File('${tempDir.path}/ios/Runner/Info.plist').writeAsString(
        '<key>CFBundleDisplayName</key><string>Old Name</string>\n',
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('CPN-014: backup holds flavor Gradle and xcconfig files', () async {
      await Directory('${tempDir.path}/android/app').create(recursive: true);
      await File(
        '${tempDir.path}/android/app/flavorizr.gradle.kts',
      ).writeAsString('x');
      await Directory('${tempDir.path}/ios/Flutter').create(recursive: true);
      await File(
        '${tempDir.path}/ios/Flutter/latteDebug.xcconfig',
      ).writeAsString('x');

      final backupName = await createBackup(tempDir);

      expect(
        File(
          '${tempDir.path}/$backupName/android/app/flavorizr.gradle.kts',
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          '${tempDir.path}/$backupName/ios/Flutter/latteDebug.xcconfig',
        ).existsSync(),
        isTrue,
      );
    });

    test('CPN-003: Backup creation', () async {
      final renamer = ProjectRenamer(
        projectDir: tempDir,
        shouldBackup: true,
        shouldRefresh: false, // Don't run flutter commands
      );

      await renamer.rename('old_name', 'new_name');

      // Check if backup exists
      final backupDirs = tempDir.listSync().whereType<Directory>().where(
        (d) => d.path.contains('.cpn_backup_'),
      );
      expect(backupDirs.length, equals(1));

      final backupDir = backupDirs.first;
      expect(await File('${backupDir.path}/pubspec.yaml').exists(), isTrue);
      expect(await Directory('${backupDir.path}/lib').exists(), isTrue);
      expect(await File('${backupDir.path}/lib/main.dart').exists(), isTrue);

      final backupPubspec = await File(
        '${backupDir.path}/pubspec.yaml',
      ).readAsString();
      expect(backupPubspec, contains('name: old_name'));
    });

    test('CPN-003: Custom search and replace', () async {
      final renamer = ProjectRenamer(
        projectDir: tempDir,
        shouldBackup: false,
        shouldRefresh: false,
        customReplacements: {
          'CustomReplaceTag': 'ReplacedSuccess',
          'Old Name': 'New Display Name',
        },
      );

      await renamer.rename(
        'old_name',
        'new_name',
        newAppName: 'New Display Name',
      );

      // Check main.dart
      final mainContent = await File(
        '${tempDir.path}/lib/main.dart',
      ).readAsString();
      expect(mainContent, contains('ReplacedSuccess'));
      expect(mainContent, isNot(contains('CustomReplaceTag')));

      // Check Info.plist
      final infoPlist = await File(
        '${tempDir.path}/ios/Runner/Info.plist',
      ).readAsString();
      expect(infoPlist, contains('New Display Name'));
    });

    test('CPN-RESTORE: restoreBackup reverts changes', () async {
      final backupName = await createBackup(tempDir);

      // Simulate a botched rename.
      await File(
        '${tempDir.path}/pubspec.yaml',
      ).writeAsString('name: broken\n');
      await File('${tempDir.path}/lib/main.dart').writeAsString('corrupted');

      await restoreBackup(tempDir, backupName);

      expect(
        await File('${tempDir.path}/pubspec.yaml').readAsString(),
        contains('name: old_name'),
      );
      expect(
        await File('${tempDir.path}/lib/main.dart').readAsString(),
        contains('package:old_name'),
      );
    });

    test('CPN-010: restore reverts every file the rename touched', () async {
      await Directory('${tempDir.path}/test').create();
      final widgetTest = File('${tempDir.path}/test/widget_test.dart');
      await widgetTest.writeAsString("import 'package:old_name/main.dart';\n");
      final readme = File('${tempDir.path}/README.md');
      await readme.writeAsString('OldTag\n');
      final ktDir = Directory(
        '${tempDir.path}/android/app/src/main/kotlin/com/example/oldname',
      )..createSync(recursive: true);
      await File(
        '${ktDir.path}/MainActivity.kt',
      ).writeAsString('package com.example.oldname\n');
      await File(
        '${tempDir.path}/android/app/build.gradle',
      ).writeAsString('applicationId "com.example.oldname"\n');

      final before = {
        for (final f in [
          widgetTest,
          readme,
          File('${ktDir.path}/MainActivity.kt'),
        ])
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
        expect(
          await File(entry.key).readAsString(),
          entry.value,
          reason: entry.key,
        );
      }
      expect(
        Directory(
          '${tempDir.path}/android/app/src/main/kotlin/com/example/newname',
        ).existsSync(),
        isFalse,
      );
    });

    test('CPN-010: backup skips Pods and Gradle caches', () async {
      await Directory('${tempDir.path}/ios/Pods').create(recursive: true);
      await File('${tempDir.path}/ios/Pods/big.txt').writeAsString('x');
      await Directory(
        '${tempDir.path}/android/.gradle',
      ).create(recursive: true);
      await File(
        '${tempDir.path}/android/.gradle/cache.bin',
      ).writeAsString('x');

      final backupName = await createBackup(tempDir);

      expect(
        Directory('${tempDir.path}/$backupName/ios/Pods').existsSync(),
        isFalse,
      );
      expect(
        Directory('${tempDir.path}/$backupName/android/.gradle').existsSync(),
        isFalse,
      );
      expect(
        File('${tempDir.path}/$backupName/pubspec.yaml').existsSync(),
        isTrue,
      );
    });
  });

  group('meta', () {
    test('CPN-VERSION: packageVersion matches pubspec.yaml', () async {
      final pubspec = await File('pubspec.yaml').readAsString();
      final match = RegExp(
        r'^version:\s*(\S+)',
        multiLine: true,
      ).firstMatch(pubspec);
      expect(match?.group(1), equals(packageVersion));
    });

    test('defaultAppId strips underscores', () {
      expect(defaultAppId('my_cool_app'), equals('com.example.mycoolapp'));
      expect(defaultAppId('myapp'), equals('com.example.myapp'));
    });
  });

  group('CPN-006', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cpn_006_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('CPN-006: rewrites only exact package imports', () async {
      await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
      await Directory('${tempDir.path}/lib').create();
      await File('${tempDir.path}/lib/main.dart').writeAsString(
        "import 'package:app/a.dart';\n"
        'import "package:app/b.dart";\n'
        "import 'package:app_utils/c.dart';\n",
      );

      await ProjectRenamer(
        projectDir: tempDir,
        shouldBackup: false,
        shouldRefresh: false,
      ).rename('app', 'my_app');

      final main = await File('${tempDir.path}/lib/main.dart').readAsString();
      expect(main, contains("package:my_app/a.dart"));
      expect(main, contains('"package:my_app/b.dart"'));
      expect(main, contains("package:app_utils/c.dart"));
      expect(main, isNot(contains('package:my_app_utils')));
    });

    test('CPN-006: rewrites quoted pubspec name with CRLF', () async {
      await File(
        '${tempDir.path}/pubspec.yaml',
      ).writeAsString('name: "app"\r\nversion: 1.0.0\r\n');

      await ProjectRenamer(
        projectDir: tempDir,
        shouldBackup: false,
        shouldRefresh: false,
      ).rename('app', 'my_app');

      expect(
        await File('${tempDir.path}/pubspec.yaml').readAsString(),
        'name: "my_app"\r\nversion: 1.0.0\r\n',
      );
    });

    test('CPN-006: leaves comments and dependencies alone', () async {
      await File('${tempDir.path}/pubspec.yaml').writeAsString(
        '# old name: app\nname: app\ndependencies:\n  app_utils: ^1.0.0\n',
      );

      await ProjectRenamer(
        projectDir: tempDir,
        shouldBackup: false,
        shouldRefresh: false,
      ).rename('app', 'my_app');

      expect(
        await File('${tempDir.path}/pubspec.yaml').readAsString(),
        '# old name: app\nname: my_app\ndependencies:\n  app_utils: ^1.0.0\n',
      );
    });
  });

  group('CPN-008', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cpn_008_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'CPN-008: dry run says nothing about an unchanged bundle id',
      () async {
        await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
        await Directory(
          '${tempDir.path}/ios/Runner.xcodeproj',
        ).create(recursive: true);
        await File(
          '${tempDir.path}/ios/Runner.xcodeproj/project.pbxproj',
        ).writeAsString('PRODUCT_BUNDLE_IDENTIFIER = com.x.app;\n');

        final lines = <String>[];
        await runZoned(
          () => ProjectRenamer(
            projectDir: tempDir,
            isDryRun: true,
            shouldRefresh: false,
          ).rename('app', 'app', newPackageName: 'com.x.app'),
          zoneSpecification: ZoneSpecification(
            print: (_, _, _, line) => lines.add(line),
          ),
        );

        expect(lines.where((l) => l.contains('Bundle ID')), isEmpty);
      },
    );
  });

  group('CPN-009', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cpn_009_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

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
      final r = await Process.run('git', [
        'rev-list',
        '--count',
        'HEAD',
      ], workingDirectory: tempDir.path);
      return r.exitCode == 0 ? int.parse(r.stdout.toString().trim()) : 0;
    }

    test('CPN-009: skips commit when the tree was dirty', () async {
      await initRepo();
      await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
      await Process.run('git', ['add', '.'], workingDirectory: tempDir.path);
      await Process.run('git', [
        'commit',
        '-m',
        'init',
      ], workingDirectory: tempDir.path);
      await File('${tempDir.path}/notes.txt').writeAsString('wip');

      await ProjectRenamer(
        projectDir: tempDir,
        shouldBackup: false,
        shouldRefresh: false,
        shouldCommit: true,
      ).rename('app', 'my_app');

      expect(await commitCount(), 1);
    });

    test('CPN-009: an old backup does not block the commit', () async {
      await initRepo();
      await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
      await Process.run('git', ['add', '.'], workingDirectory: tempDir.path);
      await Process.run('git', [
        'commit',
        '-m',
        'init',
      ], workingDirectory: tempDir.path);
      final backup = Directory(
        '${tempDir.path}/.cpn_backup_2026-01-01T00-00-00',
      )..createSync();
      await File('${backup.path}/pubspec.yaml').writeAsString('name: app\n');

      await ProjectRenamer(
        projectDir: tempDir,
        shouldBackup: false,
        shouldRefresh: false,
        shouldCommit: true,
      ).rename('app', 'my_app');

      expect(await commitCount(), 2);
    });

    test('CPN-009: commits when the tree was clean', () async {
      await initRepo();
      await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
      await Process.run('git', ['add', '.'], workingDirectory: tempDir.path);
      await Process.run('git', [
        'commit',
        '-m',
        'init',
      ], workingDirectory: tempDir.path);

      await ProjectRenamer(
        projectDir: tempDir,
        shouldBackup: true,
        shouldRefresh: false,
        shouldCommit: true,
      ).rename('app', 'my_app');

      expect(await commitCount(), 2);
      final tracked = await Process.run('git', [
        'ls-files',
      ], workingDirectory: tempDir.path);
      expect(tracked.stdout.toString(), isNot(contains('.cpn_backup_')));
    });
  });

  group('CPN-012', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cpn_012_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'CPN-012: dry run names dart pub get for a pure Dart project',
      () async {
        await File('${tempDir.path}/pubspec.yaml').writeAsString('name: app\n');
        await Directory('${tempDir.path}/.dart_tool').create();
        await File(
          '${tempDir.path}/.dart_tool/package_config.json',
        ).writeAsString(
          '{"configVersion":2,"packages":[{"name":"app","rootUri":"../"}]}',
        );

        final lines = <String>[];
        await runZoned(
          () => ProjectRenamer(
            projectDir: tempDir,
            isDryRun: true,
          ).rename('app', 'new_app'),
          zoneSpecification: ZoneSpecification(
            print: (_, _, _, line) => lines.add(line),
          ),
        );

        expect(lines, contains('   → Would also run dart pub get'));
      },
    );
  });
}
