# Changelog

Versions follow `contract/RELEASING.md`: the Dart, Swift and Kotlin packages release together, at the same version.

## Unreleased

- An update downloads the version the policy accepted (`version=` is always sent) and is refused unless the catalog that arrives carries exactly that version.
- The cache belongs to one configuration: each entry is named `<namespace>-<language>`, the namespace a hash of the base URL and key, so a staging key's catalog never reaches a production build. **`LocalazeStorage.readCache` and `writeCache` now receive that entry name rather than the bare language**; a custom storage that stores under the name it is given needs no change. Entries written by 0.2.1 are not read, so the first launch after upgrading starts from the bundled catalog, and `LocalazeFileStorage` deletes the old file when it writes the new one.
- A cached catalog older than the bundled one (or the compiled-in copy, with no asset) is ignored, so an app upgrade's newer text wins.
- `baseUrl` must be `https`, except `http` to localhost, 127.0.0.1, ::1 or 10.0.2.2. Any other is reported when the runtime is built and no request is made; nothing throws. Trailing slashes on `baseUrl` are ignored.
- `LocalazeIoTransport` does not follow a redirect to another origin, refuses a response body over 5 MiB, and its timeout now covers reading the body.

## 0.2.1 — 2026-12-01

- The README is the package's page on pub.dev: what it is for, a recording of Localaze at work, install and a first use. No code changes.

## 0.2.0 — 2026-12-01

First public release. The first version is 0.2.0 on every platform, because `localaze` on pub.dev already has an unrelated 0.1.0.

- The runtime: fetches, caches and applies catalogs under an update policy and a names-and-types signature check, renders messages, and never throws. Pure Dart; `package:localaze/io.dart` adds the `dart:io` transport and storage.
- `dart run localaze:generate`: typed accessors and catalogs from a published release, per `contract/generator-contract.md`.
