import 'package:latlong2/latlong.dart';
import 'package:flutter/material.dart';

enum SpotType {
  tohge,      // JTP (Japan Tohge Project)
}

class TouringSpot {
  final String name;
  final LatLng location;
  final SpotType type;

  TouringSpot({required this.name, required this.location, required this.type});
}

IconData getSpotIcon(SpotType type) {
  switch (type) {
    case SpotType.tohge:
      return Icons.landscape; 
    default:
      return Icons.place;
  }
}

Color getSpotColor(SpotType type) {
  switch (type) {
    case SpotType.tohge:
      return Colors.green[700]!; 
    default:
      return Colors.grey;
  }
}

// JTP峠リスト (ユーザーリクエスト追加版)
final List<TouringSpot> fixedTouringSpots = [
  // ---------------------------------------------------
  // 北海道・東北エリア
  // ---------------------------------------------------
  TouringSpot(name: "みさきうみねこ海道 (青森)", location: const LatLng(40.5303, 141.5583), type: SpotType.tohge),
  TouringSpot(name: "八幡平アスピーテライン (岩手/秋田)", location: const LatLng(39.9515, 140.8529), type: SpotType.tohge),
  TouringSpot(name: "寒風山 (秋田)", location: const LatLng(39.9365, 139.8787), type: SpotType.tohge),
  TouringSpot(name: "鳥海ブルーライン (秋田/山形)", location: const LatLng(39.1130, 139.9926), type: SpotType.tohge),
  TouringSpot(name: "蔵王エコーライン (宮城/山形)", location: const LatLng(38.1256, 140.4358), type: SpotType.tohge),
  TouringSpot(name: "蔵王ハイライン (宮城)", location: const LatLng(38.1333, 140.4500), type: SpotType.tohge),
  TouringSpot(name: "鍋越峠 (宮城/山形)", location: const LatLng(38.5667, 140.5000), type: SpotType.tohge),
  TouringSpot(name: "磐梯吾妻スカイライン (福島)", location: const LatLng(37.7228, 140.2580), type: SpotType.tohge),
  TouringSpot(name: "磐梯山ゴールドライン (福島)", location: const LatLng(37.6042, 140.0383), type: SpotType.tohge),
  TouringSpot(name: "磐梯吾妻レークライン (福島)", location: const LatLng(37.6436, 140.0894), type: SpotType.tohge),
  TouringSpot(name: "西吾妻スカイバレー (福島/山形)", location: const LatLng(37.7472, 140.1003), type: SpotType.tohge),

  // ---------------------------------------------------
  // 関東エリア
  // ---------------------------------------------------
  // 茨城
  TouringSpot(name: "筑波山 (茨城)", location: const LatLng(36.2167, 140.1000), type: SpotType.tohge),
  // 栃木
  TouringSpot(name: "いろは坂 (栃木)", location: const LatLng(36.7419, 139.5161), type: SpotType.tohge),
  TouringSpot(name: "中禅寺湖スカイライン (栃木)", location: const LatLng(36.7200, 139.4600), type: SpotType.tohge),
  TouringSpot(name: "金精峠 (栃木/群馬)", location: const LatLng(36.8333, 139.4333), type: SpotType.tohge),
  TouringSpot(name: "日塩もみじライン (栃木)", location: const LatLng(36.9247, 139.7289), type: SpotType.tohge),
  TouringSpot(name: "塩那スカイライン (栃木)", location: const LatLng(37.0097, 139.8453), type: SpotType.tohge),
  TouringSpot(name: "八方ヶ原 (栃木)", location: const LatLng(36.8833, 139.8333), type: SpotType.tohge),
  TouringSpot(name: "霧降高原 (栃木)", location: const LatLng(36.8042, 139.6378), type: SpotType.tohge),
  // 群馬
  TouringSpot(name: "碓氷峠 (群馬/長野)", location: const LatLng(36.3556, 138.6347), type: SpotType.tohge),
  TouringSpot(name: "妙義山 (群馬)", location: const LatLng(36.2956, 138.7667), type: SpotType.tohge),
  TouringSpot(name: "榛名山 (群馬)", location: const LatLng(36.4752, 138.8711), type: SpotType.tohge),
  TouringSpot(name: "赤城山 (群馬)", location: const LatLng(36.5447, 139.1678), type: SpotType.tohge),
  TouringSpot(name: "志賀草津道路/渋峠 (群馬/長野)", location: const LatLng(36.6669, 138.5230), type: SpotType.tohge),
  TouringSpot(name: "つまごいパノラマライン (群馬)", location: const LatLng(36.5367, 138.4836), type: SpotType.tohge),
  TouringSpot(name: "利根沼田望郷ライン (群馬)", location: const LatLng(36.6667, 139.0833), type: SpotType.tohge),
  // 埼玉
  TouringSpot(name: "定峰峠 (埼玉)", location: const LatLng(36.0353, 139.1764), type: SpotType.tohge),
  TouringSpot(name: "間瀬峠 (埼玉)", location: const LatLng(36.1286, 139.1167), type: SpotType.tohge),
  TouringSpot(name: "正丸峠 (埼玉)", location: const LatLng(35.9403, 139.1611), type: SpotType.tohge),
  TouringSpot(name: "土坂峠 (埼玉/群馬)", location: const LatLng(36.0964, 138.9669), type: SpotType.tohge),
  TouringSpot(name: "志賀坂峠 (埼玉/群馬)", location: const LatLng(36.0697, 138.8572), type: SpotType.tohge),
  // 東京
  TouringSpot(name: "奥多摩周遊道路 (東京)", location: const LatLng(35.7611, 139.0306), type: SpotType.tohge),
  // 神奈川
  TouringSpot(name: "ヤビツ峠 (神奈川)", location: const LatLng(35.4214, 139.2158), type: SpotType.tohge),
  TouringSpot(name: "箱根ターンパイク (神奈川)", location: const LatLng(35.1873, 139.0689), type: SpotType.tohge),
  TouringSpot(name: "椿ライン (神奈川)", location: const LatLng(35.1769, 139.0628), type: SpotType.tohge),
  TouringSpot(name: "七曲り (神奈川)", location: const LatLng(35.2167, 139.0667), type: SpotType.tohge),
  TouringSpot(name: "宮ヶ瀬 (神奈川)", location: const LatLng(35.5256, 139.2306), type: SpotType.tohge),

  // ---------------------------------------------------
  // 甲信越・北陸エリア
  // ---------------------------------------------------
  // 新潟
  TouringSpot(name: "弥彦山スカイライン (新潟)", location: const LatLng(37.7125, 138.8183), type: SpotType.tohge),
  TouringSpot(name: "魚沼スカイライン (新潟)", location: const LatLng(37.0583, 138.8250), type: SpotType.tohge),
  TouringSpot(name: "枝折峠 (新潟)", location: const LatLng(37.1633, 139.0833), type: SpotType.tohge),
  // 山梨
  TouringSpot(name: "道志みち (山梨/神奈川)", location: const LatLng(35.5317, 138.9667), type: SpotType.tohge),
  TouringSpot(name: "道坂峠 (山梨)", location: const LatLng(35.5167, 138.9833), type: SpotType.tohge),
  TouringSpot(name: "柳沢峠 (山梨)", location: const LatLng(35.7533, 138.8022), type: SpotType.tohge),
  TouringSpot(name: "大菩薩ライン (山梨)", location: const LatLng(35.7480, 138.8350), type: SpotType.tohge),
  TouringSpot(name: "富士スバルライン (山梨)", location: const LatLng(35.3967, 138.7333), type: SpotType.tohge),
  // 長野
  TouringSpot(name: "ビーナスライン (長野)", location: const LatLng(36.1086, 138.1634), type: SpotType.tohge),
  TouringSpot(name: "麦草峠 (長野)", location: const LatLng(36.0561, 138.3364), type: SpotType.tohge),
  TouringSpot(name: "美ヶ原高原 (長野)", location: const LatLng(36.2300, 138.1067), type: SpotType.tohge),
  TouringSpot(name: "杖突峠 (長野)", location: const LatLng(35.9750, 138.1256), type: SpotType.tohge),
  TouringSpot(name: "しらびそ高原 (長野)", location: const LatLng(35.4244, 137.9944), type: SpotType.tohge),
  TouringSpot(name: "松川渓谷 (長野)", location: const LatLng(36.6667, 138.3833), type: SpotType.tohge),
  // 福井
  TouringSpot(name: "三方五湖レインボーライン (福井)", location: const LatLng(35.5925, 135.8842), type: SpotType.tohge),
  TouringSpot(name: "冠山峠 (福井/岐阜)", location: const LatLng(35.7917, 136.4333), type: SpotType.tohge),

  // ---------------------------------------------------
  // 中部エリア
  // ---------------------------------------------------
  // 岐阜
  TouringSpot(name: "伊吹山ドライブウェイ (岐阜/滋賀)", location: const LatLng(35.4178, 136.4064), type: SpotType.tohge),
  TouringSpot(name: "野麦峠 (岐阜/長野)", location: const LatLng(36.0642, 137.5872), type: SpotType.tohge),
  TouringSpot(name: "舞台峠 (岐阜)", location: const LatLng(35.7833, 137.3333), type: SpotType.tohge),
  // 静岡
  TouringSpot(name: "伊豆スカイライン (静岡)", location: const LatLng(35.0253, 139.0346), type: SpotType.tohge),
  TouringSpot(name: "西伊豆スカイライン (静岡)", location: const LatLng(34.9356, 138.8417), type: SpotType.tohge),
  TouringSpot(name: "十国峠 (静岡)", location: const LatLng(35.1278, 139.0397), type: SpotType.tohge),
  TouringSpot(name: "天城越え/旧天城トンネル (静岡)", location: const LatLng(34.8322, 138.9139), type: SpotType.tohge),
  TouringSpot(name: "三国峠/芦ノ湖スカイライン (静岡/神奈川)", location: const LatLng(35.2158, 138.9950), type: SpotType.tohge),
  TouringSpot(name: "箱根スカイライン (静岡/神奈川)", location: const LatLng(35.2472, 138.9736), type: SpotType.tohge),
  // 愛知
  TouringSpot(name: "本宮山スカイライン (愛知)", location: const LatLng(34.9142, 137.4208), type: SpotType.tohge),
  TouringSpot(name: "三ヶ根山スカイライン (愛知)", location: const LatLng(34.8106, 137.1472), type: SpotType.tohge),
  // 三重
  TouringSpot(name: "青山高原 (三重)", location: const LatLng(34.7214, 136.2917), type: SpotType.tohge),
  TouringSpot(name: "鈴鹿スカイライン (三重/滋賀)", location: const LatLng(35.0267, 136.4178), type: SpotType.tohge),
  TouringSpot(name: "パールロード (三重)", location: const LatLng(34.4678, 136.8833), type: SpotType.tohge),

  // ---------------------------------------------------
  // 近畿・中国エリア
  // ---------------------------------------------------
  TouringSpot(name: "奥琵琶湖パークウェイ (滋賀)", location: const LatLng(35.4736, 136.1436), type: SpotType.tohge),
  TouringSpot(name: "比叡山ドライブウェイ (京都/滋賀)", location: const LatLng(35.0683, 135.8361), type: SpotType.tohge),
  TouringSpot(name: "嵐山高雄パークウエイ (京都)", location: const LatLng(35.0317, 135.6633), type: SpotType.tohge),
  TouringSpot(name: "奈良奥山ドライブウェイ (奈良)", location: const LatLng(34.6853, 135.8606), type: SpotType.tohge),
  TouringSpot(name: "高野龍神スカイライン (和歌山)", location: const LatLng(34.0736, 135.5703), type: SpotType.tohge),
  TouringSpot(name: "六甲山 (兵庫)", location: const LatLng(34.7583, 135.2444), type: SpotType.tohge),
  TouringSpot(name: "芦有ドライブウェイ (兵庫)", location: const LatLng(34.7719, 135.2606), type: SpotType.tohge),

  // 島根
  TouringSpot(name: "奥出雲おろちループ (島根)", location: const LatLng(35.155169, 133.107129), type: SpotType.tohge),

  // 岡山
  TouringSpot(name: "鷲羽山スカイライン (岡山)", location: const LatLng(34.4550, 133.7889), type: SpotType.tohge),
  TouringSpot(name: "蒜山大山スカイライン (岡山/鳥取)", location: const LatLng(35.3167, 133.6000), type: SpotType.tohge),
  TouringSpot(name: "奥吉備街道 (岡山)", location: const LatLng(34.9000, 133.7000), type: SpotType.tohge),
  // 鳥取
  TouringSpot(name: "鍵掛峠/大山 (鳥取)", location: const LatLng(35.3583, 133.5167), type: SpotType.tohge),
  
  // ---------------------------------------------------
  // 四国・九州エリア
  // ---------------------------------------------------
  // 高知/愛媛
  TouringSpot(name: "UFOライン/瓶ヶ森林道 (高知/愛媛)", location: const LatLng(33.7633, 133.2189), type: SpotType.tohge),
  TouringSpot(name: "石鎚スカイライン (愛媛)", location: const LatLng(33.7431, 133.1097), type: SpotType.tohge),
  // 九州
  TouringSpot(name: "阿蘇パノラマライン (熊本)", location: const LatLng(32.8833, 131.0667), type: SpotType.tohge),
  TouringSpot(name: "やまなみハイウェイ (大分/熊本)", location: const LatLng(33.1167, 131.2333), type: SpotType.tohge),
  TouringSpot(name: "指宿スカイライン (鹿児島)", location: const LatLng(31.3917, 130.5500), type: SpotType.tohge),
];