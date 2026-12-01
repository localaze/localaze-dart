<p align="center"><a href="https://localaze.com"><img src="https://raw.githubusercontent.com/localaze/localaze-contract/main/assets/localaze.png" alt="Localaze" width="56" height="56"></a></p>

# localaze_flutter

Localaze for Flutter: typed translations from a `BuildContext`, locale switching without a restart, and a tree that rebuilds when a new catalog arrives over the air. Built on the pure Dart [`localaze`](https://pub.dev/packages/localaze) runtime.

[![pub.dev](https://img.shields.io/pub/v/localaze_flutter)](https://pub.dev/packages/localaze_flutter) [![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/localaze/localaze-dart/blob/main/LICENSE)

<p align="center"><img src="https://raw.githubusercontent.com/localaze/localaze-contract/main/assets/over-the-air.gif" alt="A wording fix in the Localaze web app reaches an installed app moments after it is released, with no new build" width="760"></p>

- **Your compiler checks translations.** Each key is a typed accessor; a plural cannot be called without its count, and generation fails while a translation is missing.
- **Fix a word without an app release.** Publish a release in Localaze and installed apps pick up the new wording over the air, checked against the signature the app was built with.
- **It never crashes your app.** A failed fetch or a bad payload leaves the text the app already has; a fresh install renders the bundled catalog.
- **Set up by your AI assistant.** Localaze is an MCP server: connect Claude Code, Claude, Cursor, VS Code or ChatGPT and ask it to localise your app.

## Install

```sh
flutter pub add localaze_flutter
```

Declare `assets/localaze/` under `flutter: assets:` in `pubspec.yaml`, then generate the typed accessors from a release, with an integration key from Localaze:

```sh
dart run localaze:generate --key "$LOCALAZE_KEY" --version 1.0.0
```

## Use

```dart
void main() {
  controller.load();
  runApp(LocalazeScope<Localaze>(controller: controller, child: const MaterialApp(home: Bag())));
}

class Bag extends StatelessWidget {
  const Bag({super.key});

  @override
  Widget build(BuildContext context) {
    final t = LocalazeScope.of<Localaze>(context);
    return Text(t.cartItems(count: 2));   // without count: does not compile
  }
}
```

The controller's setup is in the [repository README](https://github.com/localaze/localaze-dart#use), and a complete app in [`examples/flutter_app`](https://github.com/localaze/localaze-dart/tree/main/examples/flutter_app).

Everything else (generating, configuration, updates, errors) is in the [repository README](https://github.com/localaze/localaze-dart#readme).

[localaze.com](https://localaze.com) · [Guide](https://localaze.com/guide) · [REST API](https://localaze.com/docs/api) · MIT licensed
