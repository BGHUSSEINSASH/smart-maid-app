import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../core/api/api_client.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';
import '../data/repository.dart';
import '../providers/currency_provider.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

/// كشف العاملة لشهر واحد، مقروءاً من `GET /settlements/<month>`.
///
/// الخادم يحسب الأرقام من الحجوزات المكتملة فعلاً، فالشاشة تعرض ما يرسله
/// ولو كان أصفاراً، وتسمّي ذلك «لا مهام مكتملة» بدل تزيينه. الطلب يتطلب
/// دور العاملة، ورسالة الرفض العربية تظهر كما جاءت من الخادم.
class StatementScreen extends ConsumerStatefulWidget {
  final String month;

  const StatementScreen({super.key, required this.month});

  @override
  ConsumerState<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends ConsumerState<StatementScreen> {
  SettlementRecord? _record;
  AsyncPhase _phase = AsyncPhase.loading;
  String _errorText = '';
  bool _exporting = false;

  bool get _validMonth => RegExp(r'^\d{4}-\d{2}$').hasMatch(widget.month);

  /// اسم الشهر العراقي من رقمه، والمصدر الخام عند صيغة غير متوقعة.
  String get _monthLabel => iraqiMonthPeriod(widget.month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_validMonth) {
      setState(() {
        _phase = AsyncPhase.error;
        _errorText = 'صيغة الشهر غير صحيحة، المطلوب مثل 2026-10.';
      });
      return;
    }
    setState(() {
      _phase = AsyncPhase.loading;
      _errorText = '';
    });
    try {
      final res = await ApiClient.get('/settlements/${widget.month}');
      if (!mounted) return;
      final record = SettlementRecord.fromJson(res);
      setState(() {
        _record = record;
        // صفر مهام ليس خطأ ولا فراغاً في المسار: الكشف يُعرض كما هو.
        _phase = AsyncPhase.ready;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = AsyncPhase.error;
        _errorText = e.message;
      });
    }
  }

  Future<void> _exportPdf() async {
    final record = _record;
    if (record == null) return;
    Haptics.medium();
    setState(() => _exporting = true);
    try {
      final path = await _buildPdf(record);
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path)],
          subject: 'كشف ${iraqiMonthPeriod(record.month)}',
        ),
      );
    } catch (_) {
      if (!mounted) return;
      _snack('تعذر إنشاء ملف الكشف', AppColors.error);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _snack(String message, Color color) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // ── توليد PDF ────────────────────────────────────────────────────

  /// الخط العربي المضمّن هو ما يجعل الحروف المتصلة تتشكّل صحيحاً؛ وحين
  /// يفشل تحميله تُكتب المستندة بتسميات إنجليزية بدل إخراج عربيتها مكسّرة.
  Future<pw.Font?> _arabicFont() async {
    try {
      final bytes = await rootBundle.load('assets/fonts/Cairo-Variable.ttf');
      return pw.Font.ttf(bytes);
    } catch (_) {
      return null;
    }
  }

  /// المبالغ بالدولار من الخادم، والدينار يُشتق من نفس تنسيق التطبيق حتى
  /// لا يكون هناك سعر تحويل ثانٍ في هذه الشاشة.
  static String _usdText(double value) => AppCurrency.usd.format(value);

  static String _iqdText(double value) =>
      AppCurrency.iqd.format(value).split(' ').first;

  Future<String> _buildPdf(SettlementRecord record) async {
    final font = await _arabicFont();
    final arabic = font != null;
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: font, bold: font),
    );

    String t(String ar, String en) => arabic ? ar : en;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => pw.Directionality(
          textDirection: arabic ? pw.TextDirection.rtl : pw.TextDirection.ltr,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        t('Servi', 'Shagalti'),
                        style: pw.TextStyle(
                          fontSize: 24,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#4F46E5'),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        t('كشف الأرباح الشهري', 'Monthly earnings statement'),
                        style: const pw.TextStyle(
                          fontSize: 12,
                          color: PdfColors.grey,
                        ),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        t('الشهر', 'Month'),
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        arabic ? _monthLabel : record.month,
                        style: pw.TextStyle(
                          fontSize: 15,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 22),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F3F0FF'),
                  borderRadius: pw.BorderRadius.circular(10),
                ),
                child: pw.Text(
                  arabic ? 'الفترة: $_monthLabel' : 'Period: ${record.month}',
                  style: const pw.TextStyle(fontSize: 11),
                ),
              ),
              pw.SizedBox(height: 18),
              pw.Table(
                children: [
                  _pdfRow(
                    t('إجمالي الأرباح', 'Total earnings'),
                    '${_usdText(record.totalEarnings)}  /  '
                    '${_iqdText(record.totalEarnings)} IQD',
                  ),
                  _pdfRow(
                    t('عمولة المنصة', 'Platform fee'),
                    '${_usdText(record.platformFee)}  /  '
                    '${_iqdText(record.platformFee)} IQD',
                  ),
                  _pdfRow(
                    t('صافي المستحق', 'Net payout'),
                    '${_usdText(record.netPayout)}  /  '
                    '${_iqdText(record.netPayout)} IQD',
                    bold: true,
                  ),
                  _pdfRow(
                    t('عدد المهام المكتملة', 'Completed bookings'),
                    '${record.bookingsCount}',
                  ),
                  _pdfRow(
                    t('حالة التسوية', 'Settlement status'),
                    record.settled
                        ? t('مسدّدة', 'Settled')
                        : t('قيد التحضير', 'Pending'),
                  ),
                ],
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                arabic
                    ? 'الأرقام محسوبة من الحجوزات المكتملة على خادم Servi، '
                          'والدولار هو الأصل والدينار وجه عرض فقط.'
                    : 'Figures are computed from completed bookings on the '
                          'Shagalti server. Amounts are stored in USD; the IQD '
                          'column is the app display conversion.',
                style: const pw.TextStyle(
                  fontSize: 9.5,
                  color: PdfColors.grey600,
                ),
              ),
              pw.Spacer(),
              pw.Text(
                arabic
                    ? 'صدر هذا الكشف من تطبيق Servi بتاريخ '
                          '${_generatedLabel()}'
                    : 'Generated from the Shagalti app on '
                          '${_generatedLabel()}',
                style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey),
              ),
            ],
          ),
        ),
      ),
    );

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/statement_${record.month}.pdf');
    await file.writeAsBytes(await doc.save());
    return file.path;
  }

  static String _generatedLabel() => iraqiDayMonthYear(DateTime.now());

  static pw.TableRow _pdfRow(String label, String value, {bool bold = false}) {
    return pw.TableRow(
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300)),
      ),
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 7),
          child: pw.Text(
            label,
            style: pw.TextStyle(
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 7),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── الواجهة ───────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(currencyProvider);
    final record = _record;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _validMonth ? 'كشف $_monthLabel' : 'الكشف الشهري',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: AsyncStateView(
          phase: _phase,
          onRetry: _load,
          // الكشف يُحسب على الخادم لحظة الطلب؛ إعادة فتح الشاشة ليست تحديثة،
          // فالسحب هو الطريق الوحيد لإعادة الحساب.
          onRefresh: _load,
          errorTitle: 'تعذّر تحميل الكشف',
          errorSubtitle: _errorText.isEmpty
              ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
              : _errorText,
          emptyIcon: Icons.receipt_long_rounded,
          emptyTitle: 'لا كشف لهذا الشهر',
          emptySubtitle: 'لم تُسجَّل تسوية للشهر المطلوب على الخادم',
          child: record == null
              ? const SizedBox.shrink()
              : _StatementBody(
                  record: record,
                  monthLabel: _monthLabel,
                  currency: currency,
                ),
        ),
      ),
      bottomNavigationBar: record == null
          ? null
          : Container(
              decoration: BoxDecoration(
                color: context.surface,
                border: Border(top: BorderSide(color: context.stroke)),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                  child: SizedBox(
                    height: 52,
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _exporting ? null : _exportPdf,
                      icon: _exporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.picture_as_pdf_rounded, size: 19),
                      label: Text(
                        _exporting ? 'جارٍ التجهيز...' : 'تنزيل الكشف PDF',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _StatementBody extends StatelessWidget {
  final SettlementRecord record;
  final String monthLabel;
  final AppCurrency currency;

  const _StatementBody({
    required this.record,
    required this.monthLabel,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      children: [
        Reveal(
          index: 0,
          child: _HeroCard(
            record: record,
            monthLabel: monthLabel,
            currency: currency,
          ),
        ),
        const SizedBox(height: 16),
        Reveal(
          index: 1,
          child: Text(
            'التفصيل',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: context.ink,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Reveal(
          index: 2,
          child: SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                _BreakdownRow(
                  label: 'إجمالي الأرباح',
                  amount: record.totalEarnings,
                  currency: currency,
                ),
                _BreakdownRow(
                  label: 'عمولة المنصة',
                  amount: record.platformFee,
                  currency: currency,
                  tone: AppColors.error,
                ),
                _BreakdownRow(
                  label: 'صافي المستحق',
                  amount: record.netPayout,
                  currency: currency,
                  emphasize: true,
                ),
                _CountRow(record: record),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Reveal(index: 3, child: _NoteCard(record: record)),
        const SizedBox(height: 14),
        Reveal(index: 4, child: _FooterNote(monthLabel: monthLabel)),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  final SettlementRecord record;
  final String monthLabel;
  final AppCurrency currency;

  const _HeroCard({
    required this.record,
    required this.monthLabel,
    required this.currency,
  });

  /// العملة المعروضة هي اختيار المستخدم، والسطر الثاني يُظهر الأخرى من نفس
  /// مصدر التطبيق (`AppCurrency.format`) بلا سعر تحويل مكرر هنا.
  String get _other {
    final usd = AppCurrency.usd.format(record.netPayout);
    final iqd = AppCurrency.iqd.format(record.netPayout);
    return currency == AppCurrency.iqd ? usd : iqd;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'صافي المستحق — $monthLabel',
            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          Text(
            currency.format(record.netPayout),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'بالعملة الثانية: $_other',
            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeroChip(label: '${record.bookingsCount} مهمة مكتملة'),
              _HeroChip(label: record.settled ? 'مسدّدة' : 'قيد التحضير'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  final String label;
  const _HeroChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// مصدر الأرقام مكتوب صراحة: كشف من الخادم لهذه الفترة، بلا إضافات محلية.
class _FooterNote extends StatelessWidget {
  final String monthLabel;

  const _FooterNote({required this.monthLabel});

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.assistant_photo_rounded,
            size: 18,
            color: AppColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'كشف $monthLabel محسوب من الحجوزات المكتملة على '
              'الخادم. الدولار هو الأصل المحفوظ، والدينار وجه عرض بنفس '
              'تحويل التطبيق.',
              style: TextStyle(
                fontSize: 12,
                height: 1.75,
                color: context.mutedText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final String label;
  final double amount;
  final AppCurrency currency;
  final Color tone;
  final bool emphasize;

  const _BreakdownRow({
    required this.label,
    required this.amount,
    required this.currency,
    this.tone = AppColors.primary,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    final other = currency == AppCurrency.iqd
        ? AppCurrency.usd.format(amount)
        : AppCurrency.iqd.format(amount);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: emphasize ? FontWeight.w900 : FontWeight.w700,
                    color: context.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'العملة الثانية: $other',
                  style: TextStyle(fontSize: 11, color: context.mutedText),
                ),
              ],
            ),
          ),
          Text(
            currency.format(amount),
            style: TextStyle(
              fontSize: emphasize ? 17 : 14.5,
              fontWeight: FontWeight.w900,
              color: tone,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountRow extends StatelessWidget {
  final SettlementRecord record;
  const _CountRow({required this.record});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'عدد المهام المكتملة',
              style: TextStyle(
                fontSize: 13,
                color: context.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Text(
            '${record.bookingsCount}',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// قراءة صريحة لحالة الكشف: صفر مهام ≠ خطأ، وعمولة تُفهم من النسبة المرسلة.
class _NoteCard extends StatelessWidget {
  final SettlementRecord record;
  const _NoteCard({required this.record});

  @override
  Widget build(BuildContext context) {
    final (icon, color, title, body) = record.bookingsCount == 0
        ? (
            Icons.hourglass_empty_rounded,
            AppColors.muted,
            'لا مهام مكتملة في هذا الشهر',
            'الأرقام بالأصفار لأنها محسوبة من الحجوزات المكتملة وحدها، '
                'وليس هناك ما يُضاف إليها هنا.',
          )
        : record.settled
        ? (
            Icons.check_circle_rounded,
            AppColors.success,
            'التسوية مسدّدة لهذا الشهر',
            'صافي المستحق بعد عمولة المنصة جاهز، وتاريخ الدفع يحدده الدعم.',
          )
        : (
            Icons.pending_actions_rounded,
            AppColors.warning,
            'الكشف قيد التحضير',
            'الحجوزات مكتملة والتسوية لم تُقفل بعد على الخادم.',
          );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.7,
                    color: context.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
