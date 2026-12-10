import 'package:flutter/material.dart';

/// Compact badge/ribbon for displaying a product's `bogoLabel`
/// (e.g. "Buy 1 Get 1 Free" or "Includes 1 free").
class BogoBadge extends StatelessWidget {
  final String? label;
  final EdgeInsetsGeometry padding;
  final double fontSize;

  const BogoBadge({
    super.key,
    required this.label,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    this.fontSize = 10,
  });

  @override
  Widget build(BuildContext context) {
    final text = (label ?? '').trim();
    if (text.isEmpty) return const SizedBox.shrink();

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
