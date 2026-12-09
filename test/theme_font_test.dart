// Body, title and label text use Schibsted Grotesk, and display and headline text use
// Fraunces (design update Task 3, End state 4). The test reads the theme's text styles and
// checks the font family of each one in both palettes.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_craft/flutter_flow/flutter_flow_theme.dart';

import 'jp_screen_harness.dart';

// google_fonts names a family by its API file prefix and weight, for example
// `SchibstedGrotesk_regular` or `Fraunces_600`, so the test matches the prefix.
const _heading = 'Fraunces';
const _body = 'SchibstedGrotesk';

Map<String, TextStyle> _headingStyles(FlutterFlowTheme t) => {
      'displayLarge': t.displayLarge,
      'displayMedium': t.displayMedium,
      'displaySmall': t.displaySmall,
      'headlineLarge': t.headlineLarge,
      'headlineMedium': t.headlineMedium,
      'headlineSmall': t.headlineSmall,
    };

Map<String, TextStyle> _bodyStyles(FlutterFlowTheme t) => {
      'titleLarge': t.titleLarge,
      'titleMedium': t.titleMedium,
      'titleSmall': t.titleSmall,
      'labelLarge': t.labelLarge,
      'labelMedium': t.labelMedium,
      'labelSmall': t.labelSmall,
      'bodyLarge': t.bodyLarge,
      'bodyMedium': t.bodyMedium,
      'bodySmall': t.bodySmall,
    };

Map<String, String> _headingFamilies(FlutterFlowTheme t) => {
      'displayLarge': t.displayLargeFamily,
      'displayMedium': t.displayMediumFamily,
      'displaySmall': t.displaySmallFamily,
      'headlineLarge': t.headlineLargeFamily,
      'headlineMedium': t.headlineMediumFamily,
      'headlineSmall': t.headlineSmallFamily,
    };

Map<String, String> _bodyFamilies(FlutterFlowTheme t) => {
      'titleLarge': t.titleLargeFamily,
      'titleMedium': t.titleMediumFamily,
      'titleSmall': t.titleSmallFamily,
      'labelLarge': t.labelLargeFamily,
      'labelMedium': t.labelMediumFamily,
      'labelSmall': t.labelSmallFamily,
      'bodyLarge': t.bodyLargeFamily,
      'bodyMedium': t.bodyMediumFamily,
      'bodySmall': t.bodySmallFamily,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Reading a google_fonts style starts a font fetch. Hold it open so no fetch fails here.
  setUpAll(holdHttpRequests);

  final palettes = <String, FlutterFlowTheme>{
    'Daylight': LightModeTheme(),
    'Nightfall': DarkModeTheme(),
  };

  palettes.forEach((name, theme) {
    group('$name theme', () {
      test('display and headline text use Fraunces', () {
        _headingStyles(theme).forEach((role, style) {
          expect(style.fontFamily, startsWith(_heading), reason: role);
        });
        _headingFamilies(theme).forEach((role, family) {
          expect(family, 'Fraunces', reason: role);
        });
      });

      test('title, label and body text use Schibsted Grotesk', () {
        _bodyStyles(theme).forEach((role, style) {
          expect(style.fontFamily, startsWith(_body), reason: role);
        });
        _bodyFamilies(theme).forEach((role, family) {
          expect(family, 'Schibsted Grotesk', reason: role);
        });
      });

      test('the legacy body aliases follow the body font', () {
        // ignore: deprecated_member_use_from_same_package
        expect(theme.bodyText1.fontFamily, startsWith(_body));
        // ignore: deprecated_member_use_from_same_package
        expect(theme.subtitle1.fontFamily, startsWith(_body));
        // ignore: deprecated_member_use_from_same_package
        expect(theme.title1.fontFamily, startsWith(_heading));
      });
    });
  });
}
