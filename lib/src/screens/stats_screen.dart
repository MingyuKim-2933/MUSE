import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/demo_config.dart';
import '../config/supabase_config.dart';

/// 최근 7일 감상 통계 (내 기록 기준)
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsRow {
  final String name;
  final int count;
  const _StatsRow(this.name, this.count);
}

class _StatsData {
  final int totalPlays;
  final int uniqueSongs;
  final List<_StatsRow> topArtists;
  final List<_StatsRow> topSongs;

  const _StatsData({
    required this.totalPlays,
    required this.uniqueSongs,
    required this.topArtists,
    required this.topSongs,
  });
}

class _StatsScreenState extends State<StatsScreen> {
  late Future<_StatsData> _stats;

  @override
  void initState() {
    super.initState();
    _stats = _load();
  }

  Future<_StatsData> _load() async {
    // 데모/목업: 스크린샷과 개발용 가짜 통계
    if (DemoConfig.enabled ||
        !SupabaseConfig.isConfigured ||
        Supabase.instance.client.auth.currentUser == null) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return const _StatsData(
        totalPlays: 87,
        uniqueSongs: 41,
        topArtists: [
          _StatsRow('aespa', 23),
          _StatsRow('NewJeans', 15),
          _StatsRow('DAY6', 11),
          _StatsRow('아이유', 8),
          _StatsRow('Bruno Mars', 6),
        ],
        topSongs: [
          _StatsRow('Supernova · aespa', 12),
          _StatsRow('Ditto · NewJeans', 9),
          _StatsRow('한 페이지가 될 수 있게 · DAY6', 7),
          _StatsRow('Love wins all · 아이유', 5),
          _StatsRow('APT. · 로제, Bruno Mars', 4),
        ],
      );
    }

    final client = Supabase.instance.client;
    final since =
        DateTime.now().toUtc().subtract(const Duration(days: 7)).toIso8601String();
    final rows = await client
        .from('listening_history')
        .select('title, artist')
        .gte('played_at', since)
        .order('played_at', ascending: false)
        .limit(2000);

    final artistCounts = <String, int>{};
    final songCounts = <String, int>{};
    for (final r in rows) {
      final artist = r['artist'] as String;
      final song = '${r['title']} · $artist';
      artistCounts[artist] = (artistCounts[artist] ?? 0) + 1;
      songCounts[song] = (songCounts[song] ?? 0) + 1;
    }
    List<_StatsRow> top(Map<String, int> m) {
      final list = m.entries.map((e) => _StatsRow(e.key, e.value)).toList()
        ..sort((a, b) => b.count.compareTo(a.count));
      return list.take(5).toList();
    }

    return _StatsData(
      totalPlays: rows.length,
      uniqueSongs: songCounts.length,
      topArtists: top(artistCounts),
      topSongs: top(songCounts),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('감상 통계'),
      ),
      body: FutureBuilder<_StatsData>(
        future: _stats,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('통계를 불러오지 못했어요',
                  style: TextStyle(color: Colors.white54)),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final s = snapshot.data!;
          if (s.totalPlays == 0) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('📊', style: TextStyle(fontSize: 48)),
                    SizedBox(height: 12),
                    Text('아직 이번 주 감상 기록이 없어요',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    SizedBox(height: 6),
                    Text('음악을 들으면 자동으로 기록돼요',
                        style:
                            TextStyle(color: Colors.white54, fontSize: 13)),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  Expanded(
                      child: _SummaryCard(
                          emoji: '🎧',
                          value: '${s.totalPlays}',
                          label: '이번 주 감상')),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _SummaryCard(
                          emoji: '🎵',
                          value: '${s.uniqueSongs}',
                          label: '들은 곡 수')),
                ],
              ),
              const SizedBox(height: 24),
              _RankSection(title: '많이 들은 아티스트', rows: s.topArtists),
              const SizedBox(height: 24),
              _RankSection(title: '많이 들은 곡', rows: s.topSongs),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard(
      {required this.emoji, required this.value, required this.label});

  final String emoji;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1526),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(height: 6),
          Text(value,
              style:
                  const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ],
      ),
    );
  }
}

class _RankSection extends StatelessWidget {
  const _RankSection({required this.title, required this.rows});

  final String title;
  final List<_StatsRow> rows;

  @override
  Widget build(BuildContext context) {
    final max = rows.isEmpty ? 1 : rows.first.count;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: i == 0
                          ? const Color(0xFF7C4DFF)
                          : Colors.white38,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(rows[i].name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: rows[i].count / max,
                          minHeight: 5,
                          backgroundColor: Colors.white10,
                          color: const Color(0xFF7C4DFF),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text('${rows[i].count}회',
                    style: const TextStyle(
                        color: Colors.white54, fontSize: 12)),
              ],
            ),
          ),
      ],
    );
  }
}
