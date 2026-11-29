// Local headless test harness; delegates to the actual test_api LiveTest runner.
// ignore_for_file: implementation_imports, depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart'
    show
        AutomatedTestWidgetsFlutterBinding,
        autoUpdateGoldenFiles,
        goldenFileComparator,
        LocalFileComparator;

import 'package:test_api/src/backend/declarer.dart';
import 'package:test_api/src/backend/group.dart';
import 'package:test_api/src/backend/test.dart';
import 'package:test_api/src/backend/suite.dart';
import 'package:test_api/src/backend/suite_platform.dart';
import 'package:test_api/src/backend/runtime.dart';

import '../test/week09/view_models_test.dart' as models;
import '../test/week09/api_test.dart' as api;
import '../test/week09/screenshots_test.dart' as screens;

Future<void> main() async {
  final results = <Map<String, Object?>>[];
  bool allPassed = true;
  AutomatedTestWidgetsFlutterBinding.ensureInitialized();
  autoUpdateGoldenFiles = true;
  goldenFileComparator = LocalFileComparator(
    File('test/week09/screenshots_test.dart').absolute.uri,
  );
  try {
    final declarer = Declarer();
    declarer.declare(() {
      models.main();
      api.main();
      screens.main();
    });
    final suite = Suite(declarer.build(), SuitePlatform(Runtime.vm));
    Future<void> run(Test test, List<Group> groups, {bool count = true}) async {
      final live = test.load(suite, groups: groups);
      await live.run();
      final passed = live.state.result.isPassing;
      allPassed = allPassed && passed;
      stdout.writeln('${passed ? 'PASS' : 'FAIL'} ${test.name}');
      for (final e in live.errors) {
        stderr.writeln('$e');
      }
      if (count) results.add({'name': test.name, 'passed': passed});
      await live.close();
    }

    Future<void> group(Group g, List<Group> parents) async {
      final groups = [...parents, g];
      if (g.setUpAll != null) await run(g.setUpAll!, groups, count: false);
      for (final entry in g.entries) {
        if (entry is Group) {
          await group(entry, groups);
        } else if (entry is Test) {
          await run(entry, groups);
        }
      }
      if (g.tearDownAll != null) {
        await run(g.tearDownAll!, groups, count: false);
      }
    }

    await group(suite.group, []);
    final success = allPassed && results.every((r) => r['passed'] == true);
    final file = File('../Week09_Verification.json');
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'runner': 'test_api LiveTest in headless Flutter',
        'tests': results,
        'passed': success,
      }),
    );
    stdout.writeln('${results.length} tests, success=$success');
    exit(success ? 0 : 1);
  } catch (e, st) {
    stderr.writeln('$e\n$st');
    exit(1);
  }
}
