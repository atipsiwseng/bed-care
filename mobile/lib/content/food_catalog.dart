import 'package:bed_care/theme/app_colors.dart';
import 'package:flutter/material.dart';

class FoodGroup {
  const FoodGroup({
    required this.id,
    required this.title,
    required this.background,
    required this.accent,
    required this.icon,
  });

  final String id;
  final String title;
  final Color background;
  final Color accent;
  final IconData icon;
}

class CatalogItem {
  const CatalogItem({required this.category, required this.name});

  final String category;
  final String name;
}

const foodGroups = <FoodGroup>[
  FoodGroup(
    id: 'food',
    title: 'อาหาร',
    background: AppColors.food,
    accent: AppColors.foodAccent,
    icon: Icons.restaurant_rounded,
  ),
  FoodGroup(
    id: 'drink',
    title: 'น้ำ',
    background: AppColors.drink,
    accent: AppColors.drinkAccent,
    icon: Icons.local_cafe_rounded,
  ),
  FoodGroup(
    id: 'special',
    title: 'อาหารพิเศษ',
    background: AppColors.special,
    accent: AppColors.specialAccent,
    icon: Icons.spa_rounded,
  ),
];

const standardMenu = <CatalogItem>[
  CatalogItem(category: 'food', name: 'ข้าว'),
  CatalogItem(category: 'food', name: 'ข้าวต้ม'),
  CatalogItem(category: 'food', name: 'เมนูเส้น'),
  CatalogItem(category: 'drink', name: 'น้ำเปล่า'),
  CatalogItem(category: 'drink', name: 'น้ำผลไม้'),
  CatalogItem(category: 'special', name: 'อาหารโรคไต'),
  CatalogItem(category: 'special', name: 'อาหารโรคเบาหวาน'),
];
