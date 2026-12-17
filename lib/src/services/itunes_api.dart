import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../config/supabase_config.dart';
import '../models/song.dart';

/// 곡 검색.
///
/// 기본은 Supabase Edge Function `music-search` 가 Apple Music API 한국
/// 스토어를 검색한다. iTunes Search API 는 한국 스토어(country=KR)에서
/// 곡을 돌려주지 않아서 검색 결과가 늘 0건이었다.
///
/// 서버를 쓸 수 없을 때(로그인 전, 함수 장애)는 iTunes Search API 미국
/// 스토어로 대신 찾는다. 결과는 나오지만 한국 곡 제목이 영어로 표기된다.
///
/// 두 경로 모두 iTunes 결과 모양을 돌려주므로 [Song.fromItunes] 로 읽는다.
class ItunesApi {
  Future<List<Song>> searchSongs(String query, {int limit = 25}) async {
    final term = query.trim();
    if (term.isEmpty) return [];

    if (SupabaseConfig.isConfigured &&
        sb.Supabase.instance.client.auth.currentSession != null) {
      try {
        final res = await sb.Supabase.instance.client.functions.invoke(
          'music-search',
          body: {'term': term, 'limit': limit},
        );
        return _parse(res.data);
      } catch (e) {
        debugPrint('music-search 실패, iTunes 로 대신 검색: $e');
      }
    }
    return _searchItunes(term, limit);
  }

  Future<List<Song>> _searchItunes(String term, int limit) async {
    final uri = Uri.https('itunes.apple.com', '/search', {
      'term': term,
      'country': 'US',
      'media': 'music',
      'entity': 'song',
      'limit': '$limit',
    });
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('곡 검색에 실패했어요 (${res.statusCode})');
    }
    return _parse(jsonDecode(res.body));
  }

  List<Song> _parse(Object? data) {
    final body = data is String ? jsonDecode(data) : data;
    if (body is! Map) return [];
    final results = body['results'] as List? ?? [];
    return results
        .whereType<Map<String, dynamic>>()
        .where((r) => r['trackId'] != null)
        .map(Song.fromItunes)
        .toList();
  }
}
