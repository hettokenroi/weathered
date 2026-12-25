const _accents = {
  'a': 'àáảãạăằắẳẵặâầấẩẫậäåāą',
  'e': 'èéẻẽẹêềếểễệëēęě',
  'i': 'ìíỉĩịïīİı',
  'o': 'òóỏõọôồốổỗộơờớởỡợöøōő',
  'u': 'ùúủũụưừứửữựüūůű',
  'y': 'ỳýỷỹỵÿ',
  'd': 'đď',
  'c': 'çćč',
  's': 'śšşș',
  'z': 'źżž',
  'n': 'ñńň',
  'l': 'ł',
  't': 'ţț',
  'g': 'ğ',
  'r': 'ř',
};

final Map<int, String> _plain = {
  for (final entry in _accents.entries)
    for (final rune in entry.value.runes) rune: entry.key,
};

/// Bỏ dấu và viết thường, để gõ "da lat" vẫn ra "Đà Lạt".
String foldAccents(String text) {
  final out = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    if (rune >= 0x300 && rune <= 0x36f) continue; // dấu rời
    out.write(_plain[rune] ?? String.fromCharCode(rune));
  }
  return out.toString();
}

/// "Thành phố Đà Lạt" thành "Đà Lạt", riêng Hồ Chí Minh giữ chữ "TP.".
String shortPlaceName(String name) {
  if (foldAccents(name).contains('ho chi minh')) return 'TP. Hồ Chí Minh';
  return name.replaceFirst(
    RegExp('^(Thành phố|Thị xã|Thị trấn|Phường|Xã|Huyện) (?=\\D)'),
    '',
  );
}

/// Tỉnh cũ sang tỉnh sau khi sắp xếp năm 2025. OpenWeather còn dùng tên cũ.
const _mergedProvinces = {
  'Hà Giang': 'Tuyên Quang',
  'Yên Bái': 'Lào Cai',
  'Bắc Kạn': 'Thái Nguyên',
  'Hòa Bình': 'Phú Thọ',
  'Vĩnh Phúc': 'Phú Thọ',
  'Bắc Giang': 'Bắc Ninh',
  'Thái Bình': 'Hưng Yên',
  'Hải Dương': 'Hải Phòng',
  'Hà Nam': 'Ninh Bình',
  'Nam Định': 'Ninh Bình',
  'Quảng Bình': 'Quảng Trị',
  'Quảng Nam': 'Đà Nẵng',
  'Kon Tum': 'Quảng Ngãi',
  'Bình Định': 'Gia Lai',
  'Ninh Thuận': 'Khánh Hòa',
  'Đắk Nông': 'Lâm Đồng',
  'Bình Thuận': 'Lâm Đồng',
  'Phú Yên': 'Đắk Lắk',
  'Bà Rịa - Vũng Tàu': 'TP. Hồ Chí Minh',
  'Bình Dương': 'TP. Hồ Chí Minh',
  'Bình Phước': 'Đồng Nai',
  'Long An': 'Tây Ninh',
  'Sóc Trăng': 'Cần Thơ',
  'Hậu Giang': 'Cần Thơ',
  'Bến Tre': 'Vĩnh Long',
  'Trà Vinh': 'Vĩnh Long',
  'Tiền Giang': 'Đồng Tháp',
  'Bạc Liêu': 'Cà Mau',
  'Kiên Giang': 'An Giang',
};

String regionName(String state, String countryCode) {
  if (countryCode != 'VN') return state;
  final name = shortPlaceName(
    state.replaceFirst(RegExp(r' (Province|City)$'), ''),
  );
  return _mergedProvinces[name] ?? name;
}
