/// The connection, update and cache rules of contract §6 and §7: https only,
/// no cross-origin redirect, a 5 MiB body cap, a timeout that covers the body,
/// the download pinned to the accepted version, and the cache namespace.
///
/// The transport cases run the default `dart:io` transport against real local
/// servers, because what they guard is what happens on the wire.
library;

import 'dart:convert';
import 'dart:io';

import 'package:localaze/io.dart';
import 'package:localaze/localaze.dart';
import 'package:localaze/src/connection.dart';
import 'package:test/test.dart';

import '../fakes/fakes.dart';
import '../fakes/fixture_project.dart';

/// A loopback server answering every request with [handle], recording each.
Future<(HttpServer, List<HttpRequest>)> _serve(
    void Function(HttpRequest request) handle) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final seen = <HttpRequest>[];
  server.listen((request) {
    seen.add(request);
    handle(request);
  });
  return (server, seen);
}

String _base(HttpServer server) => 'http://127.0.0.1:${server.port}';

/// The ru fixture with auth.sign_out reading [text], at [version].
String _signOutAs(String text, String version) {
  final catalog = jsonDecode(catalogFor('ru')) as Map<String, Object?>;
  catalog['version'] = version;
  final messages = catalog['messages']! as Map<String, Object?>;
  (messages['auth.sign_out']! as Map<String, Object?>)['variants'] = {
    '*': [
      {'text': text}
    ],
  };
  return jsonEncode(catalog);
}

void main() {
  final servers = <HttpServer>[];
  tearDown(() async {
    for (final server in servers) {
      await server.close(force: true);
    }
    servers.clear();
  });

  test('fetch.cross-origin-redirect-refused', () async {
    final (elsewhere, elsewhereSeen) = await _serve((request) {
      request.response.write('{"version":"9.9.9"}');
      request.response.close();
    });
    final (origin, _) = await _serve((request) {
      request.response
        ..statusCode = HttpStatus.found
        ..headers.set(HttpHeaders.locationHeader,
            '${_base(elsewhere)}/api/v1/read/version');
      request.response.close();
    });
    servers.addAll([elsewhere, origin]);

    final response = await LocalazeIoTransport()
        .get('${_base(origin)}/api/v1/read/version', {'X-Localaze-Key': 'k'});
    expect(response.status, 0);
    expect('${response.error}', contains('another origin'));
    expect(elsewhereSeen, isEmpty, reason: 'the other origin saw nothing');

    // Through the runtime: a failure, content kept, no throw.
    final runtime = runtimeFor('ru',
        config: LocalazeConfig(
          apiKey: 'k',
          baseUrl: _base(origin),
          transport: LocalazeIoTransport(),
        ));
    expect((await runtime.update()).outcome, LocalazeFetchOutcome.failed);
    expect(runtime.render('auth.sign_out'), 'Выход');
    expect(elsewhereSeen, isEmpty);
  });

  test('follows a redirect within the same origin', () async {
    final (server, seen) = await _serve((request) {
      if (request.uri.path == '/old') {
        request.response
          ..statusCode = HttpStatus.temporaryRedirect
          ..headers.set(HttpHeaders.locationHeader, '/new');
      } else {
        request.response.write('moved here');
      }
      request.response.close();
    });
    servers.add(server);

    final response =
        await LocalazeIoTransport().get('${_base(server)}/old', {});
    expect(response.status, 200);
    expect(response.body, 'moved here');
    expect(seen, hasLength(2));
  });

  test('fetch.body-capped', () async {
    final chunk = 'x' * (64 * 1024);
    final (streamed, _) = await _serve((request) async {
      // Chunked, with no Content-Length, so only reading finds the size.
      final response = request.response..bufferOutput = false;
      try {
        for (var sent = 0; sent <= maxBodyBytes; sent += chunk.length) {
          response.write(chunk);
          await response.flush();
        }
        await response.close();
      } catch (_) {
        // The client hung up, which is the point.
      }
    });
    final (declared, _) = await _serve((request) {
      request.response.contentLength = maxBodyBytes + 1;
      request.response.close().ignore();
    });
    servers.addAll([streamed, declared]);

    final response =
        await LocalazeIoTransport().get('${_base(streamed)}/x', {});
    expect(response.status, 0);
    expect('${response.error}', contains('$maxBodyBytes bytes'));
    expect((await LocalazeIoTransport().get('${_base(declared)}/x', {})).status,
        0);

    // Through the runtime: kept, nothing written, no throw.
    final storage = FakeStorage();
    final runtime = runtimeFor('ru',
        config: LocalazeConfig(
          apiKey: 'k',
          baseUrl: _base(streamed),
          applyImmediately: true,
          transport: LocalazeIoTransport(),
          storage: storage,
        ));
    expect((await runtime.update(pinnedVersion: '1.0.1')).outcome,
        LocalazeFetchOutcome.failed);
    expect(storage.writes, 0);
    expect(runtime.render('auth.sign_out'), 'Выход');
  });

  test('accepts a body of exactly the cap', () async {
    final (server, _) = await _serve((request) {
      request.response.write('y' * maxBodyBytes);
      request.response.close();
    });
    servers.add(server);
    final response = await LocalazeIoTransport().get('${_base(server)}/x', {});
    expect(response.status, 200);
    expect(response.body!.length, maxBodyBytes);
  });

  test('times out a body that trickles in after prompt headers', () async {
    final (server, _) = await _serve((request) {
      request.response
        ..bufferOutput = false
        ..write('{');
      request.response.flush();
      // Never finishes.
    });
    servers.add(server);
    final watch = Stopwatch()..start();
    final response =
        await LocalazeIoTransport(timeout: const Duration(milliseconds: 200))
            .get('${_base(server)}/x', {});
    expect(response.status, 0);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('config.https-required', () async {
    final transport = FakeTransport({});
    final reported = Reported();
    final runtime = runtimeFor('ru',
        config: LocalazeConfig(
          apiKey: 'k',
          baseUrl: 'http://example.com',
          transport: transport,
          onDiagnostic: reported.call,
        ));
    expect(reported.mentions('http://example.com'), isTrue);

    final status = await runtime.update();
    expect(status.outcome, LocalazeFetchOutcome.failed);
    expect(status.detail, contains('http://example.com'));
    expect((await runtime.update(pinnedVersion: '1.0.1')).outcome,
        LocalazeFetchOutcome.failed);
    expect(transport.urls, isEmpty, reason: 'no request at all');

    for (final local in [
      'http://localhost:8787',
      'http://127.0.0.1',
      'http://[::1]',
      'http://10.0.2.2:8787',
      'HTTP://LOCALHOST',
      'https://localaze.com',
    ]) {
      expect(baseUrlProblem(local), isNull, reason: local);
    }
    for (final refused in [
      'http://example.com',
      'http://10.0.2.3',
      'ftp://localhost',
      'not a url',
      'http://localhost.example.com',
    ]) {
      expect(baseUrlProblem(refused), isNotNull, reason: refused);
    }
  });

  test('fetch.catalog-version-must-match', () async {
    // The policy accepted 1.0.1; the endpoint served 1.1.0 anyway.
    final transport = FakeTransport({
      '/version': ok(versionBody('1.0.1')),
      '/translations': ok(fixture('updates/minor-1.1.0-ru.json')),
    });
    final storage = FakeStorage();
    final runtime = runtimeFor('ru',
        config: LocalazeConfig(
          apiKey: 'k',
          applyImmediately: true,
          transport: transport,
          storage: storage,
        ));

    final status = await runtime.update();
    expect(transport.urls[1], contains('version=1.0.1'));
    expect(status.outcome, LocalazeFetchOutcome.failed);
    expect(status.detail, allOf(contains('1.1.0'), contains('1.0.1')));
    expect(storage.writes, 0);
    expect(runtime.version, '1.0.0');

    // A catalog with no version of its own is refused the same way.
    final unversioned =
        jsonDecode(fixture('updates/patch-1.0.1-ru.json')) as Map;
    unversioned.remove('version');
    final second = runtimeFor('ru',
        config: LocalazeConfig(
          apiKey: 'k',
          transport: FakeTransport({
            '/version': ok(versionBody('1.0.1')),
            '/translations': ok(jsonEncode(unversioned)),
          }),
          storage: storage,
        ));
    expect((await second.update()).outcome, LocalazeFetchOutcome.failed);
    expect(storage.writes, 0);
  });

  test('resolution.cache-namespaced', () async {
    final directory = Directory.systemTemp.createTempSync('localaze-cache-');
    addTearDown(() => directory.deleteSync(recursive: true));
    // A file an SDK before the namespace wrote, under the bare language.
    File('${directory.path}/ru.json')
        .writeAsStringSync(_signOutAs('legacy', '1.0.3'));
    final storage = LocalazeFileStorage(
        assetDirectory: '${directory.path}/none',
        cacheDirectory: directory.path);

    final production = runtimeFor('ru',
        config: LocalazeConfig(
          apiKey: 'demo-key',
          baseUrl: 'https://localaze.com/',
          storage: storage,
          transport: FakeTransport({
            '/version': ok(versionBody('1.0.1')),
            '/translations': ok(fixture('updates/patch-1.0.1-ru.json')),
          }),
        ));
    await production.load();
    expect(production.render('auth.sign_out'), 'Выход',
        reason: 'the bare-language file is never read');
    expect((await production.update()).outcome, LocalazeFetchOutcome.applied);
    expect(directory.listSync().map((e) => e.uri.pathSegments.last).toList(),
        ['85935ec9ad72b055-ru.json']);

    final sameAgain = runtimeFor('ru',
        config: LocalazeConfig(apiKey: 'demo-key', storage: storage));
    await sameAgain.load();
    expect(sameAgain.render('auth.sign_out'), 'Выйти');

    for (final config in [
      LocalazeConfig(apiKey: 'staging-key', storage: storage),
      LocalazeConfig(
          apiKey: 'demo-key',
          baseUrl: 'https://self-hosted.example.com',
          storage: storage),
    ]) {
      final other = runtimeFor('ru', config: config);
      await other.load();
      expect(other.render('auth.sign_out'), 'Выход');
      expect(other.version, '1.0.0');
    }
  });

  test('resolution.bundled-newer-than-cache', () async {
    final reported = Reported();
    final runtime = runtimeFor('ru',
        compiledIn: _signOutAs('compiled-in', '1.0.0'),
        config: LocalazeConfig(
          apiKey: 'k',
          storage: FakeStorage(
              asset: _signOutAs('bundled', '1.1.0'),
              cache: _signOutAs('cached', '1.0.1')),
          onDiagnostic: reported.call,
        ));
    await runtime.load();
    expect(runtime.render('auth.sign_out'), 'bundled');
    expect(runtime.version, '1.1.0');
    expect(reported.mentions('1.0.1'), isTrue);

    // With no bundled asset, the compiled-in copy is what the build shipped.
    final noAsset = runtimeFor('ru',
        compiledIn: _signOutAs('compiled-in', '1.2.0'),
        config: LocalazeConfig(
            apiKey: 'k',
            storage: FakeStorage(cache: _signOutAs('cached', '1.0.1'))));
    await noAsset.load();
    expect(noAsset.render('auth.sign_out'), 'compiled-in');

    // An equal or newer cache still wins.
    final equal = runtimeFor('ru',
        config: LocalazeConfig(
            apiKey: 'k',
            storage: FakeStorage(
                asset: _signOutAs('bundled', '1.1.0'),
                cache: _signOutAs('cached', '1.1.0'))));
    await equal.load();
    expect(equal.render('auth.sign_out'), 'cached');
  });

  test('hashes the cache namespace the same way on every platform', () {
    expect(sha256Hex(utf8.encode('')),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    expect(sha256Hex(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    expect(sha256Hex(utf8.encode('a' * 1000)),
        '41edece42d63e8d9bf515a9ba6932e1c20cbc9f5a5d134645adb5db1b9737ea3');
    expect(sha256Hex(utf8.encode('Выход 😀')),
        '7a994cbf060f7b937fc0a1823b5b21890515518e7304ae1bcca79e0639cbf3a0');
    expect(
        cacheNamespace('https://localaze.com', 'demo-key'), '85935ec9ad72b055');
    expect(cacheNamespace('https://localaze.com//', 'demo-key'),
        '85935ec9ad72b055');
  });
}
