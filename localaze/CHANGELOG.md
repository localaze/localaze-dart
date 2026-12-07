# Changelog

Versions follow `contract/RELEASING.md`: the Dart, Swift and Kotlin packages release together, at the same version.

## 0.4.0 — 2026-12-07

- `matchLocale` follows the contract's rule for choosing a locale (section 13): each preferred tag, most preferred first, is matched exactly, then by its language alone (`ru-RU` takes `ru`), then as another region of a language the release carries (`pt-PT` takes `pt-BR`), ignoring case, surrounding whitespace and `_` for `-`. The first tag to find a language wins; with none, the fallback. The result is spelled as the release spells it: `matchLocale(tags, Localaze.supportedLocales, Localaze.sourceLocale)`.
- Aliases map an app's own codes to languages, such as `{'AZE': 'az'}` for a value stored in a database: `matchLocale(tags, supported, fallback, aliases: aliases)`, or `createLocaleMatcher(supported, fallback, aliases: aliases, onDiagnostic: ...)` to check them once and match many times. An alias whose language the release does not carry is ignored and reported through `onDiagnostic`.
- Neither throws. A tag that is empty, malformed or thousands of characters long matches nothing, and a list or map that fails as it is read, such as a `cast<String>()` over values of another type, is reported through `onDiagnostic`.

## 0.3.0 — 2026-12-01

- An update downloads the version the policy accepted (`version=` is always sent) and is refused unless the catalog that arrives carries exactly that version.
- The cache belongs to one configuration: each entry is named `<namespace>-<language>`, the namespace a hash of the base URL and key, so a staging key's catalog never reaches a production build. **`LocalazeStorage.readCache` and `writeCache` now receive that entry name rather than the bare language**; a custom storage that stores under the name it is given needs no change. Entries written by 0.2.1 are not read, so the first launch after upgrading starts from the bundled catalog, and `LocalazeFileStorage` deletes the old file when it writes the new one.
- A cached catalog older than the bundled one (or the compiled-in copy, with no asset) is ignored, so an app upgrade's newer text wins.
- `baseUrl` must be `https`, except `http` to localhost, 127.0.0.1, ::1 or 10.0.2.2. Any other is reported when the runtime is built and no request is made; nothing throws. Trailing slashes on `baseUrl` are ignored.
- `LocalazeIoTransport` does not follow a redirect to another origin, refuses a response body over 5 MiB, and its timeout now covers reading the body.
- The generator reads the key from `LOCALAZE_KEY` when `--key` is not given, so it need not appear in the process list; `--key` wins when both are set.
- Generation fails, naming the value, when `sourceLanguage` or a manifest language does not match the platform's tag pattern `^[a-z]{2}(-[A-Za-z0-9]{2,8})*$`, or when `sourceLanguage` is not among the languages. Every catalog path is resolved and refused unless it is inside `--assets`. Plural resolver names keep only ASCII letters and digits.
- The generator's `--base-url` must be `https`, except to localhost, 127.0.0.1, ::1 or 10.0.2.2; the check runs before any request. A redirect to another origin is not followed, a response over 5 MiB is refused, and the 30-second timeout covers the body.
- Generated string literals escape U+200B–U+200F, U+202A–U+202E and U+2066–U+2069, and comments drop them. The fixture's golden output is unchanged; a project whose text contains such characters sees them escaped in its next diff.

## 0.2.1 — 2026-12-01

- The README is the package's page on pub.dev: what it is for, a recording of Localaze at work, install and a first use. No code changes.

## 0.2.0 — 2026-12-01

First public release. The first version is 0.2.0 on every platform, because `localaze` on pub.dev already has an unrelated 0.1.0.

- The runtime: fetches, caches and applies catalogs under an update policy and a names-and-types signature check, renders messages, and never throws. Pure Dart; `package:localaze/io.dart` adds the `dart:io` transport and storage.
- `dart run localaze:generate`: typed accessors and catalogs from a published release, per `contract/generator-contract.md`.
