<p align="center"><a href="https://localaze.com"><img src="https://raw.githubusercontent.com/localaze/localaze-contract/main/assets/localaze.png" alt="Localaze" width="56" height="56"></a></p>

# localaze

The Localaze runtime and generator for Dart: typed translations generated from a Localaze release and updated over the air. Pure Dart with no dependencies, so it runs in Flutter, on the web, in a CLI and on a server. Flutter apps add [`localaze_flutter`](https://pub.dev/packages/localaze_flutter).

[![pub.dev](https://img.shields.io/pub/v/localaze)](https://pub.dev/packages/localaze) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/localaze/localaze-dart/blob/main/LICENSE)

<p align="center"><img src="https://raw.githubusercontent.com/localaze/localaze-contract/main/assets/over-the-air.gif" alt="A wording fix in the Localaze web app reaches an installed app moments after it is released, with no new build" width="760"></p>

- **Your compiler checks translations.** Each key is a typed accessor; a plural cannot be called without its count, and generation fails while a translation is missing.
- **Fix a word without an app release.** Publish a release in Localaze and installed apps pick up the new wording over the air, checked against the signature the app was built with.
- **It never crashes your app.** A failed fetch or a bad payload leaves the text the app already has; a fresh install renders the bundled catalog.
- **Set up by your AI assistant.** Localaze is an MCP server: connect Claude Code, Claude, Cursor, VS Code or ChatGPT and ask it to localise your app.

## Install

```sh
dart pub add localaze
LOCALAZE_KEY=... dart run localaze:generate --version 1.0.0
```

## Use

```dart
t.inboxUnread(count: 11); // У вас 11 сообщений
t.inboxUnread();          // does not compile: a plural needs its count
```

A runnable example is in [`example/main.dart`](https://github.com/localaze/localaze-dart/blob/main/localaze/example/main.dart).

Everything else (generating, choosing a locale, configuration, updates, errors) is in the [repository README](https://github.com/localaze/localaze-dart#readme).

[localaze.com](https://localaze.com) · [Guide](https://localaze.com/guide) · [REST API](https://localaze.com/docs/api) · MIT licensed
