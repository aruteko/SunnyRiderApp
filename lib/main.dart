import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cancellable_tile_provider/flutter_map_cancellable_tile_provider.dart';
import 'package:latlong2/latlong.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'keys.dart';
import 'touring_spots.dart';
import 'photo_repository.dart';
import 'my_garage_page.dart';
import 'ride_history_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sunny Rider 🏍️',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.orange,
          brightness: Brightness.light,
        ),
        cardTheme: CardThemeData(
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          color: Colors.white,
        ),
      ),
      home: const MapWeatherPage(),
    );
  }
}

class MapWeatherPage extends StatefulWidget {
  const MapWeatherPage({super.key});

  @override
  State<MapWeatherPage> createState() => _MapWeatherPageState();
}

class _MapWeatherPageState extends State<MapWeatherPage> {
  final String weatherApiKey = openWeatherMapApiKey;
  late final GenerativeModel _geminiModel;
  final PhotoRepository _photoRepo = PhotoRepository();

  String _topBarText = '現在地を取得中...';
  
  // ボトムシート関連
  String _sheetTitle = '位置情報を取得中...';
  String _sheetSubtitle = '';
  String _aiAdvice = '';
  
  LatLng? _currentPosition;
  LatLng? _destinationPosition;
  
  List<List<LatLng>> _allRoutes = [];
  int _bestRouteIndex = -1;

  List<Marker> _weatherMarkers = [];
  
  bool _isLoading = true;
  bool _isAiLoading = false;
  bool _showRainRadar = true;
  
  // スポット表示切替フラグ
  bool _showGasStations = false;
  bool _showCampsites = false;
  bool _showParking = false; 
  bool _showNicheSpots = false; 
  bool _showRestrictions = false; // 規制アラート（デフォルトOFF）
  bool _showMyPhotos = true; 

  List<Marker> _gasStationMarkers = [];
  List<Marker> _campsiteMarkers = [];
  List<Marker> _parkingMarkers = [];
  List<Marker> _restrictionMarkers = [];
  List<Marker> _myPhotoMarkers = [];
  List<dynamic> _savedRoutesData = [];

  bool _isRecording = false;
  List<LatLng> _recordedPath = [];
  StreamSubscription<Position>? _positionStream;
  double _totalDistanceKm = 0.0;

  int _sheetState = 0; 

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _geminiModel = GenerativeModel(model: 'gemini-2.5-flash', apiKey: geminiApiKey);
    _initializeLocation();
    _loadMyPhotos();
  }

  @override
  void dispose() {
    _positionStream?.cancel();
    super.dispose();
  }

  

  /// OpenWeatherMapのIDに対応した日本語変換
  String _getWeatherString(int id) {
    if (id == 800) return '快晴 ☀️';
    if (id > 800) return '曇り ☁️';
    if (id >= 700) return '霧 🌫️';
    if (id >= 600) return '雪 ☃️';
    if (id >= 500) return '雨 ☔';
    if (id >= 300) return '小雨 ☂️';
    if (id >= 200) return '雷雨 ⛈️';
    return '不明';
  }
  /// 天気コードをスコア化（3: 晴れ, 2: 曇り, 1: 雨/その他）
  int _getWeatherScore(int id) {
    // 800: 快晴(3点), 80x: 曇り(2点), その他: 雨など(1点)
    if (id == 800) return 3; 
    if (id > 800) return 2; 
    return 1; 
  }

  /// 検索機能を開き、目的地を設定
  Future<void> _openSearch() async {
    final result = await showSearch(
      context: context,
      delegate: LocationSearchDelegate(),
    );

    if (result != null) {
      final lat = double.parse(result['lat']);
      final lon = double.parse(result['lon']);
      final name = result['display_name'].toString().split(',').first;
      final point = LatLng(lat, lon);

      _mapController.move(point, 15);
      
      setState(() {
        _destinationPosition = point;
        _sheetState = 1;
        _sheetTitle = name;
        _sheetSubtitle = 'ルート計算中...';
        _aiAdvice = '';
        _isAiLoading = true;
        _allRoutes = [];
        _weatherMarkers = [];
        _gasStationMarkers = []; 
        _campsiteMarkers = [];
        _parkingMarkers = [];
        _restrictionMarkers = []; // リセット
      });

      _fetchAndCompareRoutes(_currentPosition!, point);
      _fetchDestinationWeather(point);
      _askGeminiForTouringSpot(point);
    }
  }

  /// 現在登録されているメインバイクの排気量を取得
  Future<int> _getCurrentBikeCc() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString('my_garage_list');
    if (jsonString != null) {
      final List<dynamic> jsonList = jsonDecode(jsonString);
      if (jsonList.isNotEmpty) {
        final List<Bike> bikes = jsonList.map((e) => Bike.fromJson(e)).toList();
        try {
          final primaryBike = bikes.firstWhere((b) => b.isPrimary);
          return int.tryParse(primaryBike.cc) ?? 0;
        } catch (e) {
          return int.tryParse(bikes.first.cc) ?? 0;
        }
      }
    }
    return 9999; 
  }

  /// 保存された写真を読み込み、マップ上のマーカーとして表示
  Future<void> _loadMyPhotos() async {
    final photos = await _photoRepo.loadPhotos();
    List<Marker> markers = photos.map((photo) {
      return Marker(
        point: photo.location,
        width: 50,
        height: 50,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _showPhotoDetailSheet(photo),
          child: Stack(
            alignment: Alignment.center,
            children: [
              const Icon(Icons.location_on, color: Colors.blueAccent, size: 50),
              Positioned(
                top: 5,
                child: Container(
                  width: 30, height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    image: DecorationImage(image: FileImage(File(photo.imagePath)), fit: BoxFit.cover),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
    setState(() { _myPhotoMarkers = markers; });
  }

  /// 写真の詳細情報をボトムシートで表示
  void _showPhotoDetailSheet(PhotoSpot photo) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.file(File(photo.imagePath), height: 250, fit: BoxFit.cover),
            ),
            const SizedBox(height: 15),
            Text('撮影日: ${photo.timestamp.year}/${photo.timestamp.month}/${photo.timestamp.day}', style: const TextStyle(fontSize: 16, color: Colors.grey)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    await _photoRepo.deletePhoto(photo.id);
                    Navigator.pop(ctx);
                    _loadMyPhotos();
                  },
                  icon: const Icon(Icons.delete, color: Colors.red),
                  label: const Text('削除', style: TextStyle(color: Colors.red)),
                ),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                  icon: const Icon(Icons.close),
                  label: const Text('閉じる'),
                ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  /// カメラまたはギャラリーを開いて写真を撮影・選択
  Future<void> _takePhoto() async {
    if (_currentPosition == null) return;
    final picker = ImagePicker();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt), title: const Text('カメラで撮影'),
              onTap: () async {
                Navigator.pop(ctx);
                final XFile? image = await picker.pickImage(source: ImageSource.camera);
                if (image != null) _savePhoto(File(image.path));
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library), title: const Text('ギャラリーから選択'),
              onTap: () async {
                Navigator.pop(ctx);
                final XFile? image = await picker.pickImage(source: ImageSource.gallery);
                if (image != null) _savePhoto(File(image.path));
              },
            ),
          ],
        ),
      ),
    );
  }

  /// 写真を現在地情報と共に保存
  Future<void> _savePhoto(File image) async {
    await _photoRepo.addPhoto(image, _currentPosition!);
    await _loadMyPhotos();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('記録しました！📸')));
  }

  /// 走行ログの記録開始・停止を切り替えます
  void _toggleRecording() async {
    setState(() { _isRecording = !_isRecording; });

    if (_isRecording) {
      _recordedPath = [];
      _totalDistanceKm = 0.0;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('走行ログの記録を開始しました 📍')));
      
      _positionStream = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10),
      ).listen((Position position) {
        setState(() {
          final newPoint = LatLng(position.latitude, position.longitude);
          if (_recordedPath.isNotEmpty) {
            final Distance distance = Distance();
            _totalDistanceKm += distance.as(LengthUnit.Kilometer, _recordedPath.last, newPoint);
          }
          _recordedPath.add(newPoint);
          _currentPosition = newPoint;
        });
      });
    } else {
      _positionStream?.cancel();
      if (_recordedPath.isNotEmpty) {
        final newLog = RideLog(
          id: DateTime.now().toString(),
          date: DateTime.now(),
          distanceKm: _totalDistanceKm,
          route: _recordedPath,
        );
        final prefs = await SharedPreferences.getInstance();
        final String? jsonString = prefs.getString('ride_history');
        List<dynamic> jsonList = jsonString != null ? jsonDecode(jsonString) : [];
        jsonList.add(newLog.toJson());
        await prefs.setString('ride_history', jsonEncode(jsonList));

        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('記録終了！履歴に保存しました (${_totalDistanceKm.toStringAsFixed(1)} km)')));
      }
    }
  }

  /// 固定ツーリングスポットのマーカーを作成
  List<Marker> _buildNicheSpotMarkers() {
    return fixedTouringSpots.map((spot) {
      return Marker(
        point: spot.location,
        width: 40,
        height: 40,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _showSpotDetailSheet(spot.name, spot.location),
          child: Container(
            decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: getSpotColor(spot.type), width: 2), boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black26)]),
            child: Icon(getSpotIcon(spot.type), color: getSpotColor(spot.type), size: 24),
          ),
        ),
      );
    }).toList();
  }

  /// 位置情報の許可確認と現在地の初期化を行います
  Future<void> _initializeLocation() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() { _sheetTitle = '位置情報の許可が必要です'; _isLoading = false; });
        return;
      }
    }
    Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    setState(() {
      _currentPosition = LatLng(position.latitude, position.longitude);
      _isLoading = false;
    });
    _fetchCurrentWeather(position.latitude, position.longitude);
  }

  /// 現在地の天気情報を取得
  Future<void> _fetchCurrentWeather(double lat, double lon) async {
    // OpenWeatherMap Current Weather API
    final url = Uri.parse(
        'https://api.openweathermap.org/data/2.5/weather?lat=$lat&lon=$lon&appid=$weatherApiKey&units=metric&lang=ja');
    
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final String weather = data['weather'][0]['description']; // APIが日本語を返してくれます
        final int temp = (data['main']['temp'] as num).round();
        
        setState(() { 
          _topBarText = '$weather $temp℃';
          if (_allRoutes.isEmpty) {
            _sheetTitle = '現在地付近';
            _sheetSubtitle = '天気: $weather ($temp℃)';
          }
        });
      }
    } catch (e) { print('Current Weather Error: $e'); }
  }

  /// マップの長押しで目的地を設定
  Future<void> _onMapLongPress(TapPosition tapPosition, LatLng point) async {
    if (_currentPosition == null) return;
    
    setState(() {
      _destinationPosition = point;
      _sheetState = 1; 
      _sheetTitle = 'ルート計算中...';
      _sheetSubtitle = 'お待ちください...';
      _aiAdvice = '';
      _isAiLoading = true;
      _allRoutes = [];
      _weatherMarkers = [];
      _gasStationMarkers = []; 
      _campsiteMarkers = [];
      _parkingMarkers = [];
      _restrictionMarkers = [];
    });

    _fetchAndCompareRoutes(_currentPosition!, point);
    _fetchDestinationWeather(point);
    _askGeminiForTouringSpot(point);
  }

  /// 目的地の天気予報を取得
  Future<void> _fetchDestinationWeather(LatLng point) async {
    final url = Uri.parse(
        'https://api.openweathermap.org/data/2.5/weather?lat=${point.latitude}&lon=${point.longitude}&appid=$weatherApiKey&units=metric&lang=ja');
    
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final String weather = data['weather'][0]['description'];
        final int temp = (data['main']['temp'] as num).round();

        setState(() { 
          if (_allRoutes.isEmpty) {
            _sheetTitle = '目的地';
            _sheetSubtitle = '現在: $weather $temp℃ (ルート計算中...)';
          }
        });
      }
    } catch (e) {print('Destination Weather Error: $e');}
  }

  /// 到着予想時刻の天気を取得
  Future<void> _fetchArrivalWeather(LatLng point, double durationSeconds) async {
    final now = DateTime.now();
    final arrivalTime = now.add(Duration(seconds: durationSeconds.toInt()));
    
    // OpenWeatherMap 5 day / 3 hour forecast
    final url = Uri.parse(
        'https://api.openweathermap.org/data/2.5/forecast?lat=${point.latitude}&lon=${point.longitude}&appid=$weatherApiKey&units=metric&lang=ja');

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List list = data['list'];
        
        // 到着時刻に最も近い予報を探す
        Map<String, dynamic> closestData = list.first;
        int minDiff = 999999999;

        for (var item in list) {
          final int dt = item['dt'];
          final itemTime = DateTime.fromMillisecondsSinceEpoch(dt * 1000);
          final diff = itemTime.difference(arrivalTime).inSeconds.abs();
          if (diff < minDiff) {
            minDiff = diff;
            closestData = item;
          }
        }

        final String weather = closestData['weather'][0]['description'];
        final int temp = (closestData['main']['temp'] as num).round();
        final timeStr = '${arrivalTime.hour.toString().padLeft(2, '0')}:${arrivalTime.minute.toString().padLeft(2, '0')}';

        setState(() {
          _sheetTitle = '目的地';
          _sheetSubtitle = '$timeStr 到着予報: $weather $temp℃';
        });
      }
    } catch (e) { print('Forecast Error: $e'); }
  }

  /// AIを使用して周辺のおすすめスポットを検索
  Future<void> _askGeminiForTouringSpot(LatLng point) async {
    try {
      final prompt = '以下の座標周辺(緯度${point.latitude}, 経度${point.longitude})のバイクツーリングにおすすめの観光スポット(史跡、温泉、絶景、道の駅など)を最大3つ、名前のみ箇条書きで挙げてください。説明不要。';
      final content = [Content.text(prompt)];
      final response = await _geminiModel.generateContent(content);
      if (response.text != null) {
        setState(() {
          _aiAdvice = response.text!;
          _isAiLoading = false;
        });
      }
    } catch (e) {
      print('Gemini Error: $e');
      setState(() { _aiAdvice = '情報の取得に失敗しました'; _isAiLoading = false; });
    }
  }

  /// 複数のルートを計算し、天気に基づいて評価
  Future<void> _fetchAndCompareRoutes(LatLng start, LatLng end) async {
    int myCc = await _getCurrentBikeCc();
    String excludeParam = '';
    if (myCc > 0 && myCc <= 125) {
      excludeParam = '&exclude=motorway,toll';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('排気量${myCc}ccのため、高速道路を除外して検索 🛵'), backgroundColor: Colors.orange));
    }

    final String baseUrl = 'https://api.mapbox.com/directions/v5/mapbox/driving';
    final String coordinates = '${start.longitude},${start.latitude};${end.longitude},${end.latitude}';
    
    // 詳細な座標データ（GeoJSON）と複数の代替ルート（alternatives）をリクエスト
    final Uri url = Uri.parse(
        '$baseUrl/$coordinates?geometries=geojson&overview=full&alternatives=true&access_token=$mapboxAccessToken$excludeParam');

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List routesJson = data['routes'];
        if (routesJson.isEmpty) {
           ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ルートが見つかりませんでした')));
           return;
        }

        _savedRoutesData = routesJson;

        List<List<LatLng>> tempRoutes = [];
        List<double> tempScores = [];
        List<Marker> allMarkers = [];
        int bestIndex = 0;
        double bestScore = -999999;

        for (int i = 0; i < routesJson.length; i++) {
          var routeData = routesJson[i];
          final List<dynamic> coordsRaw = routeData['geometry']['coordinates'];
          final List<LatLng> points = coordsRaw.map((c) {
            return LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble());
          }).toList();
          
          tempRoutes.add(points);

          // API制限回避のため少し待機
          if (i > 0) await Future.delayed(const Duration(milliseconds: 200));
          
          final result = await _calculateRouteScore(points, i, routeData['distance'].toDouble());
          double weatherScore = result['score'];

          tempScores.add(weatherScore);
          allMarkers.addAll(result['markers'] as List<Marker>);

          if (weatherScore > bestScore) {
            bestScore = weatherScore;
            bestIndex = i;
          }
        }

        setState(() {
          _allRoutes = tempRoutes;
          _weatherMarkers = allMarkers;
          _bestRouteIndex = bestIndex;
        });

        _selectRoute(bestIndex);

      } else {
        print('Mapbox Error: ${response.statusCode}');
      }
    } catch (e) {
      print('Route Exception: $e');
    }
  }

  /// Overpass APIを使用して周辺の施設や規制情報を検索
  Future<void> _fetchNearbySpots(List<LatLng> routePoints) async {
    List<LatLng> searchPoints = [];
    int step = (routePoints.length / 50).floor(); 
    if (step < 1) step = 1;
    for (int i = 0; i < routePoints.length; i += step) { searchPoints.add(routePoints[i]); }

    String queryBody = '';
    for (var p in searchPoints) {
      queryBody += 'nwr["amenity"="fuel"](around:1000,${p.latitude},${p.longitude});';
      queryBody += 'nwr["tourism"="camp_site"](around:5000,${p.latitude},${p.longitude});';
      queryBody += 'nwr["amenity"="motorcycle_parking"](around:2000,${p.latitude},${p.longitude});';
      queryBody += 'nwr["amenity"="parking"]["motorcycle"="yes"](around:2000,${p.latitude},${p.longitude});';
      queryBody += 'nwr["motorcycle:conditional"](around:500,${p.latitude},${p.longitude});';
      queryBody += 'nwr["access:conditional"](around:500,${p.latitude},${p.longitude});';
    }
    
    final query = '[out:json];($queryBody);out center;';
    final url = Uri.parse('https://overpass-api.de/api/interpreter');

    try {
      final response = await http.post(url, body: query);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List elements = data['elements'];
        final Set<String> addedIds = {};
        
        List<Marker> gasMarkers = [];
        List<Marker> campMarkers = [];
        List<Marker> parkMarkers = [];
        List<Marker> restrictionMarkers = []; // 警告用マーカー

        for (var el in elements) {
          final id = el['id'].toString();
          if (addedIds.contains(id)) continue; 
          addedIds.add(id);

          double lat, lon;
          if (el['lat'] != null && el['lon'] != null) { lat = el['lat']; lon = el['lon']; }
          else if (el['center'] != null) { lat = el['center']['lat']; lon = el['center']['lon']; }
          else { continue; }

          final tags = el['tags'] ?? {};
          String defaultName = 'スポット';
          bool isRestriction = false;
          String restrictionDetail = '';

          // 分類ロジック
          if (tags['motorcycle:conditional'] != null || tags['access:conditional'] != null) {
            isRestriction = true;
            defaultName = '⚠️ 二輪通行規制の可能性';
            restrictionDetail = tags['motorcycle:conditional'] ?? tags['access:conditional'] ?? '詳細不明';
          } else if (tags['amenity'] == 'fuel') {
            defaultName = 'ガソリンスタンド';
          } else if (tags['tourism'] == 'camp_site') {
            defaultName = 'キャンプ場';
          } else if (tags['amenity'] == 'motorcycle_parking' || tags['motorcycle'] == 'yes') {
            defaultName = 'バイク駐車場';
          }
          
          final name = tags['name'] ?? defaultName;
          
          // マーカーアイコン生成
          Widget buildIcon(IconData icon, Color color) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (isRestriction) {
                  // 規制の場合はアラートダイアログを表示
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('通行規制アラート ⚠️'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('この付近に時間帯・曜日による通行規制がある可能性があります。標識を確認してください。', style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 10),
                          const Text('【検出された条件】'),
                          Text(restrictionDetail, style: const TextStyle(color: Colors.red)),
                        ],
                      ),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('閉じる'))],
                    ),
                  );
                } else {
                  _showSpotDetailSheet(name, LatLng(lat, lon));
                }
              },
              child: Container(
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: color, width: isRestriction ? 2 : 1), boxShadow: const [BoxShadow(blurRadius: 2, color: Colors.black26)]),
                child: Icon(icon, color: color, size: isRestriction ? 20 : 18),
              ),
            );
          }

          if (isRestriction) {
            restrictionMarkers.add(Marker(point: LatLng(lat, lon), width: 34, height: 34, child: buildIcon(Icons.warning_amber_rounded, Colors.orange)));
          } else if (tags['amenity'] == 'fuel') {
            gasMarkers.add(Marker(point: LatLng(lat, lon), width: 30, height: 30, child: buildIcon(Icons.local_gas_station, Colors.red)));
          } else if (tags['tourism'] == 'camp_site') {
            campMarkers.add(Marker(point: LatLng(lat, lon), width: 30, height: 30, child: buildIcon(Icons.holiday_village, Colors.green)));
          } else {
            parkMarkers.add(Marker(point: LatLng(lat, lon), width: 30, height: 30, child: buildIcon(Icons.local_parking, Colors.blue)));
          }
        }
        setState(() { 
          _gasStationMarkers = gasMarkers; 
          _campsiteMarkers = campMarkers;
          _parkingMarkers = parkMarkers;
          _restrictionMarkers = restrictionMarkers;
        });
      }
    } catch (e) { print('Overpass Error: $e'); }
  }

  /// ルート上の天気をチェックし、スコアを計算
  Future<Map<String, dynamic>> _calculateRouteScore(List<LatLng> points, int routeIndex, double totalDistanceMeters) async {
    List<double> scores = [];
    List<Marker> markers = [];
    const double checkIntervalKm = 20.0; 
    int checkCount = (totalDistanceMeters / (checkIntervalKm * 1000)).floor();
    if (checkCount < 3) checkCount = 3;
    if (checkCount > 10) checkCount = 10; 
    int step = (points.length / (checkCount + 1)).floor();

    for (int i = 1; i <= checkCount; i++) {
      int index = step * i;
      if (index >= points.length) break;
      LatLng target = points[index];
      
      final url = Uri.parse(
          'https://api.openweathermap.org/data/2.5/weather?lat=${target.latitude}&lon=${target.longitude}&appid=$weatherApiKey&units=metric&lang=ja');
      
      try {
        final response = await http.get(url);
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final int id = data['weather'][0]['id']; // 天気IDを取得
          
          int s = _getWeatherScore(id);
          double score = s.toDouble();
          
          IconData icon = Icons.umbrella;
          Color color = Colors.grey;
          if (s == 3) { icon = Icons.wb_sunny; color = Colors.orange; }
          else if (s == 2) { icon = Icons.cloud; color = Colors.blueGrey; }
          
          scores.add(score);
          markers.add(Marker(point: target, width: 30, height: 30, child: Container(decoration: BoxDecoration(color: Colors.white.withOpacity(0.8), shape: BoxShape.circle, border: Border.all(color: color, width: 2)), child: Icon(icon, color: color, size: 18))));
        }
      } catch (e) {}
      await Future.delayed(const Duration(milliseconds: 200)); // API制限考慮
    }
    double finalScore = scores.isEmpty ? 0 : scores.reduce((a, b) => a + b) / scores.length;
    return {'score': finalScore, 'markers': markers};
  }

  /// 地図上のスポット情報を表示するボトムシートを出す
  void _showSpotDetailSheet(String name, LatLng location) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            ),
            const SizedBox(height: 20),
            Text(name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            const Text('ここを目的地に設定してルートを再検索か？', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _destinationPosition = location;
                    _sheetState = 1;
                    _sheetTitle = name;
                    _sheetSubtitle = '再計算中...';
                  });
                  _fetchDestinationWeather(location);
                  _askGeminiForTouringSpot(location);
                  _fetchAndCompareRoutes(_currentPosition!, location);
                },
                icon: const Icon(Icons.directions),
                label: const Text('ここへ行く (ルート検索)', style: TextStyle(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Googleマップアプリを起動してナビゲーションを開始
  Future<void> _launchNavigation() async {
    if (_destinationPosition == null) return;
    
    final origin = '${_currentPosition!.latitude},${_currentPosition!.longitude}';
    final destination = '${_destinationPosition!.latitude},${_destinationPosition!.longitude}';
    
    String waypointsParam = '';
    
    if (_allRoutes.isNotEmpty && _bestRouteIndex < _allRoutes.length) {
      List<LatLng> routePoints = _allRoutes[_bestRouteIndex];
      if (routePoints.length > 10) {
        List<String> waypointList = [];
        int step = (routePoints.length / 10).floor();
        for (int i = 1; i < 9; i++) {
          int index = step * i;
          if (index < routePoints.length - 1) {
            final p = routePoints[index];
            waypointList.add('${p.latitude},${p.longitude}');
          }
        }
        if (waypointList.isNotEmpty) {
          waypointsParam = '&waypoints=${waypointList.join('|')}';
        }
      }
    }

    // Google Maps Universal URL Scheme (saddr:出発地, daddr:目的地, dirflg=d:運転)
    final Uri url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&origin=$origin&destination=$destination$waypointsParam&travelmode=driving'
    );

    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        throw Exception('Map error');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Googleマップを開けませんでした')));
    }
  }

  /// マップ上のフローティングボタンを作成
  Widget _buildMapButton({required IconData icon, required bool isActive, required VoidCallback onTap, Color activeColor = Colors.orange}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isActive ? activeColor : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: isActive ? Colors.white : Colors.grey[700]),
        tooltip: 'Toggle',
      ),
    );
  }

  /// アプリについてのダイアログを表示
  void _showAboutDialog() {
    showAboutDialog(
      context: context,
      applicationName: 'Sunny Rider 🏍️',
      applicationVersion: '1.0.0',
      applicationIcon: const Icon(Icons.two_wheeler, size: 50, color: Colors.orange),
      children: [
        const SizedBox(height: 20),
        const Text('距離ガバさんのためのツーリングサポートアプリです。'),
        const SizedBox(height: 10),
        const Text('・天気予報とルート検索\n・雨雲レーダー\n・ガソリンスタンド検索\n・走行ログ記録\n・愛車管理'),
        const SizedBox(height: 20),
        const Text('開発者: Riders Lab Team', style: TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
  }

  /// 指定されたインデックスのルートを選択し、画面を更新
  void _selectRoute(int index) {
    if (index < 0 || index >= _savedRoutesData.length) return;

    setState(() {
      _bestRouteIndex = index;
      
      final routeData = _savedRoutesData[index];
      final double distanceKm = routeData['distance'] / 1000;
      final double durationSeconds = routeData['duration'];
      final int timeMin = (durationSeconds / 60).round();
      
      String info = 'ルート ${index + 1} を選択中';

      _sheetSubtitle = '$info\n距離: ${distanceKm.toStringAsFixed(1)}km (約$timeMin分)';
      _sheetState = 1;
    });

    if (_allRoutes.isNotEmpty) {
      _fetchNearbySpots(_allRoutes[index]);
      if (_destinationPosition != null) {
        final double duration = _savedRoutesData[index]['duration'];
        _fetchArrivalWeather(_destinationPosition!, duration);
      }
    }
  }

  /// マップ上のタップを処理し、近くのルートを選択
  void _handleTapOnMap(LatLng tappedPoint) {
    if (_allRoutes.isEmpty) return;

    int closestRouteIndex = -1;
    double minDistance = 999999; // メートル
    final Distance distanceCalc = const Distance();

    // 全ルートを走査
    for (int i = 0; i < _allRoutes.length; i++) {
      // 負荷軽減のためポイントを間引いてチェック
      final List<LatLng> points = _allRoutes[i];
      int step = (points.length / 100).ceil(); 
      if (step < 1) step = 1;

      for (int j = 0; j < points.length; j += step) {
        final double d = distanceCalc.as(LengthUnit.Meter, tappedPoint, points[j]);
        if (d < minDistance) {
          minDistance = d;
          closestRouteIndex = i;
        }
      }
    }

    // タップ位置から3km以内にルートがあれば選択
    if (closestRouteIndex != -1 && minDistance < 3000) {
      if (_bestRouteIndex != closestRouteIndex) {
        _selectRoute(closestRouteIndex);
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ルート ${closestRouteIndex + 1} に切り替えました')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double sheetHeight = _sheetState == 1 ? 400 : 120;

    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.orange),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.two_wheeler, color: Colors.white, size: 50),
                  SizedBox(height: 10),
                  Text('Sunny Rider', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ListTile(leading: const Icon(Icons.garage), title: const Text('My Garage'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (context) => const MyGaragePage())); }),
            ListTile(leading: const Icon(Icons.history_edu), title: const Text('走行ログ履歴'), onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (context) => const RideHistoryPage())); }),
            const Divider(),
            ListTile(leading: const Icon(Icons.info), title: const Text('アプリについて'), onTap: () { Navigator.pop(context); _showAboutDialog(); }),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _currentPosition!,
                    initialZoom: 13.0,
                    onLongPress: _onMapLongPress,
                    onTap: (_, point) {
                      if (_sheetState == 1) {
                        setState(() => _sheetState = 0);
                      } else {
                        _handleTapOnMap(point);
                      }
                    },
                    onPositionChanged: (camera, hasGesture) { if (hasGesture && _sheetState == 1) setState(() => _sheetState = 0); },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.riders_lab.sunny_rider',
                      subdomains: const ['a', 'b', 'c', 'd'],
                      tileProvider: CancellableNetworkTileProvider(),
                    ),
                    if (_showRainRadar)
                      Opacity(
                        opacity: 0.7,
                        child: TileLayer(
                          // OpenWeatherMapの雨雲タイルURL
                          urlTemplate: 'https://tile.openweathermap.org/map/precipitation_new/{z}/{x}/{y}.png?appid=$weatherApiKey',
                          userAgentPackageName: 'com.riders_lab.sunny_rider',
                          tileProvider: CancellableNetworkTileProvider(),
                        ),
                      ),
                    PolylineLayer(
                      polylines: [
                        // 非選択ルート（グレー）
                        for (int i = 0; i < _allRoutes.length; i++)
                          if (i != _bestRouteIndex) 
                            Polyline(points: _allRoutes[i], strokeWidth: 4.0, color: Colors.grey.withOpacity(0.5)),
                        
                        // 選択中ルート（オレンジ）
                        if (_bestRouteIndex != -1 && _allRoutes.isNotEmpty && _bestRouteIndex < _allRoutes.length) 
                          Polyline(
                            points: _allRoutes[_bestRouteIndex], 
                            strokeWidth: 6.0, 
                            color: Colors.orange
                          ),
                        
                        // 走行ログ（赤点線）
                        if (_isRecording && _recordedPath.isNotEmpty) 
                          Polyline(points: _recordedPath, strokeWidth: 5.0, color: Colors.redAccent, isDotted: true),
                      ],
                    ),
                    MarkerLayer(markers: _weatherMarkers),
                    if (_showGasStations) MarkerLayer(markers: _gasStationMarkers),
                    if (_showCampsites) MarkerLayer(markers: _campsiteMarkers),
                    if (_showParking) MarkerLayer(markers: _parkingMarkers),
                    if (_showRestrictions) MarkerLayer(markers: _restrictionMarkers),
                    if (_showNicheSpots) MarkerLayer(markers: _buildNicheSpotMarkers()),
                    if (_showMyPhotos) MarkerLayer(markers: _myPhotoMarkers),

                    MarkerLayer(markers: [
                        Marker(point: _currentPosition!, width: 60, height: 60, child: const Icon(Icons.two_wheeler, color: Colors.blue, size: 40)),
                        if (_destinationPosition != null) Marker(point: _destinationPosition!, width: 60, height: 60, child: const Icon(Icons.location_on, color: Colors.red, size: 50)),
                    ]),
                  ],
                ),

                Positioned(
                  top: 50, left: 16, right: 16,
                  child: Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(30),
                      onTap: _openSearch,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () => _scaffoldKey.currentState?.openDrawer(),
                              child: const Icon(Icons.menu, color: Colors.grey),
                            ),
                            const SizedBox(width: 15),
                            const Expanded(
                              child: Text(
                                '目的地を検索',
                                style: TextStyle(fontSize: 16, color: Colors.grey),
                              ),
                            ),
                            GestureDetector(
                              onTap: () async{
                                if (_currentPosition != null) {
                                  _mapController.move(_currentPosition!, 15);
                                  Position position = await Geolocator.getCurrentPosition(
                                    desiredAccuracy: LocationAccuracy.high,
                                  );

                                  setState(() {
                                    _currentPosition = LatLng(position.latitude, position.longitude);
                                  });

                                  _fetchCurrentWeather(position.latitude, position.longitude);
                                }
                              },
                              child: const Icon(Icons.my_location, color: Colors.orange),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                Positioned(
                  top: 130, right: 16,
                  child: Column(
                    children: [
                      _buildMapButton(icon: Icons.camera_alt, isActive: false, onTap: _takePhoto, activeColor: Colors.blue),
                      _buildMapButton(icon: Icons.fiber_manual_record, isActive: _isRecording, onTap: _toggleRecording, activeColor: Colors.red),
                      _buildMapButton(icon: Icons.thunderstorm, isActive: _showRainRadar, onTap: () => setState(() => _showRainRadar = !_showRainRadar), activeColor: Colors.blue),
                      _buildMapButton(icon: Icons.local_gas_station, isActive: _showGasStations, onTap: () => setState(() => _showGasStations = !_showGasStations), activeColor: Colors.red),
                      _buildMapButton(icon: Icons.cabin, isActive: _showCampsites, onTap: () => setState(() => _showCampsites = !_showCampsites), activeColor: Colors.green),
                      _buildMapButton(icon: Icons.local_parking, isActive: _showParking, onTap: () => setState(() => _showParking = !_showParking), activeColor: Colors.blue),
                      _buildMapButton(icon: Icons.landscape, isActive: _showNicheSpots, onTap: () => setState(() => _showNicheSpots = !_showNicheSpots), activeColor: Colors.purple),
                    ],
                  ),
                ),

                AnimatedPositioned(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  left: 0, right: 0,
                  bottom: 0,
                  height: sheetHeight,
                  child: GestureDetector(
                    onTap: () { if (_sheetState == 0) setState(() => _sheetState = 1); },
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, -2))],
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)))),
                          const SizedBox(height: 15),
                          Text(_sheetTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 5),
                          Text(_sheetSubtitle, style: TextStyle(fontSize: 14, color: Colors.grey[600]), maxLines: 2, overflow: TextOverflow.ellipsis),
                          
                          if (_sheetState == 1) ...[
                            const Divider(height: 30),
                            Expanded(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.only(bottom: 20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (_isAiLoading)
                                      Row(mainAxisAlignment: MainAxisAlignment.center, children: const [SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 10), Text("AIガイドがおすすめスポットを選定中...", style: TextStyle(color: Colors.purple))])
                                    else if (_aiAdvice.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(color: Colors.orange[50], borderRadius: BorderRadius.circular(12)),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Row(children: [Icon(Icons.smart_toy, color: Colors.orange, size: 18), SizedBox(width: 5), Text("AIツーリングガイド", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange))]),
                                            const SizedBox(height: 5),
                                            Text(_aiAdvice),
                                          ],
                                        ),
                                      ),
                                    const SizedBox(height: 20),
                                    if (_destinationPosition != null)
                                      SizedBox(
                                        width: double.infinity,
                                        child: ElevatedButton.icon(
                                          onPressed: _launchNavigation,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.blueAccent,
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(vertical: 16),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                          ),
                                          icon: const Icon(Icons.navigation),
                                          label: const Text('Googleマップでナビ開始', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                        ),
                                      ),
                                    const SizedBox(height: 20),
                                  ],
                                ),
                              ),
                            ),
                          ] else ...[
                            const Padding(
                              padding: EdgeInsets.only(top: 8.0),
                              child: Text("地図を長押しして目的地を設定してください", style: TextStyle(color: Colors.grey)),
                            ),
                          ]
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// 検索機能用デリゲート
class LocationSearchDelegate extends SearchDelegate {
  @override
  String get searchFieldLabel => '目的地を検索...';

  @override
  List<Widget>? buildActions(BuildContext context) {
    return [IconButton(icon: const Icon(Icons.clear), onPressed: () => query = '')];
  }

  @override
  Widget? buildLeading(BuildContext context) {
    return IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => close(context, null));
  }

  @override
  Widget buildResults(BuildContext context) => _buildSearchResults();

  @override
  Widget buildSuggestions(BuildContext context) => query.isEmpty ? Container() : _buildSearchResults();

  Widget _buildSearchResults() {
    if (query.length < 2) return Container();
    final url = Uri.parse('https://nominatim.openstreetmap.org/search?q=$query&format=json&limit=5&accept-language=ja');

    return FutureBuilder(
      future: http.get(url, headers: {'User-Agent': 'SunnyRiderApp/1.0'}),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Text('エラーが発生しました'));
        final List data = jsonDecode(snapshot.data!.body);
        if (data.isEmpty) return const Center(child: Text('見つかりませんでした'));

        return ListView.builder(
          itemCount: data.length,
          itemBuilder: (context, index) {
            final item = data[index];
            return ListTile(
              leading: const Icon(Icons.location_on, color: Colors.orange),
              title: Text(item['display_name'].split(',').first),
              subtitle: Text(item['display_name'], maxLines: 2, overflow: TextOverflow.ellipsis),
              onTap: () => close(context, item),
            );
          },
        );
      },
    );
  }
}