import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path; // ファイル名操作用
import 'keys.dart';

/// バイク情報のデータモデル
class Bike {
  String id;
  String maker;
  String model;
  String cc;
  String tank;
  String fuel;
  String ps;
  String torque;
  String weight;
  String? imagePath;
  bool isPrimary; // メインで使用するバイクかどうか

  Bike({
    required this.id,
    required this.maker,
    required this.model,
    this.cc = '',
    this.tank = '',
    this.fuel = '',
    this.ps = '',
    this.torque = '',
    this.weight = '',
    this.imagePath,
    this.isPrimary = false, // デフォルトはfalse
  });

  /// 保存用にJSON形式へ変換
  Map<String, dynamic> toJson() => {
        'id': id,
        'maker': maker,
        'model': model,
        'cc': cc,
        'tank': tank,
        'fuel': fuel,
        'ps': ps,
        'torque': torque,
        'seatHeight': weight, // JSONキーは後方互換性のためseatHeightを使用
        'imagePath': imagePath,
        'isPrimary': isPrimary,
      };

  /// JSONデータからオブジェクトを生成
  factory Bike.fromJson(Map<String, dynamic> json) => Bike(
        id: json['id'],
        maker: json['maker'],
        model: json['model'],
        cc: json['cc'] ?? '',
        tank: json['tank'] ?? '',
        fuel: json['fuel'] ?? '',
        ps: json['ps'] ?? '',
        torque: json['torque'] ?? '',
        weight: json['weight'] ?? '',
        imagePath: json['imagePath'],
        isPrimary: json['isPrimary'] ?? false,
      );
}

/// 愛車管理画面
class MyGaragePage extends StatefulWidget {
  const MyGaragePage({super.key});

  @override
  State<MyGaragePage> createState() => _MyGaragePageState();
}

class _MyGaragePageState extends State<MyGaragePage> {
  List<Bike> _myBikes = [];

  @override
  void initState() {
    super.initState();
    _loadBikes();
  }

  /// 保存されたバイク情報を読み込みます
  Future<void> _loadBikes() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString('my_garage_list');
    if (jsonString != null) {
      final List<dynamic> jsonList = jsonDecode(jsonString);
      setState(() {
        _myBikes = jsonList.map((e) => Bike.fromJson(e)).toList();
      });
    }
  }

  /// 現在のバイク情報を保存します
  Future<void> _saveBikes() async {
    final prefs = await SharedPreferences.getInstance();
    final String jsonString = jsonEncode(_myBikes.map((e) => e.toJson()).toList());
    await prefs.setString('my_garage_list', jsonString);
  }

  /// バイクの追加または更新処理
  void _addOrUpdateBike(Bike bike) {
    setState(() {
      final index = _myBikes.indexWhere((b) => b.id == bike.id);
      if (index != -1) {
        _myBikes[index] = bike;
      } else {
        // 最初の1台目なら自動的にメインに設定
        if (_myBikes.isEmpty) {
          bike.isPrimary = true;
        }
        _myBikes.add(bike);
      }
    });
    _saveBikes();
  }

  /// 指定IDのバイクを削除
  void _deleteBike(String id) {
    setState(() {
      _myBikes.removeWhere((b) => b.id == id);
    });
    _saveBikes();
  }

  /// 指定したバイクをメイン（プライマリ）に設定し、他を解除します
  void _setPrimaryBike(String id) {
    setState(() {
      for (var bike in _myBikes) {
        // IDが一致するものだけ true、それ以外は false
        bike.isPrimary = (bike.id == id);
      }
    });
    _saveBikes();
    
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('メインバイクを切り替えました！ 🔄')),
    );
  }

  /// 編集画面へ遷移
  void _openEditPage([Bike? bike]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BikeEditPage(
          bike: bike,
          onSave: _addOrUpdateBike,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Garage 🏍️')),
      body: _myBikes.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.two_wheeler, size: 80, color: Colors.grey),
                  const SizedBox(height: 20),
                  const Text('愛車が登録されていません', style: TextStyle(fontSize: 18, color: Colors.grey)),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () => _openEditPage(),
                    icon: const Icon(Icons.add),
                    label: const Text('愛車を登録する'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: _myBikes.length,
              itemBuilder: (context, index) {
                final bike = _myBikes[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 15),
                  elevation: 4,
                  // メインバイクの場合は枠線を強調
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: bike.isPrimary 
                        ? const BorderSide(color: Colors.orange, width: 3) 
                        : BorderSide.none,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openEditPage(bike),
                    child: Column(
                      children: [
                        // 画像エリア
                        Container(
                          height: 150,
                          width: double.infinity,
                          color: Colors.grey[200],
                          child: bike.imagePath != null
                              ? Image.file(File(bike.imagePath!), fit: BoxFit.cover)
                              : const Icon(Icons.image_not_supported, size: 50, color: Colors.grey),
                        ),
                        
                        Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${bike.maker} ${bike.model}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                                    const SizedBox(height: 5),
                                    Text('${bike.cc}cc / タンク${bike.tank}L / ${bike.ps}PS', style: TextStyle(color: Colors.grey[700])),
                                  ],
                                ),
                              ),
                              // メインバイク切り替えボタン
                              Column(
                                children: [
                                  IconButton(
                                    icon: Icon(
                                      bike.isPrimary ? Icons.star : Icons.star_border,
                                      color: bike.isPrimary ? Colors.orange : Colors.grey,
                                      size: 30,
                                    ),
                                    onPressed: () => _setPrimaryBike(bike.id),
                                  ),
                                  Text(
                                    bike.isPrimary ? 'メイン' : '選択',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: bike.isPrimary ? Colors.orange : Colors.grey
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 10),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _deleteBike(bike.id),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditPage(),
        backgroundColor: Colors.orange,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}

// ---------------------------------------------------------
// 愛車編集・登録ページ
// ---------------------------------------------------------
class BikeEditPage extends StatefulWidget {
  final Bike? bike;
  final Function(Bike) onSave;

  const BikeEditPage({super.key, this.bike, required this.onSave});

  @override
  State<BikeEditPage> createState() => _BikeEditPageState();
}

class _BikeEditPageState extends State<BikeEditPage> {
  final _formKey = GlobalKey<FormState>();
  
  late TextEditingController _makerCtrl;
  late TextEditingController _modelCtrl;
  late TextEditingController _ccCtrl;
  late TextEditingController _tankCtrl;
  late TextEditingController _fuelCtrl;
  late TextEditingController _psCtrl;
  late TextEditingController _torqueCtrl;
  late TextEditingController _weightCtrl;
  String? _imagePath;
  bool _isPrimary = false; // 編集時のメイン状態保持

  late final GenerativeModel _geminiModel;
  bool _isAiLoading = false;

  @override
  void initState() {
    super.initState();
    _geminiModel = GenerativeModel(model: 'gemini-2.5-flash', apiKey: geminiApiKey);

    final b = widget.bike;
    _makerCtrl = TextEditingController(text: b?.maker ?? '');
    _modelCtrl = TextEditingController(text: b?.model ?? '');
    _ccCtrl = TextEditingController(text: b?.cc ?? '');
    _tankCtrl = TextEditingController(text: b?.tank ?? '');
    _fuelCtrl = TextEditingController(text: b?.fuel ?? '');
    _psCtrl = TextEditingController(text: b?.ps ?? '');
    _torqueCtrl = TextEditingController(text: b?.torque ?? '');
    _weightCtrl = TextEditingController(text: b?.weight ?? '');
    _imagePath = b?.imagePath;
    _isPrimary = b?.isPrimary ?? false;
  }

  /// ギャラリーから画像を選択し、アプリ内領域へコピーします
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      final directory = await getApplicationDocumentsDirectory();
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final savedImage = await File(image.path).copy('${directory.path}/$fileName');
      
      setState(() {
        _imagePath = savedImage.path;
      });
    }
  }

  /// AIを使用してバイクのスペックを自動取得します
  Future<void> _fetchSpecs() async {
    if (_makerCtrl.text.isEmpty || _modelCtrl.text.isEmpty) return;
    setState(() => _isAiLoading = true);

    try {
      final prompt = '''
以下のバイクのカタログスペックを調査し、JSON形式のみで出力してください。
メーカー: ${_makerCtrl.text}
車種名: ${_modelCtrl.text}

【出力フォーマット】
{
  "cc": 排気量(整数),
  "tank": タンク容量(L単位, 小数点可),
  "fuel": 燃費(km/L, WMTCモード優先, 小数点可),
  "ps": 最高出力(PS, 小数点可),
  "torque": 最大トルク(N・m, 小数点可),
  "weight": 重量(kg, 整数)
}
※不明な場合は0、JSONのみ返すこと。
''';
      final content = [Content.text(prompt)];
      final response = await _geminiModel.generateContent(content);
      
      if (response.text != null) {
        String cleanJson = response.text!.replaceAll('```json', '').replaceAll('```', '').trim();
        final data = jsonDecode(cleanJson);
        setState(() {
          _ccCtrl.text = data['cc'].toString();
          _tankCtrl.text = data['tank'].toString();
          _fuelCtrl.text = data['fuel'].toString();
          _psCtrl.text = data['ps'].toString();
          _torqueCtrl.text = data['torque'].toString();
          _weightCtrl.text = data['weight'].toString();
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AIがスペックを入力しました')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI取得に失敗しました')));
    } finally {
      setState(() => _isAiLoading = false);
    }
  }

  /// フォーム内容を確定して保存します
  void _submit() {
    if (_formKey.currentState!.validate()) {
      final newBike = Bike(
        id: widget.bike?.id ?? DateTime.now().toString(),
        maker: _makerCtrl.text,
        model: _modelCtrl.text,
        cc: _ccCtrl.text,
        tank: _tankCtrl.text,
        fuel: _fuelCtrl.text,
        ps: _psCtrl.text,
        torque: _torqueCtrl.text,
        weight: _weightCtrl.text,
        imagePath: _imagePath,
        isPrimary: _isPrimary, // 状態を引き継ぐ
      );
      widget.onSave(newBike);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.bike == null ? '愛車登録' : '愛車編集')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 200,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(10),
                    image: _imagePath != null
                        ? DecorationImage(image: FileImage(File(_imagePath!)), fit: BoxFit.cover)
                        : null,
                  ),
                  child: _imagePath == null
                      ? const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [Icon(Icons.add_a_photo, size: 40, color: Colors.grey), Text('写真を登録')],
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 20),
              
              Row(children: [
                Expanded(child: TextFormField(controller: _makerCtrl, decoration: const InputDecoration(labelText: 'メーカー'))),
                const SizedBox(width: 10),
                Expanded(child: TextFormField(controller: _modelCtrl, decoration: const InputDecoration(labelText: '車種名'))),
              ]),
              
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isAiLoading ? null : _fetchSpecs,
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(_isAiLoading ? '調査中...' : 'スペック自動入力'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.purple[50]),
                ),
              ),
              const SizedBox(height: 20),
              
              Row(children: [
                Expanded(child: TextFormField(controller: _ccCtrl, decoration: const InputDecoration(labelText: '排気量(cc)', suffixText: 'cc'))),
                const SizedBox(width: 10),
                Expanded(child: TextFormField(controller: _tankCtrl, decoration: const InputDecoration(labelText: 'タンク(L)', suffixText: 'L'))),
              ]),
              Row(children: [
                Expanded(child: TextFormField(controller: _psCtrl, decoration: const InputDecoration(labelText: '馬力(PS)', suffixText: 'PS'))),
                const SizedBox(width: 10),
                Expanded(child: TextFormField(controller: _torqueCtrl, decoration: const InputDecoration(labelText: 'トルク(Nm)', suffixText: 'Nm'))),
              ]),
              Row(children: [
                Expanded(child: TextFormField(controller: _fuelCtrl, decoration: const InputDecoration(labelText: '燃費(km/L)', suffixText: 'km/L'))),
                const SizedBox(width: 10),
                Expanded(child: TextFormField(controller: _weightCtrl, decoration: const InputDecoration(labelText: '重量(kg)', suffixText: 'kg'))),
              ]),

              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white, padding: const EdgeInsets.all(15)),
                  child: const Text('保 存', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}