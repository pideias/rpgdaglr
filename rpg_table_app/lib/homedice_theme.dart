import 'package:flutter/material.dart';

class HomeDiceThemeOption {
  const HomeDiceThemeOption({
    required this.id,
    required this.name,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  final int id;
  final String name;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  String get code => id.toString().padLeft(2, '0');
  String get iconAsset => 'assets/homedice/favicon-$code.png';

  static const all = <HomeDiceThemeOption>[
    HomeDiceThemeOption(
      id: 1,
      name: 'Safira Arcana',
      primary: Color(0xFF00D2FF),
      secondary: Color(0xFF2563EB),
      tertiary: Color(0xFF1D4ED8),
    ),
    HomeDiceThemeOption(
      id: 2,
      name: 'Índigo Abissal',
      primary: Color(0xFF38BDF8),
      secondary: Color(0xFF4F46E5),
      tertiary: Color(0xFF312E81),
    ),
    HomeDiceThemeOption(
      id: 3,
      name: 'Ametista Mística',
      primary: Color(0xFFC084FC),
      secondary: Color(0xFF9333EA),
      tertiary: Color(0xFF581C87),
    ),
    HomeDiceThemeOption(
      id: 4,
      name: 'Ciano Glacial',
      primary: Color(0xFF22D3EE),
      secondary: Color(0xFF06B6D4),
      tertiary: Color(0xFF0E7490),
    ),
    HomeDiceThemeOption(
      id: 5,
      name: 'Esmeralda Élfica',
      primary: Color(0xFFA3E635),
      secondary: Color(0xFF22C55E),
      tertiary: Color(0xFF15803D),
    ),
    HomeDiceThemeOption(
      id: 6,
      name: 'Magenta Paranormal',
      primary: Color(0xFFF472B6),
      secondary: Color(0xFFDB2777),
      tertiary: Color(0xFF9D174D),
    ),
    HomeDiceThemeOption(
      id: 7,
      name: 'Coral Carmesim',
      primary: Color(0xFFFB7185),
      secondary: Color(0xFFE11D48),
      tertiary: Color(0xFFEA580C),
    ),
    HomeDiceThemeOption(
      id: 8,
      name: 'Chama Dracônica',
      primary: Color(0xFFFB923C),
      secondary: Color(0xFFEA580C),
      tertiary: Color(0xFFDC2626),
    ),
    HomeDiceThemeOption(
      id: 9,
      name: 'Ouro Solar',
      primary: Color(0xFFFBBF24),
      secondary: Color(0xFFF59E0B),
      tertiary: Color(0xFFD97706),
    ),
    HomeDiceThemeOption(
      id: 10,
      name: 'Néctar Alquímico',
      primary: Color(0xFFBEF264),
      secondary: Color(0xFF84CC16),
      tertiary: Color(0xFFEAB308),
    ),
    HomeDiceThemeOption(
      id: 11,
      name: 'Turquesa Astral',
      primary: Color(0xFF2DD4BF),
      secondary: Color(0xFF06B6D4),
      tertiary: Color(0xFF3B82F6),
    ),
    HomeDiceThemeOption(
      id: 12,
      name: 'Jade Espiritual',
      primary: Color(0xFF34D399),
      secondary: Color(0xFF10B981),
      tertiary: Color(0xFF06B6D4),
    ),
    HomeDiceThemeOption(
      id: 13,
      name: 'Prisma Boreal',
      primary: Color(0xFF38BDF8),
      secondary: Color(0xFFF472B6),
      tertiary: Color(0xFF818CF8),
    ),
    HomeDiceThemeOption(
      id: 14,
      name: 'Nebulosa Rosa-Azul',
      primary: Color(0xFF60A5FA),
      secondary: Color(0xFFEC4899),
      tertiary: Color(0xFF8B5CF6),
    ),
    HomeDiceThemeOption(
      id: 15,
      name: 'Cobalto Real',
      primary: Color(0xFF38BDF8),
      secondary: Color(0xFF6366F1),
      tertiary: Color(0xFFA855F7),
    ),
    HomeDiceThemeOption(
      id: 16,
      name: 'Crepúsculo Arcano',
      primary: Color(0xFFC084FC),
      secondary: Color(0xFFF59E0B),
      tertiary: Color(0xFF7C3AED),
    ),
    HomeDiceThemeOption(
      id: 17,
      name: 'Fênix Violeta',
      primary: Color(0xFFE879F9),
      secondary: Color(0xFFF97316),
      tertiary: Color(0xFF9333EA),
    ),
    HomeDiceThemeOption(
      id: 18,
      name: 'Alvorada Synth',
      primary: Color(0xFFF472B6),
      secondary: Color(0xFFFBBF24),
      tertiary: Color(0xFFEC4899),
    ),
    HomeDiceThemeOption(
      id: 19,
      name: 'Platina Relíquia',
      primary: Color(0xFFF8FAFC),
      secondary: Color(0xFF94A3B8),
      tertiary: Color(0xFF475569),
    ),
    HomeDiceThemeOption(
      id: 20,
      name: 'Titânio Sombrio',
      primary: Color(0xFFCBD5E1),
      secondary: Color(0xFF64748B),
      tertiary: Color(0xFF1E293B),
    ),
  ];

  static HomeDiceThemeOption byId(int id) =>
      all.firstWhere((theme) => theme.id == id, orElse: () => all.first);
}
