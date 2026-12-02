import 'package:flutter/material.dart';

enum FeedbackType { success, error, info }

void appSnack(
  BuildContext context,
  String message, {
  FeedbackType type = FeedbackType.info,
}) {
  final colors = switch (type) {
    FeedbackType.success => const Color(0xFF16A34A),
    FeedbackType.error => const Color(0xFFEF4444),
    FeedbackType.info => null,
  };
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    ),
  );
}
