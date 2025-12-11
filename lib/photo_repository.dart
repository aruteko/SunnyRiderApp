import 'dart:convert';
import 'dart:io';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

/// 写真スポット情報を表すクラス
class PhotoSpot {
  final String id;
  final String imagePath; // 端末内の画像ファイルパス
  final LatLng location;
  final DateTime timestamp;

  PhotoSpot({
    required this.id,
    required this.imagePath,
    required this.location,
    required this.timestamp,
  });

  /// 保存用にデータをJSON形式に変換
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'imagePath': imagePath,
      'lat': location.latitude,
      'lon': location.longitude,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  /// JSONデータからオブジェクトを復元
  factory PhotoSpot.fromJson(Map<String, dynamic> json) {
    return PhotoSpot(
      id: json['id'],
      imagePath: json['imagePath'],
      location: LatLng(json['lat'], json['lon']),
      timestamp: DateTime.parse(json['timestamp']),
    );
  }
}

/// 写真データの保存・読み込みを管理するリポジトリクラス
class PhotoRepository {
  static const String _key = 'saved_photo_spots';

  /// 保存されているすべての写真データを読み込みます
  Future<List<PhotoSpot>> loadPhotos() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString(_key);
    if (jsonString == null) return [];

    final List<dynamic> jsonList = jsonDecode(jsonString);
    return jsonList.map((e) => PhotoSpot.fromJson(e)).toList();
  }

  /// 新しい写真を追加して保存します
  /// 画像ファイルはアプリ専用ディレクトリにコピーされます
  Future<void> addPhoto(File imageFile, LatLng location) async {
    // 1. 画像をアプリ専用の安全なフォルダにコピー
    final directory = await getApplicationDocumentsDirectory();
    final fileName = path.basename(imageFile.path);
    final savedImage = await imageFile.copy('${directory.path}/$fileName');

    // 2. データオブジェクトを作成
    final newSpot = PhotoSpot(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      imagePath: savedImage.path,
      location: location,
      timestamp: DateTime.now(),
    );

    // 3. 既存リストに追加して保存
    final currentList = await loadPhotos();
    currentList.add(newSpot);
    
    await _saveList(currentList);
  }

  /// 指定IDの写真を削除します
  Future<void> deletePhoto(String id) async {
    final currentList = await loadPhotos();
    currentList.removeWhere((item) => item.id == id);
    await _saveList(currentList);
  }

  /// 内部処理: 写真リストをSharedPreferencesに保存
  Future<void> _saveList(List<PhotoSpot> list) async {
    final prefs = await SharedPreferences.getInstance();
    final String jsonString = jsonEncode(list.map((e) => e.toJson()).toList());
    await prefs.setString(_key, jsonString);
  }
}