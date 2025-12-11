import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_map/flutter_map.dart'; // 地図表示用

/// 走行ログのデータモデル
class RideLog {
  final String id;
  final DateTime date;
  final double distanceKm;
  final List<LatLng> route; // 軌跡の座標リスト

  RideLog({
    required this.id,
    required this.date,
    required this.distanceKm,
    required this.route,
  });

  /// 保存用にオブジェクトをJSON互換のMapに変換します
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'distanceKm': distanceKm,
      // 座標リストを [[緯度, 経度], ...] の形式に変換して保存
      'route': route.map((p) => [p.latitude, p.longitude]).toList(),
    };
  }

  /// JSONデータからオブジェクトを復元します
  factory RideLog.fromJson(Map<String, dynamic> json) {
    var routeData = json['route'] as List;
    List<LatLng> routePoints = routeData.map((p) => LatLng(p[0], p[1])).toList();

    return RideLog(
      id: json['id'],
      date: DateTime.parse(json['date']),
      distanceKm: json['distanceKm'],
      route: routePoints,
    );
  }
}

/// 走行履歴を表示する画面
class RideHistoryPage extends StatefulWidget {
  const RideHistoryPage({super.key});

  @override
  State<RideHistoryPage> createState() => _RideHistoryPageState();
}

class _RideHistoryPageState extends State<RideHistoryPage> {
  List<RideLog> _logs = [];

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  /// SharedPreferencesから走行ログを読み込みます
  Future<void> _loadLogs() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString('ride_history');
    if (jsonString != null) {
      final List<dynamic> jsonList = jsonDecode(jsonString);
      setState(() {
        _logs = jsonList.map((e) => RideLog.fromJson(e)).toList();
        // 新しい日付順に並び替え
        _logs.sort((a, b) => b.date.compareTo(a.date));
      });
    }
  }

  /// 指定されたIDのログを削除し、保存データを更新します
  Future<void> _deleteLog(String id) async {
    setState(() {
      _logs.removeWhere((log) => log.id == id);
    });
    final prefs = await SharedPreferences.getInstance();
    final String jsonString = jsonEncode(_logs.map((e) => e.toJson()).toList());
    await prefs.setString('ride_history', jsonString);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('走行ログ履歴 📖')),
      body: _logs.isEmpty
          ? const Center(child: Text('まだ走行記録がありません', style: TextStyle(color: Colors.grey)))
          : ListView.builder(
              itemCount: _logs.length,
              itemBuilder: (context, index) {
                final log = _logs[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: ListTile(
                    leading: const Icon(Icons.timeline, color: Colors.red),
                    title: Text('${log.date.year}/${log.date.month}/${log.date.day} のツーリング'),
                    subtitle: Text('走行距離: ${log.distanceKm.toStringAsFixed(1)} km'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete, color: Colors.grey),
                      onPressed: () => _deleteLog(log.id),
                    ),
                    onTap: () {
                      // タップ時に簡易的な地図ダイアログを表示
                      showDialog(
                        context: context,
                        builder: (ctx) => Dialog(
                          child: SizedBox(
                            height: 400,
                            child: Column(
                              children: [
                                Expanded(
                                  child: FlutterMap(
                                    options: MapOptions(
                                      // ログの最初の地点を中心に表示（なければデフォルト座標）
                                      initialCenter: log.route.isNotEmpty ? log.route.first : const LatLng(35, 139),
                                      initialZoom: 10,
                                    ),
                                    children: [
                                      TileLayer(
                                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                      ),
                                      PolylineLayer(
                                        polylines: [
                                          Polyline(
                                            points: log.route,
                                            strokeWidth: 4.0,
                                            color: Colors.red,
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('閉じる'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}