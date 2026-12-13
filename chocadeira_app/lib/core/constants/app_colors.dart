import 'package:flutter/material.dart';

/// Design System de Cores — Chocadeira Inteligente IoT
/// Tema dark com acentos âmbar/laranja remetendo ao calor e natureza
class AppColors {
  AppColors._();

  // ── Fundo ──────────────────────────────────────────────────────────────
  static const Color background = Color(0xFF0D0F14);
  static const Color surface    = Color(0xFF161B24);
  static const Color surfaceAlt = Color(0xFF1E2533);
  static const Color border     = Color(0xFF252D3D);

  // ── Primária — Âmbar quente (remete ao calor da chocadeira) ───────────
  static const Color primary       = Color(0xFFFFAB00);
  static const Color primaryLight  = Color(0xFFFFD740);
  static const Color primaryDark   = Color(0xFFFF8F00);

  // ── Secundária — Verde esmeralda (vida / eclosão) ─────────────────────
  static const Color secondary      = Color(0xFF00E5A0);
  static const Color secondaryLight = Color(0xFF69FFCA);
  static const Color secondaryDark  = Color(0xFF00B377);

  // ── Acento Azul — IoT / conectividade ────────────────────────────────
  static const Color accent     = Color(0xFF448AFF);
  static const Color accentDark = Color(0xFF2962FF);

  // ── Status ────────────────────────────────────────────────────────────
  static const Color success  = Color(0xFF00E676);
  static const Color warning  = Color(0xFFFFD600);
  static const Color error    = Color(0xFFFF5252);
  static const Color info     = Color(0xFF40C4FF);

  // ── Temperatura — gradiente semântico ────────────────────────────────
  static const Color tempCold   = Color(0xFF40C4FF);  // abaixo do ideal
  static const Color tempIdeal  = Color(0xFF00E676);  // 37.5 – 37.8 °C
  static const Color tempWarm   = Color(0xFFFFAB00);  // levemente acima
  static const Color tempDanger = Color(0xFFFF5252);  // crítico

  // ── Texto ─────────────────────────────────────────────────────────────
  static const Color textPrimary   = Color(0xFFF0F4FF);
  static const Color textSecondary = Color(0xFF8892A4);
  static const Color textDisabled  = Color(0xFF4A5568);

  // ── Gradientes ────────────────────────────────────────────────────────
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFFF8F00), Color(0xFFFFAB00), Color(0xFFFFD740)],
    begin: Alignment.bottomLeft,
    end: Alignment.topRight,
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    colors: [Color(0xFF0D0F14), Color(0xFF111827)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient glassGradient = LinearGradient(
    colors: [Color(0x1AFFFFFF), Color(0x05FFFFFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ── Helpers ───────────────────────────────────────────────────────────
  static Color temperatureColor(double temp) {
    if (temp < 37.0) return tempCold;
    if (temp <= 37.5) return tempWarm;
    if (temp <= 37.8) return tempIdeal;
    if (temp <= 38.2) return tempWarm;
    return tempDanger;
  }

  static Color humidityColor(double humidity) {
    if (humidity < 45) return tempDanger;
    if (humidity < 50) return tempWarm;
    if (humidity <= 60) return tempIdeal;
    if (humidity <= 70) return tempWarm;
    return error;
  }
}
