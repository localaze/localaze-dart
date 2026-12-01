/// Which base URLs the SDK will talk to, and the cache namespace a
/// configuration owns.
///
/// See `contract/runtime-contract.md` §6 (the connection) and §7 (the cache
/// namespace). The generator applies the same base-URL rule.
library;

import 'dart:convert';

/// The largest response body the SDK reads: 5 MiB.
const int maxBodyBytes = 5 * 1024 * 1024;

/// Hosts that never leave the machine, so `http` to them sends the key nowhere.
/// `10.0.2.2` is how the Android emulator reaches its host. `Uri.host` drops
/// the brackets around `::1`.
const Set<String> _localHosts = <String>{
  'localhost',
  '127.0.0.1',
  '::1',
  '10.0.2.2',
};

/// [baseUrl] without trailing slashes, the form every request and the cache
/// namespace are built from.
String normaliseBaseUrl(String baseUrl) {
  var end = baseUrl.length;
  while (end > 0 && baseUrl.codeUnitAt(end - 1) == 0x2F) {
    end--;
  }
  return baseUrl.substring(0, end);
}

/// Why [baseUrl] is refused, or null when it may be used.
///
/// It must be `https`, except `http` to a local host. The key travels in a
/// header on every request, so a cleartext URL hands it to anyone on the path.
String? baseUrlProblem(String baseUrl) {
  final uri = Uri.tryParse(baseUrl);
  if (uri == null || !uri.hasScheme) return 'baseUrl "$baseUrl" is not a URL';
  if (uri.host.isEmpty) return 'baseUrl "$baseUrl" has no host';
  final scheme = uri.scheme.toLowerCase();
  if (scheme == 'https') return null;
  if (scheme == 'http' && _localHosts.contains(uri.host.toLowerCase())) {
    return null;
  }
  return 'baseUrl "$baseUrl" must use https '
      '(http is allowed only to localhost, 127.0.0.1, ::1 and 10.0.2.2)';
}

/// Whether [a] and [b] share scheme, host and port.
bool sameOrigin(Uri a, Uri b) =>
    a.scheme.toLowerCase() == b.scheme.toLowerCase() &&
    a.host.toLowerCase() == b.host.toLowerCase() &&
    a.port == b.port;

/// The first 16 lowercase hex characters of SHA-256(`baseUrl + "\n" +
/// apiKey`), with [baseUrl] normalised. A hash, so the key never appears in a
/// file name, and spelled the same on every platform.
String cacheNamespace(String baseUrl, String apiKey) =>
    sha256Hex(utf8.encode('${normaliseBaseUrl(baseUrl)}\n$apiKey'))
        .substring(0, 16);

/// The cache entry name for [language] under [namespace].
String cacheEntry(String namespace, String language) => '$namespace-$language';

/// `<16 hex>-<language>`, capturing the language: the form [cacheEntry]
/// writes, so a storage can find the entry an SDK before 0.2.2 left.
final RegExp namespacedEntry = RegExp(r'^[0-9a-f]{16}-(.+)$');

const List<int> _k = <int>[
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, //
  0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
  0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
  0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
  0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
  0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

int _rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;

/// The lowercase hexadecimal SHA-256 of [message].
///
/// Written out rather than imported: the package has no runtime dependencies
/// (`CLAUDE.md`), and only the cache namespace needs it. Integer arithmetic is
/// masked to 32 bits, so it gives the same answer on the web, where Dart
/// integers are JavaScript doubles, as on the VM.
String sha256Hex(List<int> message) {
  final bytes = <int>[...message, 0x80];
  while (bytes.length % 64 != 56) {
    bytes.add(0);
  }
  final bitLength = message.length * 8;
  final high = bitLength ~/ 0x100000000;
  final low = bitLength % 0x100000000;
  for (final word in <int>[high, low]) {
    bytes
      ..add((word >> 24) & 0xff)
      ..add((word >> 16) & 0xff)
      ..add((word >> 8) & 0xff)
      ..add(word & 0xff);
  }

  final h = <int>[
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, //
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ];
  final w = List<int>.filled(64, 0);
  for (var block = 0; block < bytes.length; block += 64) {
    for (var t = 0; t < 16; t++) {
      final at = block + t * 4;
      w[t] = (bytes[at] << 24) |
          (bytes[at + 1] << 16) |
          (bytes[at + 2] << 8) |
          bytes[at + 3];
    }
    for (var t = 16; t < 64; t++) {
      final s0 = _rotr(w[t - 15], 7) ^ _rotr(w[t - 15], 18) ^ (w[t - 15] >> 3);
      final s1 = _rotr(w[t - 2], 17) ^ _rotr(w[t - 2], 19) ^ (w[t - 2] >> 10);
      w[t] = (w[t - 16] + s0 + w[t - 7] + s1) & 0xffffffff;
    }
    var a = h[0], b = h[1], c = h[2], d = h[3];
    var e = h[4], f = h[5], g = h[6], hh = h[7];
    for (var t = 0; t < 64; t++) {
      final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final t1 = (hh + s1 + ch + _k[t] + w[t]) & 0xffffffff;
      final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & 0xffffffff;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & 0xffffffff;
    }
    h[0] = (h[0] + a) & 0xffffffff;
    h[1] = (h[1] + b) & 0xffffffff;
    h[2] = (h[2] + c) & 0xffffffff;
    h[3] = (h[3] + d) & 0xffffffff;
    h[4] = (h[4] + e) & 0xffffffff;
    h[5] = (h[5] + f) & 0xffffffff;
    h[6] = (h[6] + g) & 0xffffffff;
    h[7] = (h[7] + hh) & 0xffffffff;
  }
  return h.map((word) => word.toRadixString(16).padLeft(8, '0')).join();
}
