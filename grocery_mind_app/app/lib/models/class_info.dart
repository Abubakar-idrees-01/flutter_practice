import 'dart:convert';

import 'package:flutter/material.dart';

/// Rough nutrition per 100 g (per 100 ml for drinks).
class Nutrition {
  const Nutrition({
    required this.kcal,
    required this.carbs,
    required this.protein,
    required this.fat,
    required this.fibre,
  });

  final num kcal, carbs, protein, fat, fibre;

  factory Nutrition.fromJson(Map<String, dynamic> j) => Nutrition(
        kcal: j['kcal'] as num,
        carbs: j['carbs'] as num,
        protein: j['protein'] as num,
        fat: j['fat'] as num,
        fibre: j['fibre'] as num,
      );
}

/// What the app knows about one class the model can recognise.
class ClassInfo {
  const ClassInfo({
    required this.name,
    required this.urdu,
    required this.category,
    required this.about,
    required this.tip,
    this.nutrition,
  });

  final String name;

  /// Local name in Roman Urdu, e.g. "Seb" for Apple.
  final String urdu;
  final String category;
  final String about;
  final String tip;
  final Nutrition? nutrition;

  bool get isPackaged => category == 'Pantry' || category == 'Dairy & Drinks';

  factory ClassInfo.fromJson(Map<String, dynamic> j) => ClassInfo(
        name: j['name'] as String,
        urdu: j['urdu'] as String,
        category: j['category'] as String,
        about: j['about'] as String,
        tip: j['tip'] as String,
        nutrition: j['nutrition'] == null
            ? null
            : Nutrition.fromJson(j['nutrition'] as Map<String, dynamic>),
      );

  /// Parses `assets/model/class_info.json` (keyed by class name).
  static Map<String, ClassInfo> parseAll(String json) {
    final raw = jsonDecode(json) as Map<String, dynamic>;
    return {
      for (final e in raw.entries) e.key: ClassInfo.fromJson(e.value as Map<String, dynamic>),
    };
  }
}

/// Look of each category: colour and icon. Kept in one place.
class CategoryStyle {
  const CategoryStyle(this.color, this.icon);
  final Color color;
  final IconData icon;

  static const _styles = {
    'Fruit': CategoryStyle(Color(0xFFD9483B), Icons.apple),
    'Vegetables': CategoryStyle(Color(0xFF2E8B57), Icons.eco),
    'Dairy & Drinks': CategoryStyle(Color(0xFF2F6FD0), Icons.local_drink),
    'Pantry': CategoryStyle(Color(0xFFC98A00), Icons.kitchen),
  };

  static CategoryStyle of(String category) =>
      _styles[category] ?? const CategoryStyle(Color(0xFF6B6B6B), Icons.shopping_basket);
}
