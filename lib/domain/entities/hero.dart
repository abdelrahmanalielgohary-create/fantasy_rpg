import 'dart:ui';

/// Domain Entity: Hero Blueprint representing player character stats and abilities.
class HeroBlueprint {
  const HeroBlueprint({
    required this.id,
    required this.name,
    required this.title,
    required this.ultimateName,
    required this.ultimateDescription,
    required this.color,
    required this.darkColor,
    required this.baseHp,
    required this.baseDamage,
    required this.baseSpeed,
  });

  final String id;
  final String name;
  final String title;
  final String ultimateName;
  final String ultimateDescription;
  final Color color;
  final Color darkColor;
  final double baseHp;
  final double baseDamage;
  final double baseSpeed;
}

const List<HeroBlueprint> availableHeroes = [
  HeroBlueprint(
    id: 'steve',
    name: 'ستيف',
    title: 'محارب السيف والنصل',
    ultimateName: 'عاصفة النصال المتفجرة',
    ultimateDescription:
        'يطلق عاصفة سيوف دائرية مدمرة تدفع الأعداء وتلحق ضراً هائلاً',
    color: Color(0xFF2F5D8C),
    darkColor: Color(0xFF1E3C5C),
    baseHp: 100,
    baseDamage: 14,
    baseSpeed: 155,
  ),
  HeroBlueprint(
    id: 'alex',
    name: 'أليكس',
    title: 'ساحرة النارية الخارقة',
    ultimateName: 'إعصار السحر الموجه',
    ultimateDescription:
        'تطلق إعصارين سحريين يطاردان الوحوش ويفتكان بهم لمدة 3 ثوانٍ',
    color: Color(0xFFC43A3A),
    darkColor: Color(0xFF8B2525),
    baseHp: 85,
    baseDamage: 22,
    baseSpeed: 165,
  ),
  HeroBlueprint(
    id: 'arthur',
    name: 'آرثر',
    title: 'فارس الحرس الملكي',
    ultimateName: 'استدعاء الفرسان الملكية',
    ultimateDescription:
        'يستدعي 3 فرسان مخلصين يحاربون معه في المعركة لمدة 3 ثوانٍ',
    color: Color(0xFFD4A017),
    darkColor: Color(0xFF8B680D),
    baseHp: 150,
    baseDamage: 16,
    baseSpeed: 140,
  ),
];
