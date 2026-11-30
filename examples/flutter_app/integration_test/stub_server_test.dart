/// The demo on a real device or simulator, against the contract's stub server.
///
/// `test/demo_test.dart` drives the same widget tree with a fake transport, so
/// it runs anywhere. This drives it over the real network, through the app's
/// own HttpTransport, on the platform's own engine: what it proves is that the
/// update path works where the app actually runs.
///
/// Needs the stub server, so it is not part of `flutter test`. Run it with
/// `tool/e2e.sh`, which starts the server and picks a device.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:localaze_demo/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> serve(String scenario) async {
    final response = await http.get(Uri.parse('$baseUrl/control/serve/$scenario'));
    if (response.statusCode != 200) {
      fail('The stub server at $baseUrl did not switch to $scenario: '
          'HTTP ${response.statusCode}. Run this through tool/e2e.sh.');
    }
  }

  /// Waits for real network round trips, which pumpAndSettle does not.
  Future<void> waitFor(WidgetTester tester, Finder finder,
      {Duration timeout = const Duration(seconds: 15)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) return;
    }
    fail('Timed out after $timeout waiting for $finder');
  }

  /// The list builds lazily, so the Rendered panel at the top is gone once
  /// the lower panels are on screen. Scroll back before reading it.
  Future<void> expectRendered(WidgetTester tester, String text) async {
    await tester.fling(find.byType(ListView), const Offset(0, 4000), 4000);
    await tester.pumpAndSettle();
    expect(find.text(text), findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      // Not built: from the top, scroll down until it is.
      await tester.fling(find.byType(ListView), const Offset(0, 4000), 4000);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(finder, 300,
          scrollable: find.byType(Scrollable).first);
    }
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pump();
  }

  /// Picks a scenario the way a person does, through the Server panel, then
  /// presses Check for update and waits for the outcome card.
  Future<void> offer(WidgetTester tester, String scenario, String outcome) async {
    await tap(tester, find.widgetWithText(ChoiceChip, scenario));
    // The chip's own request to the stub; the panel's caption follows it.
    await waitFor(tester, find.textContaining(_captions[scenario]!));
    await tap(tester, find.text('Check for update'));
    await waitFor(tester, find.text(outcome));
  }

  tearDown(() => serve('base'));

  testWidgets('updates over the air, and refuses what would break the build',
      (tester) async {
    await serve('base');
    await tester.pumpWidget(const DemoApp());
    await tester.pumpAndSettle();

    // Every update fixture is Russian; Azerbaijani always serves the base.
    await tap(tester, find.text('Русский'));
    await tester.pumpAndSettle();
    await expectRendered(tester, 'Выход'); // the bundled 1.0.0 wording

    // Nothing to take yet.
    await tap(tester, find.text('Check for update'));
    await waitFor(tester, find.text('Already up to date'));

    // A wording fix: accepted, applied immediately (the demo's setting), and
    // the screen changes without the locale changing.
    await offer(tester, 'patch', 'Applied');
    expect(find.text('v1.0.1'), findsOneWidget);
    await expectRendered(tester, 'Выйти');
    expect(find.text('Выход'), findsNothing);

    // A patch that retypes count. Policy accepts it; the signature refuses it,
    // and the wording stays the applied 1.0.1.
    await offer(tester, 'retyped', 'Refused by signature');
    expect(find.text('v1.0.1'), findsOneWidget);
    await expectRendered(tester, 'Выйти');

    // A major is refused under every policy.
    await offer(tester, 'major', 'Refused by policy');
    await expectRendered(tester, 'Выйти');

    // Offline: the fetch fails, nothing throws, and the screen still renders.
    await offer(tester, 'down', 'Failed');
    await expectRendered(tester, 'Выйти');

    // The plural rule compiled into localaze.g.dart, on the device's engine:
    // 11 is "many" in Russian despite ending in 1.
    await tap(tester, find.widgetWithText(ActionChip, '11'));
    await tester.pumpAndSettle();
    expect(find.textContaining('11 сообщений'), findsOneWidget);
  });
}

/// The first words of each scenario's caption in the Server panel.
const Map<String, String> _captions = <String, String>{
  'patch': '1.0.1',
  'retyped': '1.0.2',
  'major': '2.0.0',
  'down': 'Every request fails',
};
