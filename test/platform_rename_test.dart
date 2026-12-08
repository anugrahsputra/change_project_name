import 'dart:async';
import 'dart:io';
import 'package:change_project_name/change_project_name.dart';
import 'package:test/test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('rename_test_');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  group('CPN-011', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cpn_011_');
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    Future<void> touch(String root, String rel) async {
      final f = File(p.join(root, rel));
      await f.parent.create(recursive: true);
      await f.writeAsString('');
    }

    test(
      'CPN-011: findDartFiles skips excluded folders by whole name',
      () async {
        for (final rel in [
          'lib/rebuild/a.dart',
          'lib/b.dart',
          'build/c.dart',
          '.dart_tool/d.dart',
          '.cpn_backup_x/lib/e.dart',
          'example/build/f.dart',
        ]) {
          await touch(tempDir.path, rel);
        }
        final found = (await findDartFiles(
          tempDir,
        )).map((f) => p.relative(f.path, from: tempDir.path)).toSet();
        expect(found, {
          p.join('lib', 'rebuild', 'a.dart'),
          p.join('lib', 'b.dart'),
        });
      },
    );

    test(
      'CPN-011: findDartFiles works for a project inside a build folder',
      () async {
        final root = p.join(tempDir.path, 'build', 'app');
        await touch(root, 'lib/main.dart');
        expect(await findDartFiles(Directory(root)), hasLength(1));
      },
    );
  });

  group('CPN-012', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cpn_012_');
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    Future<void> pubspec(String text) =>
        File(p.join(tempDir.path, 'pubspec.yaml')).writeAsString(text);

    test('CPN-012: flutter sdk dependency means a Flutter project', () async {
      await pubspec('name: app\ndependencies:\n  flutter:\n    sdk: flutter\n');
      expect(isFlutterProject(tempDir), isTrue);
    });

    test(
      'CPN-012: pure Dart and dev-only flutter are not Flutter projects',
      () async {
        await pubspec('name: app\ndependencies:\n  path: ^1.9.0\n');
        expect(isFlutterProject(tempDir), isFalse);
        await pubspec(
          'name: app\ndev_dependencies:\n  flutter:\n    sdk: flutter\n',
        );
        expect(isFlutterProject(tempDir), isFalse);
      },
    );

    test(
      'CPN-012: missing or broken pubspec is not a Flutter project',
      () async {
        expect(isFlutterProject(tempDir), isFalse);
        await pubspec('name: [unclosed\n');
        expect(isFlutterProject(tempDir), isFalse);
      },
    );
  });

  group('Android renaming', () {
    String kotlinPath(String pkg) => p.join(
      tempDir.path,
      'android/app/src/main/kotlin',
      p.joinAll(pkg.split('.')),
    );

    test('CPN-014: flavor application ids keep their suffix', () async {
      final app = Directory(p.join(tempDir.path, 'android/app'))
        ..createSync(recursive: true);
      final flavors = File(p.join(app.path, 'flavorizr.gradle.kts'));
      await flavors.writeAsString(
        'applicationId = "com.old.app.latte"\napplicationId = "com.old.app"\n',
      );

      await updateAndroidPackageName(tempDir, 'com.old.app', 'com.new.app');

      expect(
        await flavors.readAsString(),
        'applicationId = "com.new.app.latte"\napplicationId = "com.new.app"\n',
      );
    });

    test('CPN-007: leaves ids that only share a prefix', () async {
      final src = Directory(
        p.join(tempDir.path, 'android/app/src/main/kotlin/com/old/app'),
      )..createSync(recursive: true);
      await File(
        p.join(src.path, 'MainActivity.kt'),
      ).writeAsString('package com.old.app\n\nimport com.old.app2.Helper\n');
      final gradle = File(p.join(tempDir.path, 'android/app/build.gradle'));
      await gradle.writeAsString(
        'applicationId "com.old.app"\n// com.old.app2\n',
      );
      final manifest = File(
        p.join(tempDir.path, 'android/app/src/main/AndroidManifest.xml'),
      );
      await manifest.writeAsString(
        '<activity android:name="com.old.app.MainActivity"/>\n',
      );

      await updateAndroidPackageName(tempDir, 'com.old.app', 'com.new.app');

      expect(
        await gradle.readAsString(),
        'applicationId "com.new.app"\n// com.old.app2\n',
      );
      expect(
        await manifest.readAsString(),
        contains('com.new.app.MainActivity'),
      );
      final kt = await File(
        p.join(
          tempDir.path,
          'android/app/src/main/kotlin/com/new/app/MainActivity.kt',
        ),
      ).readAsString();
      expect(kt, 'package com.new.app\n\nimport com.old.app2.Helper\n');
    });

    test('CPN-007: moves sources into a child package', () async {
      Directory(kotlinPath('com.old.app')).createSync(recursive: true);
      await File(
        p.join(kotlinPath('com.old.app'), 'MainActivity.kt'),
      ).writeAsString('package com.old.app\n');

      await updateAndroidPackageName(tempDir, 'com.old.app', 'com.old.app.dev');

      final moved = File(
        p.join(kotlinPath('com.old.app.dev'), 'MainActivity.kt'),
      );
      expect(await moved.readAsString(), 'package com.old.app.dev\n');
      expect(
        File(p.join(kotlinPath('com.old.app'), 'MainActivity.kt')).existsSync(),
        isFalse,
      );
      expect(
        Directory(
          p.join(tempDir.path, 'android/app/src/main/kotlin/.cpn_pkg_move'),
        ).existsSync(),
        isFalse,
      );
    });

    test('CPN-007: moves sources into a parent package', () async {
      Directory(kotlinPath('com.old.app.dev')).createSync(recursive: true);
      await File(
        p.join(kotlinPath('com.old.app.dev'), 'MainActivity.kt'),
      ).writeAsString('package com.old.app.dev\n');

      await updateAndroidPackageName(tempDir, 'com.old.app.dev', 'com.old.app');

      final moved = File(p.join(kotlinPath('com.old.app'), 'MainActivity.kt'));
      expect(await moved.readAsString(), 'package com.old.app\n');
      expect(Directory(kotlinPath('com.old.app.dev')).existsSync(), isFalse);
      expect(
        Directory(
          p.join(tempDir.path, 'android/app/src/main/kotlin/.cpn_pkg_move'),
        ).existsSync(),
        isFalse,
      );
    });

    test(
      'CPN-007: merges into a parent package that has other sources',
      () async {
        Directory(kotlinPath('com.old.app.dev')).createSync(recursive: true);
        final other = File(p.join(kotlinPath('com.old.app'), 'Other.kt'));
        await other.writeAsString('package com.old.app\n');
        await File(
          p.join(kotlinPath('com.old.app.dev'), 'MainActivity.kt'),
        ).writeAsString('package com.old.app.dev\n');

        await updateAndroidPackageName(
          tempDir,
          'com.old.app.dev',
          'com.old.app',
        );

        final moved = File(
          p.join(kotlinPath('com.old.app'), 'MainActivity.kt'),
        );
        expect(await moved.readAsString(), 'package com.old.app\n');
        expect(await other.readAsString(), 'package com.old.app\n');
        expect(
          Directory(
            p.join(tempDir.path, 'android/app/src/main/kotlin/.cpn_pkg_move'),
          ).existsSync(),
          isFalse,
        );
      },
    );

    test('CPN-007: refuses to overwrite a clashing source', () async {
      Directory(kotlinPath('com.old.app.dev')).createSync(recursive: true);
      final parent = File(p.join(kotlinPath('com.old.app'), 'MainActivity.kt'));
      await parent.writeAsString('parent');
      final dev = File(
        p.join(kotlinPath('com.old.app.dev'), 'MainActivity.kt'),
      );
      await dev.writeAsString('package com.old.app.dev\n');

      await expectLater(
        updateAndroidPackageName(tempDir, 'com.old.app.dev', 'com.old.app'),
        throwsA(isA<FileSystemException>()),
      );

      expect(await parent.readAsString(), 'parent');
      expect(dev.existsSync(), isTrue);
      expect(
        Directory(
          p.join(tempDir.path, 'android/app/src/main/kotlin/.cpn_pkg_move'),
        ).existsSync(),
        isFalse,
      );
    });

    test('CPN-007: same id leaves sources in place', () async {
      Directory(kotlinPath('com.old.app')).createSync(recursive: true);
      final source = File(p.join(kotlinPath('com.old.app'), 'MainActivity.kt'));
      await source.writeAsString('package com.old.app\n');

      await updateAndroidPackageName(tempDir, 'com.old.app', 'com.old.app');

      expect(await source.readAsString(), 'package com.old.app\n');
      expect(
        Directory(
          p.join(tempDir.path, 'android/app/src/main/kotlin/.cpn_pkg_move'),
        ).existsSync(),
        isFalse,
      );
    });

    test(
      'CPN-007: parent rename ignores the path down to the old folder',
      () async {
        final sub = Directory(p.join(kotlinPath('com.old.app.a.b'), 'a'))
          ..createSync(recursive: true);
        await File(p.join(sub.path, 'X.kt')).writeAsString('class X\n');

        await updateAndroidPackageName(
          tempDir,
          'com.old.app.a.b',
          'com.old.app',
        );

        final moved = File(p.join(kotlinPath('com.old.app'), 'a', 'X.kt'));
        expect(await moved.readAsString(), 'class X\n');
        expect(Directory(kotlinPath('com.old.app.a.b')).existsSync(), isFalse);
        expect(
          Directory(
            p.join(tempDir.path, 'android/app/src/main/kotlin/.cpn_pkg_move'),
          ).existsSync(),
          isFalse,
        );
      },
    );

    test('getOldPackageName from build.gradle', () async {
      final appDir = Directory(p.join(tempDir.path, 'android/app'))
        ..createSync(recursive: true);
      final gradleFile = File(p.join(appDir.path, 'build.gradle'));
      await gradleFile.writeAsString('''
android {
    defaultConfig {
        applicationId "com.old.package"
    }
}
''');

      final packageName = await getOldPackageName(tempDir);
      expect(packageName, equals('com.old.package'));
    });

    test('getOldPackageName from build.gradle.kts', () async {
      final appDir = Directory(p.join(tempDir.path, 'android/app'))
        ..createSync(recursive: true);
      final gradleFile = File(p.join(appDir.path, 'build.gradle.kts'));
      await gradleFile.writeAsString('''
android {
    namespace = "com.old.namespace"
    defaultConfig {
        applicationId = "com.old.package"
    }
}
''');

      final packageName = await getOldPackageName(tempDir);
      // It should prefer applicationId if both exist in our current regex implementation
      expect(packageName, equals('com.old.package'));
    });

    test('updateAndroidAppName', () async {
      final manifestDir = Directory(
        p.join(tempDir.path, 'android/app/src/main'),
      )..createSync(recursive: true);
      final manifestFile = File(
        p.join(manifestDir.path, 'AndroidManifest.xml'),
      );
      await manifestFile.writeAsString('''
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application
        android:label="Old Name">
    </application>
</manifest>
''');

      await updateAndroidAppName(tempDir, 'New Name');

      final content = await manifestFile.readAsString();
      expect(content, contains('android:label="New Name"'));
    });

    test('updateAndroidPackageName and directory structure', () async {
      // Setup directory structure
      final sourceDir = Directory(
        p.join(tempDir.path, 'android/app/src/main/kotlin/com/old/app'),
      )..createSync(recursive: true);
      final ktFile = File(p.join(sourceDir.path, 'MainActivity.kt'));
      await ktFile.writeAsString(
        'package com.old.app\n\nclass MainActivity {}',
      );

      final gradleFile = File(p.join(tempDir.path, 'android/app/build.gradle'))
        ..createSync(recursive: true);
      await gradleFile.writeAsString('applicationId "com.old.app"');

      // Execute rename
      await updateAndroidPackageName(tempDir, 'com.old.app', 'com.new.name');

      // Verify gradle file
      expect(
        await gradleFile.readAsString(),
        contains('applicationId "com.new.name"'),
      );

      // Verify directory structure
      final newSourceDir = Directory(
        p.join(tempDir.path, 'android/app/src/main/kotlin/com/new/name'),
      );
      expect(newSourceDir.existsSync(), isTrue);
      expect(sourceDir.existsSync(), isFalse);

      // Verify file content
      final newKtFile = File(p.join(newSourceDir.path, 'MainActivity.kt'));
      expect(newKtFile.existsSync(), isTrue);
      expect(await newKtFile.readAsString(), contains('package com.new.name'));
    });
  });

  group('iOS renaming', () {
    test('updateIOSBundleId', () async {
      final xcodeDir = Directory(p.join(tempDir.path, 'ios/Runner.xcodeproj'))
        ..createSync(recursive: true);
      final pbxprojFile = File(p.join(xcodeDir.path, 'project.pbxproj'));
      await pbxprojFile.writeAsString('''
PRODUCT_BUNDLE_IDENTIFIER = com.old.bundle;
PRODUCT_BUNDLE_IDENTIFIER = com.old.bundle;
''');

      await updateIOSBundleId(tempDir, 'com.new.bundle');

      final content = await pbxprojFile.readAsString();
      expect(content.contains('com.old.bundle'), isFalse);
      expect(content, contains('PRODUCT_BUNDLE_IDENTIFIER = com.new.bundle;'));
    });

    test('updateIOSBundleId preserves .RunnerTests suffix', () async {
      final xcodeDir = Directory(p.join(tempDir.path, 'ios/Runner.xcodeproj'))
        ..createSync(recursive: true);
      final pbxprojFile = File(p.join(xcodeDir.path, 'project.pbxproj'));
      await pbxprojFile.writeAsString('''
PRODUCT_BUNDLE_IDENTIFIER = com.old.bundle;
PRODUCT_BUNDLE_IDENTIFIER = com.old.bundle.RunnerTests;
''');

      await updateIOSBundleId(tempDir, 'com.new.bundle');

      final content = await pbxprojFile.readAsString();
      expect(content, contains('PRODUCT_BUNDLE_IDENTIFIER = com.new.bundle;'));
      expect(
        content,
        contains('PRODUCT_BUNDLE_IDENTIFIER = com.new.bundle.RunnerTests;'),
      );
    });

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

    test('CPN-008: orphan test id keeps .RunnerTests', () {
      expect(
        rewriteBundleIds(
          'PRODUCT_BUNDLE_IDENTIFIER = com.x.app;\n'
              'PRODUCT_BUNDLE_IDENTIFIER = com.x.RunnerTests;\n',
          'com.y.new',
        ),
        'PRODUCT_BUNDLE_IDENTIFIER = com.y.new;\n'
        'PRODUCT_BUNDLE_IDENTIFIER = com.y.new.RunnerTests;\n',
      );
    });

    test('CPN-008: unchanged id returns the same text', () {
      const input =
          'PRODUCT_BUNDLE_IDENTIFIER = com.x.app;\nPRODUCT_BUNDLE_IDENTIFIER = com.x.app.dev;\n';
      expect(rewriteBundleIds(input, 'com.x.app'), input);
    });

    test('updateIOSAppName', () async {
      final runnerDir = Directory(p.join(tempDir.path, 'ios/Runner'))
        ..createSync(recursive: true);
      final infoPlistFile = File(p.join(runnerDir.path, 'Info.plist'));
      await infoPlistFile.writeAsString('''
<dict>
	<key>CFBundleDisplayName</key>
	<string>Old Name</string>
	<key>CFBundleName</key>
	<string>old_name</string>
</dict>
''');

      await updateIOSAppName(tempDir, 'New Name');

      final content = await infoPlistFile.readAsString();
      expect(
        content,
        contains('<key>CFBundleDisplayName</key>\n\t<string>New Name</string>'),
      );
      expect(
        content,
        contains('<key>CFBundleName</key>\n\t<string>New Name</string>'),
      );
    });
  });

  group('CPN-014', () {
    test('CPN-014: flavor names keep their suffix', () {
      expect(
        renameFlavorNames([
          'Use Me',
          'Use Me Latte',
          'Use Me Macchiato',
        ], 'Brew'),
        {
          'Use Me': 'Brew',
          'Use Me Latte': 'Brew Latte',
          'Use Me Macchiato': 'Brew Macchiato',
        },
      );
      expect(renameFlavorNames(['Use Me Dev', 'Use Me Prod'], 'Brew'), {
        'Use Me Dev': 'Brew Dev',
        'Use Me Prod': 'Brew Prod',
      });
      expect(renameFlavorNames(['Use Me'], 'Brew'), {'Use Me': 'Brew'});
    });

    test('CPN-014: names with nothing in common stay', () {
      expect(renameFlavorNames(['Dev App', 'Prod App'], 'Brew'), {
        'Dev App': 'Dev App',
        'Prod App': 'Prod App',
      });
    });

    test('CPN-014: Android flavor app names, manifest reference kept', () async {
      final app = Directory(p.join(tempDir.path, 'android/app/src/main'))
        ..createSync(recursive: true);
      final manifest = File(p.join(app.path, 'AndroidManifest.xml'));
      await manifest.writeAsString(
        '<application android:label="@string/app_name">\n',
      );
      final flavors = File(
        p.join(tempDir.path, 'android/app/flavorizr.gradle.kts'),
      );
      await flavors.writeAsString(
        'resValue(type = "string", name = "app_name", value = "Use Me Latte")\n'
        'resValue(type = "string", name = "app_name", value = "Use Me")\n',
      );

      await updateAndroidAppName(tempDir, 'Brew');

      expect(
        await manifest.readAsString(),
        '<application android:label="@string/app_name">\n',
      );
      expect(
        await flavors.readAsString(),
        'resValue(type = "string", name = "app_name", value = "Brew Latte")\n'
        'resValue(type = "string", name = "app_name", value = "Brew")\n',
      );
    });

    test('CPN-014: iOS flavor xcconfig names, plist references kept', () async {
      final flutterDir = Directory(p.join(tempDir.path, 'ios/Flutter'))
        ..createSync(recursive: true);
      final latte = File(p.join(flutterDir.path, 'latteDebug.xcconfig'));
      await latte.writeAsString(
        '#include "Generated.xcconfig"\nASSET_PREFIX=latte\n'
        'BUNDLE_NAME=Use Me Latte\nBUNDLE_DISPLAY_NAME=Use Me Latte\n',
      );
      final espresso = File(
        p.join(flutterDir.path, 'espressoRelease.xcconfig'),
      );
      await espresso.writeAsString(
        'BUNDLE_NAME=Use Me\nBUNDLE_DISPLAY_NAME=Use Me\n',
      );
      final runner = Directory(p.join(tempDir.path, 'ios/Runner'))
        ..createSync(recursive: true);
      final plist = File(p.join(runner.path, 'Info.plist'));
      const plistText =
          '<key>CFBundleDisplayName</key>\n\t<string>\$(BUNDLE_DISPLAY_NAME)</string>\n'
          '<key>CFBundleName</key>\n\t<string>\$(BUNDLE_NAME)</string>\n';
      await plist.writeAsString(plistText);

      await updateIOSAppName(tempDir, 'Brew');

      expect(await plist.readAsString(), plistText);
      expect(
        await latte.readAsString(),
        '#include "Generated.xcconfig"\nASSET_PREFIX=latte\n'
        'BUNDLE_NAME=Brew Latte\nBUNDLE_DISPLAY_NAME=Brew Latte\n',
      );
      expect(
        await espresso.readAsString(),
        'BUNDLE_NAME=Brew\nBUNDLE_DISPLAY_NAME=Brew\n',
      );
    });

    test('CPN-014: empty and referenced xcconfig values stay', () async {
      final flutterDir = Directory(p.join(tempDir.path, 'ios/Flutter'))
        ..createSync(recursive: true);
      final config = File(p.join(flutterDir.path, 'devDebug.xcconfig'));
      await config.writeAsString(
        'BUNDLE_NAME=\nBUNDLE_DISPLAY_NAME=\$(PRODUCT_NAME)\nBUNDLE_NAME=Use Me\n',
      );

      await updateIOSAppName(tempDir, 'Brew');

      expect(
        await config.readAsString(),
        'BUNDLE_NAME=\nBUNDLE_DISPLAY_NAME=\$(PRODUCT_NAME)\nBUNDLE_NAME=Brew\n',
      );
    });

    Future<File> gradle(String name, String content) async {
      final file = File(p.join(tempDir.path, 'android/app', name));
      await file.parent.create(recursive: true);
      return file.writeAsString(content);
    }

    test('CPN-014: single quoted Groovy resValue', () async {
      final file = await gradle(
        'flavorizr.gradle',
        "    resValue 'string', 'app_name', 'Use Me Dev'\n"
            "    resValue 'string', 'app_name', 'Use Me Prod'\n",
      );

      await updateAndroidAppName(tempDir, 'Brew');

      expect(
        await file.readAsString(),
        "    resValue 'string', 'app_name', 'Brew Dev'\n"
        "    resValue 'string', 'app_name', 'Brew Prod'\n",
      );
    });

    test('CPN-014: commented resValue is ignored', () async {
      final file = await gradle(
        'build.gradle',
        '// resValue "string", "app_name", "Template App"\n'
            '    resValue "string", "app_name", "Use Me"\n'
            '    resValue "string", "app_name", "Use Me Latte"\n',
      );

      await updateAndroidAppName(tempDir, 'Brew');

      expect(
        await file.readAsString(),
        '// resValue "string", "app_name", "Template App"\n'
        '    resValue "string", "app_name", "Brew"\n'
        '    resValue "string", "app_name", "Brew Latte"\n',
      );
    });

    test(
      'CPN-014: resValue after { or ; on one line, comments ignored',
      () async {
        final file = await gradle(
          'build.gradle',
          '// old { resValue "string", "app_name", "Template App" }\n'
              'dev { resValue "string", "app_name", "Use Me Dev" }\n'
              'prod { versionCode 1; resValue "string", "app_name", "Use Me" }\n',
        );

        await updateAndroidAppName(tempDir, 'Brew');

        expect(
          await file.readAsString(),
          '// old { resValue "string", "app_name", "Template App" }\n'
          'dev { resValue "string", "app_name", "Brew Dev" }\n'
          'prod { versionCode 1; resValue "string", "app_name", "Brew" }\n',
        );
      },
    );

    test('CPN-014: manifest placeholder label stays', () async {
      final main = Directory(p.join(tempDir.path, 'android/app/src/main'))
        ..createSync(recursive: true);
      final manifest = File(p.join(main.path, 'AndroidManifest.xml'));
      await manifest.writeAsString(
        '<application android:label="\${appName}">\n',
      );

      await updateAndroidAppName(tempDir, 'Brew');

      expect(
        await manifest.readAsString(),
        '<application android:label="\${appName}">\n',
      );
    });

    test('CPN-014: Gradle variables stay', () async {
      final file = await gradle(
        'build.gradle',
        'resValue "string", "app_name", "\$baseName Dev"\n'
            'resValue "string", "app_name", "Use Me Latte"\n',
      );

      await updateAndroidAppName(tempDir, 'Brew');

      expect(
        await file.readAsString(),
        'resValue "string", "app_name", "\$baseName Dev"\n'
        'resValue "string", "app_name", "Brew"\n',
      );
    });

    test('CPN-014: braced xcconfig and plist variables stay', () async {
      final flutterDir = Directory(p.join(tempDir.path, 'ios/Flutter'))
        ..createSync(recursive: true);
      final config = File(p.join(flutterDir.path, 'latteDebug.xcconfig'));
      await config.writeAsString(
        'BUNDLE_NAME=\${PRODUCT_NAME}\nBUNDLE_DISPLAY_NAME=Use Me Latte\n',
      );
      final runner = Directory(p.join(tempDir.path, 'ios/Runner'))
        ..createSync(recursive: true);
      final plist = File(p.join(runner.path, 'Info.plist'));
      const plistText =
          '<key>CFBundleName</key>\n\t<string>\${PRODUCT_NAME}</string>\n';
      await plist.writeAsString(plistText);

      await updateIOSAppName(tempDir, 'Brew');

      expect(await plist.readAsString(), plistText);
      expect(
        await config.readAsString(),
        'BUNDLE_NAME=\${PRODUCT_NAME}\nBUNDLE_DISPLAY_NAME=Brew\n',
      );
    });

    Future<List<String>> printedByAndroidRename() async {
      final lines = <String>[];
      await runZoned(
        () => updateAndroidAppName(tempDir, 'Brew'),
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => lines.add(line),
        ),
      );
      return lines;
    }

    test(
      'CPN-014: warns when the label reference has no flavor resValue',
      () async {
        final main = Directory(p.join(tempDir.path, 'android/app/src/main'))
          ..createSync(recursive: true);
        await File(
          p.join(main.path, 'AndroidManifest.xml'),
        ).writeAsString('<application android:label="@string/app_name">\n');
        const warning =
            '⚠️  android:label points to @string/app_name, '
            'update it in res/values/strings.xml.';

        expect(await printedByAndroidRename(), contains(warning));

        await gradle(
          'build.gradle',
          'resValue "string", "app_name", "Use Me"\n',
        );
        expect(await printedByAndroidRename(), isNot(contains(warning)));
      },
    );
  });

  group('Git integration', () {
    Future<void> initRepo() async {
      await Process.run('git', ['init'], workingDirectory: tempDir.path);

      // Configure git user for CI environments
      await Process.run('git', [
        'config',
        'user.email',
        'test@example.com',
      ], workingDirectory: tempDir.path);
      await Process.run('git', [
        'config',
        'user.name',
        'Tester',
      ], workingDirectory: tempDir.path);
    }

    test('isGitRepository identifies repo', () async {
      // 1. Not a repo
      expect(await isGitRepository(tempDir), isFalse);

      // 2. Is a repo (mock .git folder)
      Directory(p.join(tempDir.path, '.git')).createSync();
      expect(await isGitRepository(tempDir), isTrue);
    });

    test('createGitCommit', () async {
      await initRepo();

      final testFile = File(p.join(tempDir.path, 'test.txt'));
      await testFile.writeAsString('hello');

      final success = await createGitCommit(tempDir, 'test commit');
      expect(success, isTrue);

      final logResult = await Process.run('git', [
        'log',
        '-1',
        '--pretty=%s',
      ], workingDirectory: tempDir.path);
      expect(logResult.stdout.toString().trim(), equals('test commit'));
    });

    test('CPN-009: createGitCommit leaves backups unstaged', () async {
      await initRepo();
      await File(p.join(tempDir.path, 'a.txt')).writeAsString('a');
      final backup = Directory(
        p.join(tempDir.path, '.cpn_backup_2026-01-01T00-00-00'),
      )..createSync();
      await File(
        p.join(backup.path, 'pubspec.yaml'),
      ).writeAsString('name: x\n');

      expect(await createGitCommit(tempDir, 'rename'), isTrue);

      final tracked = await Process.run('git', [
        'ls-files',
      ], workingDirectory: tempDir.path);
      expect(tracked.stdout.toString().trim(), 'a.txt');
    });
  });
}
