import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PcLink {
  PcLink({
    required this.host,
    required this.port,
    required this.fingerprint,
    this.token,
    this.name,
  });
  final String host, fingerprint;
  final int port;
  String? token, name;

  /// La PC vinculada, o null si todavía no hay una (o es una vinculación antigua sin huella).
  static Future<PcLink?> saved() async {
    final p = await SharedPreferences.getInstance();
    final host = p.getString('ip'),
        fp = p.getString('fp'),
        token = p.getString('token');
    if (host == null || fp == null || token == null) return null;
    return PcLink(
      host: host,
      port: p.getInt('port') ?? 8765,
      fingerprint: fp,
      token: token,
      name: p.getString('pc'),
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('ip', host);
    await p.setInt('port', port);
    await p.setString('fp', fingerprint);
    await p.setString('token', token!);
    await p.setString('pc', name ?? '');
  }

  static Future<void> forget() async {
    final p = await SharedPreferences.getInstance();
    for (final key in ['ip', 'port', 'fp', 'token', 'pc']) {
      await p.remove(key);
    }
  }

  /// Cliente que solo acepta la PC cuyo certificado tenga la huella guardada.
  HttpClient newClient() => HttpClient()
    ..connectionTimeout = const Duration(seconds: 4)
    ..badCertificateCallback = (cert, _, _) =>
        sha256.convert(cert.der).toString() == fingerprint;

  Uri uri(String path, [Map<String, String>? query]) => Uri(
    scheme: 'https',
    host: host,
    port: port,
    path: path,
    queryParameters: query,
  );

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map? body,
  }) async {
    final client = newClient();
    try {
      final req = await client.openUrl(method, uri(path));
      if (token != null) req.headers.set('Authorization', 'Bearer $token');
      if (body != null) {
        final bytes = utf8.encode(jsonEncode(body));
        req.headers.contentType = ContentType.json;
        req.contentLength = bytes.length;
        req.add(bytes);
      }
      final res = await req.close().timeout(const Duration(seconds: 5));
      final data = await utf8.decoder.bind(res).join();
      if (res.statusCode != 200) throw HttpException('${res.statusCode}');
      return data.isEmpty ? {} : jsonDecode(data) as Map<String, dynamic>;
    } finally {
      client.close(force: true);
    }
  }

  Future<Uint8List?> bytes(String path) async {
    final client = newClient();
    try {
      final req = await client.getUrl(uri(path));
      if (token != null) req.headers.set('Authorization', 'Bearer $token');
      final res = await req.close().timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in res) {
        builder.add(chunk);
      }
      return builder.takeBytes();
    } finally {
      client.close(force: true);
    }
  }
}
