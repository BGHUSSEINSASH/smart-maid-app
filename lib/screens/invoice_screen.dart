import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ui/time_format.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../data/models.dart';
import '../widgets/app_icons.dart';
import '../providers/booking_provider.dart';
import '../providers/currency_provider.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

class InvoiceScreen extends ConsumerWidget {
  const InvoiceScreen({super.key, this.bookingId});

  /// معرّف الحجز المضغوط — حتى لا تُعرض فاتورة حجز آخر بالخطأ.
  final String? bookingId;

  BookingModel? _resolveBooking(WidgetRef ref) {
    final bookings = ref.watch(myBookingsProvider);
    // أولاً: الحجز الذي ضغط عليه المستخدم. إن لم يكن في قائمته،
    // تُعرض حالة فراغ بدل فاتورة حجزٍ آخر.
    if (bookingId != null) {
      for (final b in bookings) {
        if (b.id == bookingId) return b;
      }
      return null;
    }
    final flow = ref.watch(bookingFlowProvider);
    if (flow.bookingId != null) {
      for (final b in bookings) {
        if (b.id == flow.bookingId) return b;
      }
    }
    return bookings.isNotEmpty ? bookings.first : null;
  }

  /// تحميل خط عربي مضمّن حتى لا تُطبع الحروف العربية مربعات في PDF.
  Future<pw.Font?> _arabicFont() async {
    try {
      final bytes = await rootBundle.load('assets/fonts/Cairo-Variable.ttf');
      return pw.Font.ttf(bytes);
    } catch (_) {
      return null;
    }
  }

  Future<String> _generatePdf(BookingModel b, AppCurrency currency) async {
    final arabic = await _arabicFont();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: arabic, bold: arabic),
    );
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => pw.Directionality(
          textDirection: pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Servi',
                    style: pw.TextStyle(
                      fontSize: 26,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#4F46E5'),
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'فاتورة خدمة',
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'INV-${b.id}',
                        style: const pw.TextStyle(
                          fontSize: 11,
                          color: PdfColors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 24),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F3F0FF'),
                  borderRadius: const pw.BorderRadius.all(
                    pw.Radius.circular(10),
                  ),
                ),
                child: pw.Table(
                  children: [
                    _row('العاملة', b.workerName),
                    _row('الخدمة', b.service),
                    _row('التاريخ', iraqiDayMonthYear(b.date)),
                    _row('الوقت', b.timeSlot),
                    _row('حالة الدفع', switch (b.paymentStatus) {
                      PaymentStatus.paid => 'مدفوع',
                      PaymentStatus.held => 'محجوز',
                      _ => 'غير مدفوع',
                    }),
                  ],
                ),
              ),
              pw.SizedBox(height: 24),
              pw.Align(
                alignment: pw.Alignment.centerLeft,
                child: pw.Text(
                  'الإجمالي: ${currency.format(b.total)}',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Spacer(),
              pw.Center(
                child: pw.Text(
                  'شكراً لثقتكم بخدمات Servi',
                  style: const pw.TextStyle(
                    fontSize: 11,
                    color: PdfColors.grey,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/invoice_${b.id}.pdf');
    await file.writeAsBytes(await doc.save());
    return file.path;
  }

  static pw.TableRow _row(String k, String v) => pw.TableRow(
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300)),
    ),
    children: [
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        child: pw.Text(k, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
      ),
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        child: pw.Text(v),
      ),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    final booking = _resolveBooking(ref);

    if (booking == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('الفاتورة')),
        body: const AsyncStateView(
          phase: AsyncPhase.empty,
          emptyIcon: Icons.receipt_long_rounded,
          emptyTitle: 'لا توجد فاتورة لعرضها',
          emptySubtitle: 'افتح الفاتورة من صفحة الحجز نفسه.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('الفاتورة')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Reveal(
          index: 0,
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: context.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: context.stroke),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: context.heroSoftGradient,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        AppIcons.cleaning,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'فاتورة خدمة',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '#${booking.id}',
                          style: TextStyle(
                            fontSize: 11,
                            color: context.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _invRow(context, 'العاملة', booking.workerName),
                _invRow(context, 'الخدمة', booking.service),
                _invRow(context, 'التاريخ', iraqiDayMonthYear(booking.date)),
                _invRow(context, 'الوقت', booking.timeSlot),
                _invRow(context, 'حالة الدفع', switch (booking.paymentStatus) {
                  PaymentStatus.paid => 'مدفوع',
                  PaymentStatus.held => 'محجوز',
                  PaymentStatus.unpaid => 'غير مدفوع',
                  PaymentStatus.refunded => 'مسترد',
                }),
                const Divider(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'الإجمالي',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      currency.format(booking.total),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'شكراً لثقتك بخدمات Servi',
                    style: TextStyle(fontSize: 12, color: context.mutedText),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: () async {
                try {
                  final path = await _generatePdf(booking, currency);
                  if (context.mounted) {
                    // مشاركة الفاتورة عبر ورقة المشاركة بدل عرض المسار الخام.
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [XFile(path)],
                        subject: 'فاتورة حجز ${booking.id}',
                      ),
                    );
                  }
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('تعذر إنشاء ملف الفاتورة'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                }
              },
              icon: const Icon(Icons.share_rounded, size: 19),
              label: const Text('مشاركة الفاتورة'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _invRow(BuildContext context, String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Text(
          k,
          style: TextStyle(
            fontSize: 13,
            color: context.mutedText,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
