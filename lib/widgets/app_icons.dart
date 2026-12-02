import 'package:flutter/material.dart';

/// The single glyph vocabulary for the app.
///
/// Every icon is resolved from a stable ASCII key (extra id, category label,
/// achievement id, coupon code, tier name, notification key) so nothing in
/// `lib/data` or `lib/providers` has to depend on Flutter, and no glyph is
/// ever an emoji — those render differently per device and cannot be tinted.
class AppIcons {
  static const IconData cleaning = Icons.cleaning_services_rounded;
  static const IconData child = Icons.child_care_rounded;
  static const IconData cooking = Icons.rice_bowl_rounded;
  static const IconData elderly = Icons.elderly_rounded;
  static const IconData deepClean = Icons.auto_fix_high_rounded;
  static const IconData office = Icons.business_center_rounded;
  static const IconData laundry = Icons.local_laundry_service_rounded;
  static const IconData ironing = Icons.iron_rounded;
  static const IconData shopping = Icons.shopping_bag_rounded;
  static const IconData baby = Icons.child_friendly_rounded;
  static const IconData plants = Icons.spa_rounded;

  static const Map<String, IconData> _byCategory = {
    'تنظيف': cleaning,
    'أطفال': child,
    'اطفال': child,
    'طبخ': cooking,
    'مسنون': elderly,
    'مسني': elderly,
    'عميق': deepClean,
    'مكاتب': office,
    'غسيل': laundry,
  };

  static const Map<String, IconData> _byExtraId = {
    'deep': deepClean,
    'laundry': laundry,
    'iron': ironing,
    'cooking': cooking,
    'baby': baby,
    'shopping': shopping,
    'elderly': elderly,
    'plants': plants,
  };

  /// الشارات تُعرَّف بمعرّفها الثابت وحده؛ النص العربي يبقى في طبقة البيانات
  /// بلا أي اعتماد على Flutter.
  static const Map<String, IconData> _byAchievement = {
    'first_booking': Icons.military_tech_rounded,
    'three_bookings': Icons.local_fire_department_rounded,
    'reviewer': Icons.star_rounded,
    'saver': Icons.savings_rounded,
    'collector': Icons.favorite_rounded,
    'loyal': Icons.emoji_events_rounded,
    'planner': Icons.place_rounded,
  };

  static const Map<String, IconData> _byCouponCode = {
    'SERVI50': Icons.celebration_rounded,
    'SERVI15': Icons.payments_rounded,
    'SHAHRI10': Icons.event_rounded,
  };

  static const Map<String, IconData> _byTier = {
    'bronze': Icons.emoji_events_rounded,
    'silver': Icons.military_tech_rounded,
    'gold': Icons.workspace_premium_rounded,
  };

  /// مفاتيح سجلّ التدقيق ASCII ثابتة، تتحوّل هنا إلى glyph واحد.
  static const Map<String, IconData> _byAuditKey = {
    'pin': Icons.push_pin_rounded,
    'cancel': Icons.close_rounded,
    'done': Icons.check_circle_rounded,
    'lock': Icons.lock_rounded,
    'unlock': Icons.lock_open_rounded,
    'start': Icons.rocket_launch_rounded,
    'sos': Icons.sos_rounded,
    'star': Icons.star_rounded,
    'person': Icons.person_rounded,
    'ticket': Icons.confirmation_number_rounded,
    'money': Icons.payments_rounded,
    'building': Icons.business_center_rounded,
    'block': Icons.block_rounded,
    'delete': Icons.delete_forever_rounded,
    'login': Icons.login_rounded,
    'logout': Icons.logout_rounded,
  };

  static const Map<String, IconData> _byNotification = {
    'alarm': Icons.alarm_rounded,
    'booking': Icons.event_available_rounded,
    'dispute': Icons.gavel_rounded,
    'payment': Icons.payments_rounded,
    'offer': Icons.card_giftcard_rounded,
    'sos': Icons.sos_rounded,
    'support': Icons.support_agent_rounded,
  };

  static const Map<String, IconData> _byQuickAction = {
    'offers': Icons.savings_rounded,
    'deepClean': deepClean,
    'child': child,
    'cooking': cooking,
    'monthly': Icons.event_repeat_rounded,
    'topRated': Icons.star_rounded,
  };

  /// Falls back to a neutral service glyph so an unknown server label never
  /// collapses into an empty box.
  static IconData category(String label) =>
      _byCategory[label.trim()] ?? cleaning;

  static IconData extra(String id) => _byExtraId[id] ?? cleaning;

  static IconData achievement(String id) =>
      _byAchievement[id] ?? Icons.emoji_events_rounded;

  static IconData coupon(String code) =>
      _byCouponCode[code] ?? Icons.card_giftcard_rounded;

  static IconData tier(String name) =>
      _byTier[name] ?? Icons.emoji_events_rounded;

  static IconData audit(String key) =>
      _byAuditKey[key] ?? Icons.article_rounded;

  static IconData quickAction(String key) =>
      _byQuickAction[key] ?? Icons.auto_awesome_rounded;

  static IconData notification(String key) =>
      _byNotification[key] ?? Icons.notifications_rounded;
}
