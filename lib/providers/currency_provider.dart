import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/storage/local_store.dart';

enum AppCurrency { usd, iqd }

/// تحويل ثابت بالسعر الرسمي لدى البنك المركزي العراقي.
/// الأرقام في كل التطبيق مخزونة بالدولار، والعملة وجه عرض فقط.
const double _kIqdPerUsd = 1320.0;

/// الدينار لا يملك فئة أقل من 500، لذا يُقرَّب المعروض إلى أقرب 500
/// بدل 15,840 التي لا يمكن دفعها فعلياً.
const int _kIqdRounding = 500;

extension CurrencyX on AppCurrency {
  String format(double usdAmount) {
    switch (this) {
      case AppCurrency.usd:
        return '\$${usdAmount.toStringAsFixed(0)}';
      case AppCurrency.iqd:
        final iqd =
            ((usdAmount * _kIqdPerUsd) / _kIqdRounding).round() * _kIqdRounding;
        return '${_commify(iqd)} د.ع';
    }
  }

  String get label =>
      this == AppCurrency.iqd ? 'دينار عراقي (د.ع)' : 'دولار أمريكي (\$)';
  String get symbol => this == AppCurrency.iqd ? 'د.ع' : '\$';
  String get code => this == AppCurrency.iqd ? 'IQD' : 'USD';
}

String _commify(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i != 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

class CurrencyNotifier extends StateNotifier<AppCurrency> {
  CurrencyNotifier()
    : super(
        LocalStore.currencyCodeCache == 'usd'
            ? AppCurrency.usd
            : AppCurrency.iqd,
      );
  void set(AppCurrency c) {
    state = c;
    LocalStore.persistCurrency(c == AppCurrency.usd ? 'usd' : 'iqd');
  }

  void toggle() =>
      set(state == AppCurrency.usd ? AppCurrency.iqd : AppCurrency.usd);
}

final currencyProvider = StateNotifierProvider<CurrencyNotifier, AppCurrency>(
  (ref) => CurrencyNotifier(),
);
