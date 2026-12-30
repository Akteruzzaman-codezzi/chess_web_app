import 'dart:convert';

import 'package:bcf_mobile/api/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

typedef Handler = Object? Function(http.Request request);

/// Answers with JSON; a [Reply] sets the status.
class Reply {
  Reply(this.status, [this.body]);
  final int status;
  final Object? body;
}

ApiClient fakeApi(Handler handler, {MemoryTokenStore? store, List<http.Request>? log}) => ApiClient(
  Uri.parse('http://api.test'),
  store ?? MemoryTokenStore(),
  client: MockClient((request) async {
    log?.add(request);
    final result = handler(request);
    final reply = result is Reply ? result : Reply(200, result);
    return http.Response.bytes(
      reply.body == null ? const [] : utf8.encode(jsonEncode(reply.body)),
      reply.body == null && reply.status == 200 ? 204 : reply.status,
    );
  }),
);
