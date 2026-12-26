// Tests for `refuseProductionFirebase` in flutter_test_config.dart
// (docs/standards.md S10; docs/plans/2026-12-23-standards-enforcement.md,
// Task 5, End state 3).
//
// A fake Firebase core holds the apps, so no test reaches a real Firebase. Each test empties
// the fake's apps before it ends, so the config's own check after the test passes.

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'flutter_test_config.dart';

FirebaseOptions _options(String projectId) => FirebaseOptions(
    apiKey: 'k', appId: 'a', messagingSenderId: 's', projectId: projectId);

class _FakeApp extends FirebaseAppPlatform {
  _FakeApp(super.name, super.options);
}

class _FakeCore extends FirebasePlatform with MockPlatformInterfaceMixin {
  final held = <String, FirebaseAppPlatform>{};

  @override
  FirebaseAppPlatform app([String name = defaultFirebaseAppName]) =>
      held[name] ?? (throw StateError('no app $name'));

  @override
  List<FirebaseAppPlatform> get apps => held.values.toList();

  @override
  Future<FirebaseAppPlatform> initializeApp(
      {String? name, FirebaseOptions? options}) async {
    final n = name ?? defaultFirebaseAppName;
    return held[n] = _FakeApp(n, options!);
  }
}

void main() {
  final core = _FakeCore();

  setUpAll(() => FirebasePlatform.instance = core);

  test('an app on the live project makes the check throw', () async {
    try {
      await Firebase.initializeApp(
          name: 'live', options: _options(productionFirebaseProjectId));
      expect(refuseProductionFirebase, throwsStateError);
    } finally {
      core.held.clear();
    }
  });

  test('apps on other projects pass the check', () async {
    try {
      await Firebase.initializeApp(options: _options('demo-habitcrafts'));
      await Firebase.initializeApp(name: 'other', options: _options('p2'));
      expect(Firebase.apps, hasLength(2));
      expect(refuseProductionFirebase, returnsNormally);
    } finally {
      core.held.clear();
    }
  });

  test('no apps pass the check', () {
    expect(Firebase.apps, isEmpty);
    expect(refuseProductionFirebase, returnsNormally);
  });
}
