import 'dart:convert';

import 'package:http/http.dart' as http;

/// The role-play goes through the same project as the rest of his apps: the
/// provider keys live in the function, never in the app. Both values are set
/// at build time with --dart-define, and the key is the publishable one.
class Roleplay {
  static String endpoint = const String.fromEnvironment('ROLEPLAY_URL', defaultValue: '');
  static String key = const String.fromEnvironment('ROLEPLAY_KEY', defaultValue: '');

  static http.Client client = http.Client();
  static Duration timeout = const Duration(seconds: 25);

  static bool get wired => endpoint.isNotEmpty;

  /// [history] is the exchange so far: role is 'me' or 'them'.
  /// [message] is what he just said; empty for the opening line.
  static Future<RoleplayResult> send({
    required String situation,
    required String other,
    required List<Map<String, String>> history,
    required String message,
  }) async {
    if (!wired) return const RoleplayResult.down('no_endpoint');
    try {
      final res = await client
          .post(
            Uri.parse(endpoint),
            headers: {
              'content-type': 'application/json',
              if (key.isNotEmpty) 'apikey': key,
              if (key.isNotEmpty) 'authorization': 'Bearer $key',
            },
            body: jsonEncode({
              'situation': situation,
              'other': other,
              'history': history,
              'message': message,
            }),
          )
          .timeout(timeout);
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic> && decoded['ok'] == true) {
        final reply = (decoded['reply'] as String?)?.trim() ?? '';
        if (reply.isEmpty) return const RoleplayResult.down('empty');
        return RoleplayResult.ok(
          reply: reply,
          won: (decoded['won'] as String?)?.trim() ?? '',
          lost: (decoded['lost'] as String?)?.trim() ?? '',
          next: (decoded['next'] as String?)?.trim() ?? '',
          provider: (decoded['provider'] as String?) ?? '',
        );
      }
      return RoleplayResult.down((decoded is Map ? decoded['reason'] as String? : null) ?? 'unavailable');
    } catch (_) {
      return const RoleplayResult.down('unreachable');
    }
  }
}

class RoleplayResult {
  final String? reply;
  final String won;
  final String lost;
  final String next;
  final String provider;
  final String? reason;
  const RoleplayResult.ok({
    required String this.reply,
    this.won = '',
    this.lost = '',
    this.next = '',
    this.provider = '',
  }) : reason = null;
  const RoleplayResult.down(this.reason)
      : reply = null,
        won = '',
        lost = '',
        next = '',
        provider = '';
  bool get ok => reply != null;
}
