/// Conformance group: locale. Contract section 13.
///
/// `locale.accept-language` binds server runtimes only, and this is not one: a
/// device knows its languages without parsing a header.
library;

import 'dart:convert';

import 'package:localaze/localaze.dart';
import 'package:test/test.dart';

import '../fakes/fakes.dart';

/// One table of `locale-matching.json`, driven from the shared fixture so every
/// SDK asserts against the identical rows.
class _Table {
  _Table(Map<String, Object?> json)
      : supported = (json['supported']! as List).cast<String>(),
        fallback = json['fallback']! as String,
        map = (json['map'] as Map? ?? const {}).cast<String, String>(),
        reportedOnce = (json['reportedOnce'] as List? ?? const []).cast<String>(),
        rows = (json['rows']! as List).cast<Map<String, Object?>>();

  final List<String> supported;
  final String fallback;
  final Map<String, String> map;
  final List<String> reportedOnce;
  final List<Map<String, Object?>> rows;
}

List<String> _preferred(Map<String, Object?> row) =>
    (row['preferred']! as List).cast<String>();

String _because(Map<String, Object?> row) =>
    '${jsonEncode(row['preferred'])}: ${row['why']}';

void main() {
  final tables =
      jsonDecode(fixture('locale-matching.json')) as Map<String, Object?>;
  final matching = _Table(tables['matching']! as Map<String, Object?>);
  final aliases = _Table(tables['aliases']! as Map<String, Object?>);

  test('locale.matching', () {
    expect(matching.rows, isNotEmpty);
    for (final row in matching.rows) {
      expect(
        matchLocale(_preferred(row), matching.supported, matching.fallback),
        row['expect'],
        reason: _because(row),
      );
    }
  });

  test('locale.aliases', () {
    expect(aliases.rows, isNotEmpty);
    final match = createLocaleMatcher(aliases.supported, aliases.fallback,
        aliases: aliases.map);
    for (final row in aliases.rows) {
      expect(match(_preferred(row)), row['expect'], reason: _because(row));
    }
  });

  test('locale.alias-to-nothing-reported', () {
    final reported = Reported();
    final match = createLocaleMatcher(aliases.supported, aliases.fallback,
        aliases: aliases.map, onDiagnostic: reported.call);

    for (var i = 0; i < 5; i++) {
      expect(match(['KLINGON', 'ru']), 'ru');
    }

    // Once, when the matcher is made, not once per match.
    expect(reported.messages, hasLength(aliases.reportedOnce.length));
    for (final name in aliases.reportedOnce) {
      expect(reported.mentions(name), isTrue, reason: '$name is not reported');
    }
  });

  test('locale.never-throws', () {
    final supported = matching.supported;
    final fallback = matching.fallback;
    final odd = <List<String>>[
      [],
      [''],
      ['   '],
      ['ру'],
      ['🙂'],
      ['x' * 10000],
      ['-', '--', '_'],
    ];

    for (final preferred in odd) {
      expect(matchLocale(preferred, supported, fallback), fallback,
          reason: jsonEncode(preferred));
    }
    // Returns the next match, not only the fallback.
    expect(matchLocale(['x' * 10000, '🙂', 'ru'], supported, fallback), 'ru');

    void throwing(String message, Object? error) =>
        throw StateError('a broken diagnostic');

    // An alias to nothing reports through a callback that throws.
    expect(
        () => createLocaleMatcher(supported, fallback,
            aliases: const {'KLINGON': 'tlh'}, onDiagnostic: throwing),
        returnsNormally);
    expect(
        matchLocale(['KLINGON', 'ru'], supported, fallback,
            aliases: const {'KLINGON': 'tlh'}, onDiagnostic: throwing),
        'ru');
  });

  test('a list or map that fails as it is read is reported, not thrown', () {
    // Dart's types rule out a null tag, but not a `cast` over JSON that holds
    // something else, which only fails when an element is read. The JS SDK
    // passes over a tag that is not a string; this passes over one that cannot
    // be read, and says so.
    final reported = Reported();
    final preferred = <Object?>[null, 42, 'ru'].cast<String>();

    expect(
        matchLocale(preferred, matching.supported, matching.fallback,
            onDiagnostic: reported.call),
        'ru');
    expect(reported.messages, hasLength(2));

    final unreadable = <Object?>[null].cast<String>();
    expect(matchLocale(unreadable, matching.supported, matching.fallback),
        matching.fallback);
    expect(
        createLocaleMatcher(unreadable, 'az',
            onDiagnostic: reported.call)(const ['ru']),
        'az');
    expect(reported.mentions('supported languages could not be read'), isTrue);

    final badAliases = <Object?, Object?>{'AZE': 42}.cast<String, String>();
    expect(
        () => createLocaleMatcher(matching.supported, matching.fallback,
            aliases: badAliases, onDiagnostic: reported.call),
        returnsNormally);
    expect(reported.mentions('aliases could not be read'), isTrue);
  });

  test('aliases apply only to the whole value, and the result is spelled as '
      'the release spells it', () {
    final match = createLocaleMatcher(const ['AZ', 'pt-BR'], 'AZ',
        aliases: const {'portuguese': 'PT'});

    expect(match(const [' PORTUGUESE ']), 'pt-BR');
    expect(match(const ['portuguese-BR']), 'AZ');
    expect(match(const ['az_latn']), 'AZ');
  });

  test('a supported list changed after the matcher is made does not change it',
      () {
    final supported = ['az', 'ru'];
    final match = createLocaleMatcher(supported, 'az');
    supported.remove('ru');

    expect(match(const ['ru']), 'ru');
  });
}
