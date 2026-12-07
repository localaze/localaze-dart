/// Whether this suite still covers every case in `contract/conformance.json`.
///
/// Not every test here carries its case id in its name, so nothing can match
/// cases to tests one by one. Instead the cases that bind this runtime are
/// counted per group and compared with the counts this suite was last
/// reconciled with. A case added to the contract changes a count, and this
/// fails until the case is implemented here and the count updated. Without it,
/// contract section 13 arrived with four cases and CI stayed green.
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// Cases per group that bind this runtime, as of the last reconciliation.
///
/// Every case counted here has a test in `test/conformance/` or
/// `test/generator/`, named by its id or beginning with it.
const Map<String, int> reconciled = {
  'rendering': 3,
  'policy': 10,
  'signature': 6,
  'fetch': 9,
  'resolution': 7,
  'failure': 11,
  'config': 4,
  'purity': 4,
  'locale': 4,
  'generator': 21,
};

void main() {
  final contract = jsonDecode(
      File('${Directory.current.path}/../contract/conformance.json')
          .readAsStringSync()) as Map<String, Object?>;
  final cases = (contract['cases']! as List).cast<Map<String, Object?>>();

  test('every kind of case is one this suite knows whether it binds', () {
    // A case without "applies" binds every runtime; "device" binds runtimes for
    // one app on one device, which this is; "server" binds server runtimes
    // (contract section 14), which this is not. A new kind needs deciding
    // before it can be counted.
    final kinds = cases.map((c) => c['applies']).toSet();
    expect(kinds.difference({null, 'device', 'server'}), isEmpty);
  });

  test('the contract has the cases this suite was reconciled with', () {
    final counts = <String, int>{};
    for (final c in cases) {
      if (c['applies'] == 'server') continue;
      final group = c['group']! as String;
      counts[group] = (counts[group] ?? 0) + 1;
    }

    expect(counts, reconciled,
        reason: 'The contract has changed since this suite was last '
            'reconciled with it. For a case added, implement it here, with a '
            'test named by its id, then update the count in `reconciled`. For '
            'a case removed, remove its test, then update the count.');
  });
}
