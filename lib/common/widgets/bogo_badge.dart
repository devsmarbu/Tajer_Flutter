import 'package:flutter/material.dart';

/// Backend ribbon for a buy-one-get-one offer.
///
/// ```json
/// "bogoRibbon": {
///   "badge_name": "Buy 1 Get 1 Free",
///   "badge_color": "#FF0C0C",
///   "badge_text_color": "#FDFBFF",
///   "badge_shape_type": "1",
///   "badge_display_inside": "1"
/// }
/// ```
class BogoRibbon {
  final String? badgeName;
  final String? badgeColor;
  final String? badgeTextColor;
  final String? badgeShapeType;
  final String? badgeDisplayInside;

  const BogoRibbon({
    this.badgeName,
    this.badgeColor,
    this.badgeTextColor,
    this.badgeShapeType,
    this.badgeDisplayInside,
  });

  factory BogoRibbon.fromJson(Map<String, dynamic> json) => BogoRibbon(
        badgeName: json['badge_name']?.toString(),
        badgeColor: json['badge_color']?.toString(),
        badgeTextColor: json['badge_text_color']?.toString(),
        badgeShapeType: json['badge_shape_type']?.toString(),
        badgeDisplayInside: json['badge_display_inside']?.toString(),
      );

  static BogoRibbon? tryParse(dynamic json) {
    if (json is Map<String, dynamic>) return BogoRibbon.fromJson(json);
    if (json is Map) {
      return BogoRibbon.fromJson(Map<String, dynamic>.from(json));
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'badge_name': badgeName,
        'badge_color': badgeColor,
        'badge_text_color': badgeTextColor,
        'badge_shape_type': badgeShapeType,
        'badge_display_inside': badgeDisplayInside,
      };
}

/// Compact “Buy 1 Get 1 Free” chip shown under the price.
///
/// Background and text color come from [ribbon]. Without ribbon colors the
/// chip stays black with white text.
class BogoBadge extends StatelessWidget {
  final String? label;
  final BogoRibbon? ribbon;
  final EdgeInsetsGeometry padding;
  final double fontSize;

  const BogoBadge({
    super.key,
    required this.label,
    this.ribbon,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    this.fontSize = 10,
  });

  @override
  Widget build(BuildContext context) {
    final ribbonName = (ribbon?.badgeName ?? '').trim();
    final text = ribbonName.isNotEmpty ? ribbonName : (label ?? '').trim();
    if (text.isEmpty) return const SizedBox.shrink();

    final background = _parseHex(ribbon?.badgeColor) ?? Colors.black;
    final foreground = _parseHex(ribbon?.badgeTextColor) ?? Colors.white;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: foreground,
          fontSize: fontSize,
          fontFamily: 'Nunito',
          fontWeight: FontWeight.w700,
          height: 1.1,
        ),
      ),
    );
  }

  Color? _parseHex(String? raw) {
    if (raw == null) return null;
    var hex = raw.trim().replaceAll('#', '');
    if (hex.isEmpty) return null;
    if (hex.length == 6) hex = 'FF$hex';
    if (hex.length != 8) return null;
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return null;
    return Color(value);
  }
}

/// Returns the ribbon name, then [bogoLabel], otherwise `"Buy N Get M Free"`
/// when [bogoFound] == `"1"` and [bogoBuyQty]/[bogoFreeQty] are positive.
String resolveBogoLabel({
  String? bogoLabel,
  String? bogoFound,
  String? bogoBuyQty,
  String? bogoFreeQty,
  BogoRibbon? bogoRibbon,
}) {
  final ribbonName = (bogoRibbon?.badgeName ?? '').trim();
  if (ribbonName.isNotEmpty) return ribbonName;
  final explicit = (bogoLabel ?? '').trim();
  if (explicit.isNotEmpty) return explicit;
  if ((bogoFound ?? '').trim() != '1') return '';

  final buy = int.tryParse((bogoBuyQty ?? '').trim()) ?? 0;
  final free = int.tryParse((bogoFreeQty ?? '').trim()) ?? 0;
  if (buy > 0 && free > 0) {
    return 'Buy $buy Get $free Free';
  }
  return '';
}

/// Formats a zero price preserving the currency prefix from [originalPrice]
/// (e.g. `"QR51"` -> `"QR0"`), or [fallbackCurrency] when [originalPrice] is
/// purely numeric.
String formatBogoZeroPrice(
  String? originalPrice, {
  String fallbackCurrency = '',
}) {
  final raw = (originalPrice ?? '').trim();
  final match = RegExp(r'^([^0-9.-]+)').firstMatch(raw);
  final prefix = match?.group(1)?.trim() ?? fallbackCurrency.trim();
  return prefix.isNotEmpty ? '${prefix}0' : '0';
}
