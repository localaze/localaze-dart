# Changelog

Versions follow `contract/RELEASING.md`: the Dart, Swift and Kotlin packages release together, at the same version.

## 0.4.0 — 2026-12-07

- No changes of its own. Built on `localaze` 0.4.0, which adds `matchLocale` for choosing a locale (contract section 13).

## 0.3.0 — 2026-12-01

- No changes of its own. Built on `localaze` 0.2.2, whose updates are pinned to the accepted version, whose cache is namespaced per configuration, and which requires an `https` base URL.

## 0.2.1 — 2026-12-01

- The README is the package's page on pub.dev: what it is for, a recording of Localaze at work, install and a first use. No code changes.

## 0.2.0 — 2026-12-01

First public release. The first version is 0.2.0 on every platform, because `localaze` on pub.dev already has an unrelated 0.1.0.

- A `Localizations` delegate, `BuildContext` lookup, and a controller that rebuilds the tree on a locale change or an applied catalog, over `localaze` at the same version.
