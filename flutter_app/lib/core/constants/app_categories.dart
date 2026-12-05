import 'package:flutter/material.dart';

/// Métadonnées visuelles associées à une catégorie de dépense.
class CategoryMeta {
  final String label;
  final IconData icon;
  final Color color;

  const CategoryMeta({
    required this.label,
    required this.icon,
    required this.color,
  });
}

/// Catégories standards et résolution dynamique pour les catégories personnalisées.
class AppCategories {
  AppCategories._();

  static const List<String> defaults = [
    'Courses',
    'Loyer',
    'Logement',
    'Restaurant',
    'Transport',
    'Loisirs',
    'Factures',
    'Santé',
    'Général',
  ];

  static const Map<String, CategoryMeta> _catalog = {
    'courses': CategoryMeta(
      label: 'Courses',
      icon: Icons.shopping_cart_outlined,
      color: Color(0xFF1F3A5F),
    ),
    'loyer': CategoryMeta(
      label: 'Loyer',
      icon: Icons.home_outlined,
      color: Color(0xFF4F46E5),
    ),
    'logement': CategoryMeta(
      label: 'Logement',
      icon: Icons.apartment_outlined,
      color: Color(0xFF4F46E5),
    ),
    'restaurant': CategoryMeta(
      label: 'Restaurant',
      icon: Icons.restaurant_outlined,
      color: Color(0xFFD97706),
    ),
    'transport': CategoryMeta(
      label: 'Transport',
      icon: Icons.directions_car_outlined,
      color: Color(0xFF0F766E),
    ),
    'loisirs': CategoryMeta(
      label: 'Loisirs',
      icon: Icons.local_activity_outlined,
      color: Color(0xFF7C3AED),
    ),
    'factures': CategoryMeta(
      label: 'Factures',
      icon: Icons.receipt_long_outlined,
      color: Color(0xFF0284C7),
    ),
    'santé': CategoryMeta(
      label: 'Santé',
      icon: Icons.medical_services_outlined,
      color: Color(0xFF0D9488),
    ),
    'sante': CategoryMeta(
      label: 'Santé',
      icon: Icons.medical_services_outlined,
      color: Color(0xFF0D9488),
    ),
    'général': CategoryMeta(
      label: 'Général',
      icon: Icons.category_outlined,
      color: Color(0xFF475569),
    ),
    'general': CategoryMeta(
      label: 'Général',
      icon: Icons.category_outlined,
      color: Color(0xFF475569),
    ),
  };

  static const List<Color> _fallbackPalette = [
    Color(0xFF1F3A5F),
    Color(0xFF0F766E),
    Color(0xFFD97706),
    Color(0xFF4F46E5),
    Color(0xFF7C3AED),
    Color(0xFF0284C7),
    Color(0xFF64748B),
  ];

  static CategoryMeta resolve(String rawCategory) {
    final trimmed = rawCategory.trim();
    if (trimmed.isEmpty) {
      return _catalog['général']!;
    }
    final key = trimmed.toLowerCase();
    final known = _catalog[key];
    if (known != null) {
      return known;
    }
    final hash = key.codeUnits.fold<int>(0, (acc, code) => acc + code);
    return CategoryMeta(
      label: capitalizeCategory(trimmed),
      icon: Icons.label_outline,
      color: _fallbackPalette[hash % _fallbackPalette.length],
    );
  }

  static String capitalizeCategory(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'Général';
    return trimmed[0].toUpperCase() + trimmed.substring(1).toLowerCase();
  }
}
