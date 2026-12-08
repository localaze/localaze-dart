<p align="center">
  <a href="https://localaze.com"><img src="https://raw.githubusercontent.com/localaze/localaze-contract/main/assets/localaze.png" alt="Localaze" width="72" height="72"></a>
</p>

<h1 align="center">Localaze for Dart and Flutter</h1>

Typed translations for Dart and Flutter apps, generated from a [Localaze](https://localaze.com) release and updated over the air.

[![CI](https://github.com/localaze/localaze-dart/actions/workflows/ci.yml/badge.svg)](https://github.com/localaze/localaze-dart/actions/workflows/ci.yml)
[![pub.dev](https://img.shields.io/pub/v/localaze_flutter?label=pub.dev)](https://pub.dev/packages/localaze_flutter)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Dart 3.5+](https://img.shields.io/badge/dart-3.5%2B-0175C2)
![Flutter 3.16+](https://img.shields.io/badge/flutter-3.16%2B-02569B)

<p align="center">
  <img src="https://raw.githubusercontent.com/localaze/localaze-contract/main/assets/flutter-app.gif" alt="A Flutter app built with Localaze 0.4.0, on the iOS simulator beside its code and a terminal. Release 1.0.1 rewords the checkout button, and the running app shows Order for pickup. Release 2.0.0 gives order.ready a third parameter, counter: the platform marks it major, and the app refuses it and keeps working. Pulling 2.0.0 makes the call site a compile error, the named parameter 'counter' is required, and once the argument is passed the app shows: Sam, your flat white is ready at counter 3" width="880">
</p>

<p align="center"><a href="https://localaze.com"><b>localaze.com</b></a> · <a href="https://localaze.com/guide">Guide</a> · <a href="https://localaze.com/docs/api">REST API</a> · <a href="https://github.com/localaze">All SDKs</a></p>

| Package | What it is |
|---|---|
| [`localaze`](localaze/) | The runtime and the generator. Pure Dart, no dependencies: runs in Flutter, on the web, in a CLI or on a server |
| [`localaze_flutter`](localaze_flutter/) | The Flutter binding: translations from a `BuildContext`, and a tree that rebuilds when the locale changes or a new catalog arrives |

## See it work

**Let your AI assistant set it up.** Localaze is an MCP server. Connect Claude Code, Claude, Cursor, VS Code or
ChatGPT with your own sign-in and ask it to localise your app: it creates the project and the keys, writes every
plural form each language needs, releases, and hands you a key for this SDK. Your link is in Localaze under
*Workspace → Connect your AI*.

```sh
claude mcp add --transport http localaze <your link>
```

<p align="center">
  <img src="https://raw.githubusercontent.com/localaze/localaze-contract/main/assets/ai-setup.gif" alt="An AI assistant connected over MCP creates a project, adds German and Spanish, creates six keys, translates and confirms them, and releases, while the Localaze web app fills up beside it" width="880">
</p>

**Fix a word in Localaze, and installed apps update.** Edit it, confirm it and release: apps take the new wording on their next check, with no store review and no rebuild. The recording shows the web app beside a page built with the web SDK; every SDK takes updates the same way.

<p align="center">
  <img src="https://raw.githubusercontent.com/localaze/localaze-contract/main/assets/over-the-air.gif" alt="A wording fix in the Localaze web app: edited, confirmed and released, and an installed app built with the SDK shows the new text moments later" width="880">
</p>

**Your compiler checks translations.** Generation fails while a translation is missing, and a mistake in a call
site is a compile error, not a blank screen. The recording shows TypeScript; Dart refuses the same mistakes.

<p align="center">
  <img src="https://raw.githubusercontent.com/localaze/localaze-contract/main/assets/type-safety.gif" alt="The generator refuses a release with two missing translations, then succeeds; calling a plural accessor without its count, and misspelling an accessor, are compile errors" width="880">
</p>

## Why

**A plural cannot be called without its count.** The generator turns every message into a typed accessor, so the compiler checks each call site:

<!-- snippet: localaze/example/main.dart#use -->
```dart
print(t.authSignOut); // Выход
print(t.authWelcome(name: 'Аян')); // Добро пожаловать, Аян
print(t.inboxUnread(count: 1)); // У вас 1 сообщение
print(t.inboxUnread(count: 11)); // У вас 11 сообщений
print(t.billingDue(when: DateTime.utc(2026, 3, 1)));

// Neither of these compiles:
// t.inboxUnread();                 a plural needs its count
// t.inboxUnread(count: 'eleven');  the count is a number
```

**A missing translation fails the build, not the screen.** Generation refuses a release in which any language lacks a message, and names every gap at once.

**Wording fixes reach users without an app release.** The app ships with every catalog compiled in, and fetches newer wording when you ask it to. A new catalog is applied only if every accessor the app was built with still fits it.

## Install

From pub.dev. A Flutter app needs only the binding, which brings the runtime with it:

```sh
flutter pub add localaze_flutter
```

A Dart-only app (a CLI, a server) adds the runtime alone: `dart pub add localaze`.

## Generate

From the app's root, with an integration key from the project's settings in Localaze:

```sh
LOCALAZE_KEY=... dart run localaze:generate --version 1.4.0
```

Keep the key in an environment variable or your CI's secrets, never in the repository. The generator reads `LOCALAZE_KEY`, which keeps it out of the process list; `--key` still works and wins when both are set. The command writes:

| Output | Default | Check it in? |
|---|---|---|
| `--out` | `lib/localaze.g.dart` | **Yes.** Typed accessors, plural rules and a compiled-in copy of every catalog. Deterministic, so regenerating unchanged content gives no diff |
| `--assets` | `assets/localaze/` | **Yes.** One `<language>.json` per language; declare the folder under `flutter: assets:` |

**Pin `--version`.** Without it the generator takes the environment's live release, and two builds of the same commit could differ. Regenerate when keys change; wording changes need no regeneration.

Generation exits non-zero, listing every problem, when a translation is missing, a catalog is from a different release, or a key cannot become a Dart name. `--allow-gaps` turns missing translations into warnings for early development. `--manifest manifest.json --catalogs catalogs/` generates offline from saved responses.

## Use

In Flutter, put a controller at the top of the tree:

<!-- snippet: examples/flutter_app/lib/readme.dart#flutter-setup -->
```dart
final controller = LocalazeController<Localaze>(
  initialLocale: 'az',
  supportedLocales: Localaze.supportedLocales,
  runtimeOf: (t) => t.runtime,
  create: (locale) => Localaze.forLocale(
    locale,
    LocalazeConfig(
      apiKey: localazeKey,
      transport: LocalazeIoTransport(),
      storage: const LocalazeFileStorage(), // reads assets/localaze/, caches updates
      onDiagnostic: (message, error) => debugPrint('localaze: $message'),
    ),
  ),
);

void main() {
  controller.load();
  runApp(
    LocalazeScope<Localaze>(
      controller: controller,
      child: const MaterialApp(home: Inbox()),
    ),
  );
}
```

and read the translations anywhere below it:

<!-- snippet: examples/flutter_app/lib/readme.dart#flutter-use -->
```dart
class Inbox extends StatelessWidget {
  const Inbox({super.key});

  @override
  Widget build(BuildContext context) {
    final t = LocalazeScope.of<Localaze>(context); // rebuilds on a new catalog or locale
    return Scaffold(
      appBar: AppBar(title: Text(t.inboxUnread(count: 3))),
      body: TextButton(
        onPressed: () => controller.setLocale('ru'), // no restart
        child: Text(t.authSignOut),
      ),
    );
  }
}
```

Without Flutter, create the translations directly:

<!-- snippet: localaze/example/main.dart#setup -->
```dart
final t = Localaze.forLocale(
  'ru',
  LocalazeConfig(
    apiKey: Platform.environment['LOCALAZE_KEY'] ?? '',
    transport: LocalazeIoTransport(),
    storage: const LocalazeFileStorage(cacheDirectory: '.localaze'),
    onDiagnostic: (message, error) => stderr.writeln('localaze: $message'),
  ),
);
await t.runtime.load(); // the cached catalog, if an earlier run saved one
```

### Choosing a locale

`initialLocale` and `setLocale` take a language the release carries. To choose one from the languages a person prefers, most preferred first, use `matchLocale`. Each tag is tried exactly, then by its language alone (`ru-RU` takes `ru`), then as another region of a language the release carries (`pt-PT` takes `pt-BR`); case, surrounding whitespace and `_` for `-` are ignored. With no match it returns the fallback, and it never throws. Every Localaze SDK follows the same rule, so one person gets one language on every platform. In Flutter, from the device's languages, once `WidgetsFlutterBinding.ensureInitialized()` has run:

<!-- snippet: examples/flutter_app/lib/readme.dart#flutter-locale -->
```dart
/// The first of the device's languages that the release carries.
String deviceLocale() => matchLocale(
      [
        for (final locale in WidgetsBinding.instance.platformDispatcher.locales)
          locale.toLanguageTag(),
      ],
      Localaze.supportedLocales,
      Localaze.sourceLocale,
    );
```

When a language comes from your own data spelt your own way, such as `AZE` in a database, give `matchLocale` aliases:

<!-- snippet: localaze/example/main.dart#locale -->
```dart
return matchLocale(
  [stored], // such as 'AZE', from your database
  Localaze.supportedLocales,
  Localaze.sourceLocale,
  aliases: {'AZE': 'az', 'RUS': 'ru'},
);
```

An alias matches a whole value, ignoring case and surrounding whitespace, and the language it names is then matched like any other tag. An alias whose language the release does not carry is ignored and reported through `onDiagnostic`. To match often, `createLocaleMatcher(supported, fallback, aliases: ..., onDiagnostic: ...)` checks the aliases once and returns the function that matches.

## Updates over the air

Fetching is explicit, so it never blocks a screen. Call it on launch, on resume, or on a timer:

<!-- snippet: examples/flutter_app/lib/readme.dart#flutter-update -->
```dart
Future<void> refreshTranslations() async {
  final status = await controller.update(); // never throws
  debugPrint('${status.outcome.name}, rendering ${controller.version}');
}
```

Or, without Flutter:

<!-- snippet: localaze/example/main.dart#update -->
```dart
final status = await t.runtime.update(); // never throws
if (status.isApplied) {
  print('now on ${t.runtime.version}');
} else {
  print('still on ${t.runtime.version}: ${status.outcome.name}');
}
```

- **Offline**, the app renders the newest catalog it has: a cached update, else the bundled asset, else the compiled-in copy. A first launch with no network still shows every message.
- **The update policy** decides which releases are taken: `none`, `patchOnly`, `minorAndPatch` (the default) or a version range. A **major** release is never applied, whatever the policy, because its messages no longer fit the accessors the app was built with.
- **The signature check** applies a catalog only if every key the app knows is present with the same parameter names and types. An incompatible catalog is refused whole; half an update would mean screens the compiler never checked.
- **Wording changes need no regeneration.** Adding, removing or retyping a key does, and that is a new version of the app.

## Errors

Nothing in these packages throws, returns a failed future, or crashes the app. A network failure, a malformed payload, an unreadable cache or a refused update each leaves the app on the text it already had. A translation outage is a stale screen, not a crash.

The cost is that a wrong API key looks exactly like a quiet network. **Pass `onDiagnostic` while integrating**: it is called with a message naming what failed and why, for every failure that was swallowed.

```text
localaze: /api/v1/read/version returned 401
localaze: The published version could not be read
```

## Configuration

Every option has a default except the key:

<!-- snippet: localaze/example/main.dart#config -->
```dart
return LocalazeConfig(
  apiKey: key, // carries the project and the environment
  baseUrl: 'https://localaze.com',
  policy: LocalazeUpdatePolicy.minorAndPatch,
  timeout: const Duration(seconds: 10),
  applyImmediately: false,
  dateFormatter: localazeIsoUtc,
  onDiagnostic: null,
  transport: null, // no network: LocalazeIoTransport() from io.dart
  storage: null, // updates last for the session: LocalazeFileStorage()
);
```

| Option | Default | What it does |
|---|---|---|
| `apiKey` | required | An integration key. It carries the project and the environment, so a staging build cannot read production |
| `baseUrl` | `https://localaze.com` | Your Localaze server, if you run your own. Must be `https`, except `http` to localhost, 127.0.0.1, ::1 or 10.0.2.2; any other is reported and nothing is fetched |
| `policy` | `minorAndPatch` | Which releases an update may apply |
| `timeout` | 10 seconds | Per request |
| `applyImmediately` | `false` | Apply a fetched catalog at once rather than on `applyPending()` or the next launch |
| `dateFormatter` | ISO-8601 UTC | How `DATETIME` parameters render |
| `onDiagnostic` | none | Called for every swallowed failure |
| `transport` | none | How to fetch. `LocalazeIoTransport()` from `package:localaze/io.dart`, or your own on the web |
| `storage` | none | Where to read bundled assets and cache updates. `LocalazeFileStorage()`; without it, updates last for the session |

The core never imports `dart:io`, which is why it runs on Flutter Web. `package:localaze/io.dart` holds the `dart:io` transport and storage for every other platform.

## Compatibility

| | |
|---|---|
| Dart | 3.5 or later |
| Flutter | 3.16 or later, for `localaze_flutter` |
| Platforms | Android, iOS, macOS, Windows, Linux, web |
| Localaze server | Any that serves `/api/v1/read/manifest` and `format=resolved` catalogs, which every release of Localaze does |

**One version across every SDK.** Dart, Swift, Kotlin, JavaScript and Java implement one [contract](https://github.com/localaze/localaze-contract) and are released together, so `0.4.0` behaves the same everywhere. Versions are semantic; a change to what the generator writes counts as API. See [`RELEASING.md`](https://github.com/localaze/localaze-contract/blob/main/RELEASING.md).

## Links

- **Other platforms:** [Swift](https://github.com/localaze/localaze-swift) · [Kotlin and Android](https://github.com/localaze/localaze-kotlin) · [JavaScript](https://github.com/localaze/localaze-js) · [Java and Spring Boot](https://github.com/localaze/localaze-java)
- **The contract** every SDK implements: [localaze-contract](https://github.com/localaze/localaze-contract)
- **Changelogs:** [`localaze`](localaze/CHANGELOG.md) · [`localaze_flutter`](localaze_flutter/CHANGELOG.md)
- **A working app:** [`examples/flutter_app`](examples/flutter_app/), against the [stub read API](https://github.com/localaze/localaze-contract/tree/main/stub-server)
- **Problems:** [open an issue](https://github.com/localaze/localaze-dart/issues). Security issues: see [`SECURITY.md`](SECURITY.md)
- **Contributing:** [`CONTRIBUTING.md`](CONTRIBUTING.md)

MIT licensed. See [`LICENSE`](LICENSE).
