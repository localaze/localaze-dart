/// The default transport. The only network code in the package.
///
/// This file and `io_storage.dart` are the only ones permitted to import
/// `dart:io`, and neither is reachable from `package:localaze/localaze.dart`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import '../connection.dart';
import '../transport.dart';

/// Same-origin redirects followed before giving up.
const int _maxRedirects = 5;

/// It holds the connection rules of `contract/runtime-contract.md` §6: a
/// redirect to another origin is not followed, a body over 5 MiB is refused,
/// and [timeout] covers the whole request, the body included.
class LocalazeIoTransport implements LocalazeTransport {
  LocalazeIoTransport({this.timeout = const Duration(seconds: 10)});

  final Duration timeout;

  /// Returns a failed response rather than throwing, whatever goes wrong.
  ///
  /// A caller that has to wrap every call in a try/catch has an interface that
  /// lied to it, and this one promises not to throw.
  @override
  Future<LocalazeResponse> get(String url, Map<String, String> headers) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      // One deadline for connecting, the headers and the body, so a body that
      // trickles in is a timeout rather than a hang.
      return await _follow(client, Uri.parse(url), headers).timeout(timeout);
    } catch (error) {
      return LocalazeResponse.failed(error);
    } finally {
      client.close(force: true);
    }
  }

  Future<LocalazeResponse> _follow(
    HttpClient client,
    Uri url,
    Map<String, String> headers,
  ) async {
    var current = url;
    for (var hop = 0;; hop++) {
      final request = await client.getUrl(current);
      // Followed here, not by the client, so the key is never carried to
      // another origin.
      request.followRedirects = false;
      headers.forEach(request.headers.set);
      final response = await request.close();

      if (response.isRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain<void>();
        final next = location == null ? null : current.resolve(location);
        if (next == null || !sameOrigin(next, url)) {
          return LocalazeResponse.failed(StateError(
              '$current redirected to ${next == null ? 'nowhere' : '${next.scheme}://${next.authority}'}, '
              'another origin; not followed'));
        }
        if (hop >= _maxRedirects) {
          return LocalazeResponse.failed(
              StateError('$url redirected more than $_maxRedirects times'));
        }
        current = next;
        continue;
      }

      final etag = response.headers.value(HttpHeaders.etagHeader);

      // 304 carries no body, and reading one would hang until the timeout.
      if (response.statusCode == HttpStatus.notModified) {
        await response.drain<void>();
        return LocalazeResponse(status: response.statusCode, etag: etag);
      }

      final body = await _readCapped(response);
      if (body == null) {
        return LocalazeResponse.failed(StateError(
            'The response from $current is larger than $maxBodyBytes bytes'));
      }
      return LocalazeResponse(
        status: response.statusCode,
        body: body,
        etag: etag,
      );
    }
  }

  /// The body as text, or null once it crosses the cap. Read as a stream, so
  /// an oversized body is abandoned as soon as it crosses the cap.
  static Future<String?> _readCapped(HttpClientResponse response) async {
    // Refused unread; the client is closed by force afterwards either way.
    if (response.contentLength > maxBodyBytes) return null;
    final bytes = BytesBuilder(copy: false);
    final done = Completer<bool>();
    late final StreamSubscription<List<int>> subscription;
    subscription = response.listen(
      (chunk) {
        bytes.add(chunk);
        if (bytes.length > maxBodyBytes && !done.isCompleted) {
          done.complete(false);
          subscription.cancel();
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!done.isCompleted) done.completeError(error, stack);
      },
      onDone: () {
        if (!done.isCompleted) done.complete(true);
      },
      cancelOnError: true,
    );
    if (!await done.future) return null;
    // utf8 explicitly, not the system encoding: catalogs carry Cyrillic and
    // Azerbaijani, and a locale-dependent decoder would mangle both.
    return utf8.decode(bytes.takeBytes());
  }
}
