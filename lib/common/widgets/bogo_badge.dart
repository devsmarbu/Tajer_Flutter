import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Badge/ribbon for displaying a product's `bogoLabel`
/// (e.g. "Buy 1 Get 1 Free" or "Includes 1 free").
///
/// Renders the localized circular BOGO badge image (`bogo_en.png` / `bogo_ar.png`)
/// for Buy 1 Get 1 Free offers, and falls back to a compact text pill for
/// other labels such as `"Includes N free"`.
class BogoBadge extends StatelessWidget {
  final String? label;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final double size;

  const BogoBadge({
    super.key,
    required this.label,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    this.fontSize = 10,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    final text = (label ?? '').trim();
    if (text.isEmpty) return const SizedBox.shrink();

    final lower = text.toLowerCase();
    final isBuy1Get1 = lower == 'buy 1 get 1 free' ||
        (text.contains('اشتر') && text.contains('مجان'));

    if (isBuy1Get1) {
      final langCode = (Localizations.maybeLocaleOf(context)?.languageCode ??
              Get.locale?.languageCode ??
              'en')
          .toLowerCase();
      final assetPath = langCode == 'ar'
          ? 'assets/images/bogo_ar.png'
          : 'assets/images/bogo_en.png';

      return Image.asset(
        assetPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
      );
    }

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white,
          fontSize: fontSize,
          fontFamily: 'Nunito',
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Returns [bogoLabel] if non-empty, otherwise builds `"Buy N Get M Free"`
/// when [bogoFound] == `"1"` and [bogoBuyQty]/[bogoFreeQty] are positive.
String resolveBogoLabel({
  String? bogoLabel,
  String? bogoFound,
  String? bogoBuyQty,
  String? bogoFreeQty,
}) {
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
