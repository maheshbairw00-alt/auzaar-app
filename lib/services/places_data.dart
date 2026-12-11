import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/models.dart';

/// राजस्थान के सारे तहसील और गाँव – सरकारी LGD (lgdirectory.gov.in) से,
/// ऐप के अंदर ही रखे हैं (assets/places/rajasthan.json), इंटरनेट नहीं लगता।
///
/// फ़ाइल का ढाँचा:
/// { "ajmer": [ ["lgd_t123", "हिंदी नाम", "English", [ ["lgd_v456", "हिंदी", "English"], ... ]], ... ], ... }
class PlacesData {
  PlacesData._();
  static final PlacesData i = PlacesData._();

  Map<String, dynamic>? _data;
  Future<Map<String, dynamic>>? _loading;

  Future<Map<String, dynamic>> _load() {
    if (_data != null) return Future.value(_data);
    return _loading ??= () async {
      try {
        final s = await rootBundle.loadString('assets/places/rajasthan.json');
        _data = await compute(_decode, s);
      } catch (_) {
        _data = {};
      }
      return _data!;
    }();
  }

  static Map<String, dynamic> _decode(String s) => jsonDecode(s) as Map<String, dynamic>;

  Future<List<Place>> tehsils(String districtId) async {
    final d = (await _load())[districtId];
    if (d is! List) return [];
    return [for (final t in d) Place(t[0] as String, _name(t[1], t[2]), alt: t[2] as String)];
  }

  Future<List<Place>> villages(String tehsilId) async {
    if (!tehsilId.startsWith('lgd_')) return [];
    final all = await _load();
    for (final d in all.values) {
      if (d is! List) continue;
      for (final t in d) {
        if (t[0] == tehsilId) {
          return [
            for (final v in (t[3] as List)) Place(v[0] as String, _name(v[1], v[2]), alt: v[2] as String),
          ];
        }
      }
    }
    return [];
  }

  static String _name(dynamic hi, dynamic en) {
    final h = (hi ?? '').toString().trim();
    return h.isNotEmpty ? h : (en ?? '').toString();
  }
}
