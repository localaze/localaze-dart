/// Choosing which of a release's languages to show.
///
/// A person arrives with languages they would accept, most preferred first: a
/// device's settings, a value an app stored for them. A release carries a fixed
/// set. Every Localaze SDK chooses between the two by the same rule, so one
/// person gets one language whichever platform asks.
///
/// See `contract/runtime-contract.md` section 13.
library;

import 'diagnostics.dart';

/// The first of [preferred] that the release carries, or [fallback].
///
/// [supported] is the release's languages in the manifest's order, which
/// generated code exposes as `Localaze.supportedLocales`. Each preferred tag,
/// most preferred first, is matched exactly, then by its language alone
/// (`ru-RU` takes `ru`), then as another region of a language the release
/// carries (`pt` and `pt-PT` take `pt-BR`). The first tag to find a language
/// wins, so a sibling of the first tag beats an exact match of the second.
/// Case, surrounding whitespace and `_` against `-` are ignored, and the result
/// is spelled as [supported] spells it.
///
/// [aliases] map an app's own values to languages, such as `{'AZE': 'az'}` for
/// a code a database stores. With aliases, prefer [createLocaleMatcher]: this
/// checks them, and reports any it cannot honour, on every call.
///
/// Never throws. A tag that matches nothing, however malformed, is passed over.
String matchLocale(
  List<String> preferred,
  List<String> supported,
  String fallback, {
  Map<String, String> aliases = const {},
  LocalazeDiagnostic? onDiagnostic,
}) =>
    createLocaleMatcher(supported, fallback,
        aliases: aliases, onDiagnostic: onDiagnostic)(preferred);

/// A matcher for one release's languages, for an app that matches often.
///
/// The returned function chooses exactly as [matchLocale] does. [aliases] are
/// checked here, once: an alias whose language matches nothing in [supported]
/// is ignored and reported through [onDiagnostic] when the matcher is created,
/// rather than on every match.
///
/// An alias is compared like a tag, normalised, and only as a whole value:
/// `AZE` matches `aze` and ` Aze `, never `aze-AZ`. The language it names still
/// goes through matching, so `{'Portuguese': 'pt'}` chooses `pt-BR` from a
/// release that carries only that.
///
/// Never throws, nor does the function it returns.
String Function(List<String> preferred) createLocaleMatcher(
  List<String> supported,
  String fallback, {
  Map<String, String> aliases = const {},
  LocalazeDiagnostic? onDiagnostic,
}) {
  final diagnostics = Diagnostics(onDiagnostic);
  try {
    return _LocaleMatcher(supported, fallback, aliases, diagnostics).match;
  } catch (error) {
    // Only a list or map that fails as it is read gets here: a `cast` over
    // values of another type, say. Every match then takes the fallback, which
    // is a language the app has, rather than the app taking the exception.
    diagnostics.report(
        'The supported languages could not be read, so every match chooses '
        '"$fallback"',
        error);
    return (_) => fallback;
  }
}

/// Surrounding whitespace ignored, `_` read as `-`, case ignored: `ru_RU`,
/// `ru-ru` and ` RU-RU ` are one tag.
String _normalise(String tag) => tag.trim().replaceAll('_', '-').toLowerCase();

/// The first subtag of a normalised tag: `az` for `az-latn-az`, `ru` for
/// `ru-ru.utf-8`.
String _languageOf(String normalised) {
  final dash = normalised.indexOf('-');
  return dash == -1 ? normalised : normalised.substring(0, dash);
}

class _LocaleMatcher {
  _LocaleMatcher(List<String> supported, this._fallback,
      Map<String, String> aliases, this._diagnostics) {
    // Copied, so a list the app changes later does not change the matcher.
    for (final tag in supported) {
      final normalised = _normalise(tag);
      _byTag[normalised] = tag;
      _byLanguage.add((_languageOf(normalised), tag));
    }
    _readAliases(aliases);
  }

  final String _fallback;
  final Diagnostics _diagnostics;

  /// Each supported language by its normalised tag, for steps 2 and 3.
  final Map<String, String> _byTag = <String, String>{};

  /// Each supported language with its language subtag, in supported order, for
  /// step 4.
  final List<(String, String)> _byLanguage = <(String, String)>[];

  /// Normalised alias to the language it names, holding only aliases whose
  /// language the release carries.
  final Map<String, String> _aliases = <String, String>{};

  void _readAliases(Map<String, String> aliases) {
    try {
      for (final name in aliases.keys) {
        final target = aliases[name];
        if (target != null && _find(target) != null) {
          _aliases[_normalise(name)] = target;
        } else {
          _diagnostics.report('The alias "$name" names "$target", which '
              'matches no language this release carries');
        }
      }
    } catch (error) {
      // A map that fails as it is read, such as a `cast` over JSON whose values
      // are not strings. The aliases read so far still apply.
      _diagnostics.report(
          'The aliases could not be read, so those after the last one read '
          'are ignored',
          error);
    }
  }

  /// Steps 2 to 4 of section 13 for one tag: exact, language, sibling.
  String? _find(String tag) {
    final normalised = _normalise(tag);
    final exact = _byTag[normalised];
    if (exact != null) return exact;

    final language = _languageOf(normalised);
    final base = _byTag[language];
    if (base != null) return base;

    for (final (candidate, spelling) in _byLanguage) {
      if (candidate == language) return spelling;
    }
    return null;
  }

  String match(List<String> preferred) {
    try {
      // By index, so one element that fails as it is read, in a `cast` over
      // values of another type, is passed over like any tag that matches
      // nothing, and the tags after it still count.
      for (var i = 0; i < preferred.length; i++) {
        final String tag;
        try {
          tag = preferred[i];
        } catch (error) {
          _diagnostics.report(
              'Preferred language ${i + 1} could not be read, so it was '
              'passed over',
              error);
          continue;
        }
        // Step 1: an alias replaces the whole value, never part of it.
        final match = _find(_aliases[_normalise(tag)] ?? tag);
        if (match != null) return match;
      }
    } catch (error) {
      _diagnostics.report(
          'The preferred languages could not be read, so "$_fallback" was '
          'chosen',
          error);
    }
    return _fallback;
  }
}
