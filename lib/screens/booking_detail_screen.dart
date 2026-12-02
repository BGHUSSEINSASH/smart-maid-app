import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ui/time_format.dart';
import '../core/ui/feedback.dart';
import '../core/api/api_client.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/adaptive.dart';
import '../data/catalog.dart';
import '../data/models.dart';
import '../providers/booking_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/holidays_provider.dart';
import '../widgets/app_image.dart';
import '../widgets/app_sheet.dart';
import '../widgets/dispute_sheet.dart';
import '../widgets/holiday_note.dart';
import 'booking_screen.dart';
import 'conversation_screen.dart';
import 'invoice_screen.dart';
import 'payment_screen.dart';
import 'active_booking_screen.dart';

class BookingDetailScreen extends ConsumerStatefulWidget {
  final BookingModel booking;
  const BookingDetailScreen({super.key, required this.booking});

  @override
  ConsumerState<BookingDetailScreen> createState() =>
      _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
  BookingModel? _live;
  _EscrowInfo? _escrow;

  BookingModel get b => _live ?? widget.booking;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sync();
      _loadEscrow();
    });
  }

  /// حالة الحجز الضامن: لا تظهر أي بطاقة إلا حين يؤكد الخادم أن المال
  /// موقوف أو حُرر فعلاً — حالة المال لا تُخمَّن.
  Future<void> _loadEscrow() async {
    try {
      final res = await ApiClient.get('/escrow/booking/${widget.booking.id}');
      final status = res['status']?.toString() ?? 'none';
      if (status == 'none' || !mounted) return;
      setState(() {
        _escrow = _EscrowInfo(
          status: status,
          amount: (res['amount'] as num?)?.toDouble() ?? 0,
          heldAt:
              DateTime.tryParse(res['heldAt']?.toString() ?? '') ??
              DateTime.now(),
          releasedAt: DateTime.tryParse(res['releasedAt']?.toString() ?? ''),
        );
      });
    } on ApiException {
      // 403 للعامل و404 للحجز غير الموجود: الصمت هنا أدق من ادّعاء حالة.
    }
  }

  void _sync() {
    final list = ref.read(myBookingsProvider);
    final found = list.where((x) => x.id == widget.booking.id).firstOrNull;
    if (found != null && mounted) setState(() => _live = found);
  }

  void _cancelFlow() {
    String? reason;
    const reasons = [
      'تغيرت خططي',
      'حجزت عن طريق الخطأ',
      'السعر غير مناسب',
      'وجدت بديلاً',
      'سبب آخر',
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('إلغاء الحجز'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('ما سبب الإلغاء؟ يساعدنا في التحسين.'),
              const SizedBox(height: 10),
              RadioGroup<String>(
                groupValue: reason,
                onChanged: (v) => setDialog(() => reason = v),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final r in reasons)
                      RadioListTile<String>(
                        value: r,
                        dense: true,
                        activeColor: AppColors.primary,
                        title: Text(r, style: const TextStyle(fontSize: 13.5)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('رجوع'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                minimumSize: const Size(0, 42),
              ),
              onPressed: reason == null
                  ? null
                  : () async {
                      // الإلغاء يُسجَّل على الخادم ليصل للعاملة ويُطبَّق
                      // شرط الـ 24 ساعة هناك (X1).
                      final messenger = ScaffoldMessenger.of(context);
                      try {
                        await ApiClient.patch('/bookings/${b.id}/cancel', {});
                      } on ApiException catch (e) {
                        if (ctx.mounted) Navigator.pop(ctx);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              e.statusCode == 409
                                  ? 'الإلغاء المجاني متاح حتى 24 ساعة قبل الموعد. الإلغاء الأقرب يحتاج مراجعة الدعم.'
                                  : e.message,
                            ),
                            backgroundColor: AppColors.error,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        return;
                      }
                      if (!mounted) return;
                      ref.read(myBookingsProvider.notifier).cancelBooking(b.id);
                      final list = ref.read(myBookingsProvider);
                      final updated = list
                          .where((x) => x.id == b.id)
                          .firstOrNull!
                          .copyWith(cancelReason: reason);
                      ref
                          .read(myBookingsProvider.notifier)
                          .updateBooking(updated);
                      if (ctx.mounted) Navigator.pop(ctx);
                      setState(() => _live = updated);
                      // إعادة جلب الحجوزات من الخادم بعد الإلغاء.
                      await refreshBookings(ref);
                    },
              child: const Text('تأكيد الإلغاء'),
            ),
          ],
        ),
      ),
    );
  }

  /// الموعد الجديد يُحفظ على الخادم قبل أي رسالة نجاح: تغيير محلي وحده
  /// يُبقي العاملة على موعدها القديم ويرى العميل موعداً لا وجود له.
  Future<void> _reschedule() async {
    Haptics.light();
    final scheduled = await showAppSheet<DateTime>(
      context: context,
      title: 'إعادة جدولة الحجز',
      subtitle:
          'الموعد الجديد يُحفظ على الخادم ويصل للعاملة، وتأكيد العاملة مطلوب '
          'من جديد لأنّها قبلت موعداً آخر.',
      builder: (_) => _RescheduleSheet(bookingId: b.id, current: b.date),
    );
    if (scheduled == null || !mounted) return;
    await refreshBookings(ref);
    if (!mounted) return;
    _sync();
    appSnack(
      context,
      'حُفظ موعدك الجديد: ${iraqiDateTime(scheduled)}',
      type: FeedbackType.success,
    );
  }

  void _openChat() {
    // المحادثة مرتبطة بحجز معيّن على الخادم — لا محادثة «وهمية» قبل الحجز.
    AppNav.push(
      context,
      ConversationScreen(
        bookingId: b.id,
        title: b.workerName,
        avatarUrl: b.workerImage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(currencyProvider);
    final steps = const [
      BookingStatus.pending,
      BookingStatus.confirmed,
      BookingStatus.inProgress,
      BookingStatus.completed,
    ];
    final currentIdx = b.status == BookingStatus.cancelled
        ? -1
        : steps.indexOf(b.status);

    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(title: const Text('تفاصيل الحجز')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                AppAvatar(url: b.workerImage, radius: 28, label: b.workerName),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.workerName,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: context.ink,
                        ),
                      ),
                      Text(
                        b.service,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'مراسلة العاملة',
                  onPressed: _openChat,
                  icon: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // الكود من الخادم لا من معادلة محلية: العاملة تُدخِله والخادم يقارنه.
          // لحساب العاملة يصل فارغاً فتختفي البطاقة — وهي لا يجب أن تراه أصلاً.
          // يظهر بمجرد القبول: العاملة تسأل عنه عند الباب لا بعد أن يضيع وقتها.
          if ((b.status == BookingStatus.confirmed ||
                  b.status == BookingStatus.inProgress) &&
              b.completionCode.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: AppColors.savingsGradient,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.pin_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'كود إنهاء المهمة — شاركيه مع العاملة عند الانتهاء:',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  Text(
                    b.completionCode,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (b.status == BookingStatus.cancelled) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.cancel_rounded, color: AppColors.error),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      b.cancelReason.isEmpty
                          ? 'تم إلغاء هذا الحجز'
                          : 'سبب الإلغاء: ${b.cancelReason}',
                      style: TextStyle(color: context.ink, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ] else
            SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'حالة الحجز',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...List.generate(steps.length, (i) {
                    final done = i <= currentIdx;
                    final isLast = i == steps.length - 1;
                    return IntrinsicHeight(
                      child: Row(
                        children: [
                          Column(
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: done
                                      ? AppColors.primary
                                      : context.stroke,
                                ),
                                child: done
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              if (!isLast)
                                Expanded(
                                  child: Container(
                                    width: 2.5,
                                    color: i < currentIdx
                                        ? AppColors.primary
                                        : context.stroke,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Padding(
                            padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
                            child: Text(
                              switch (steps[i]) {
                                BookingStatus.pending => 'بانتظار التأكيد',
                                BookingStatus.confirmed => 'مؤكد',
                                BookingStatus.inProgress => 'جارٍ التنفيذ',
                                BookingStatus.completed => 'مكتمل',
                                BookingStatus.cancelled => 'ملغى',
                              },
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: done
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: done ? context.ink : context.mutedText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          const SizedBox(height: 16),
          SurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                _row(
                  context,
                  Icons.calendar_month_rounded,
                  'التاريخ',
                  iraqiWeekdayFullDate(b.date),
                ),
                _row(context, Icons.schedule_rounded, 'الوقت', b.timeSlot),
                _row(context, Icons.badge_rounded, 'نوع التعاقد', b.service),
                if (b.notes.isNotEmpty)
                  _row(
                    context,
                    Icons.sticky_note_2_rounded,
                    'ملاحظاتك',
                    b.notes,
                  ),
                if (b.expressFee)
                  _row(
                    context,
                    Icons.speed_rounded,
                    'خدمة سريعة',
                    '+${currency.format(BookingFlowState.expressFeeUsd)}',
                  ),
                if (b.needTools)
                  _row(
                    context,
                    Icons.build_rounded,
                    'أدوات التنظيف',
                    '+${currency.format(BookingFlowState.toolsFeeUsd)}',
                  ),
                const Divider(height: 22),
                Row(
                  children: [
                    Text(
                      'الإجمالي',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      currency.format(b.total),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      'حالة الدفع',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.mutedText,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      switch (b.paymentStatus) {
                        PaymentStatus.paid => 'مدفوع',
                        PaymentStatus.held => 'محجوز',
                        PaymentStatus.unpaid => 'غير مدفوع',
                        PaymentStatus.refunded => 'مسترد',
                      },
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: b.paymentStatus == PaymentStatus.paid
                            ? AppColors.success
                            : b.paymentStatus == PaymentStatus.held
                            ? AppColors.warning
                            : AppColors.muted,
                      ),
                    ),
                  ],
                ),
                if (_escrow case final hold?)
                  _EscrowCard(info: hold, currency: currency),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (b.beforeAfterPhotos.isNotEmpty) ...[
            SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.camera_alt_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'صور قبل/بعد',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: context.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 100,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: b.beforeAfterPhotos.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            b.beforeAfterPhotos[i],
                            width: 120,
                            height: 100,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              width: 120,
                              height: 100,
                              color: AppColors.stroke,
                              child: const Icon(
                                Icons.image_outlined,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (b.paymentStatus == PaymentStatus.unpaid &&
                  b.status != BookingStatus.cancelled)
                _Action(
                  label: 'تفاصيل الدفع',
                  icon: Icons.payments_rounded,
                  filled: true,
                  onTap: () =>
                      AppNav.push(context, PaymentScreen(bookingId: b.id)),
                ),
              if (b.status == BookingStatus.inProgress) ...[
                _Action(
                  label: 'تتبع العاملة',
                  icon: Icons.location_on_rounded,
                  filled: true,
                  onTap: () =>
                      AppNav.push(context, ActiveBookingScreen(booking: b)),
                ),
                _Action(
                  label: 'الفاتورة',
                  icon: Icons.receipt_long_rounded,
                  onTap: () =>
                      AppNav.push(context, InvoiceScreen(bookingId: b.id)),
                ),
              ],
              if (b.status == BookingStatus.confirmed) ...[
                _Action(
                  label: 'إعادة جدولة',
                  icon: Icons.event_repeat_rounded,
                  onTap: _reschedule,
                ),
                _Action(
                  label: 'الفاتورة',
                  icon: Icons.receipt_long_rounded,
                  onTap: () =>
                      AppNav.push(context, InvoiceScreen(bookingId: b.id)),
                ),
                _Action(
                  label: 'إلغاء الحجز',
                  icon: Icons.cancel_outlined,
                  danger: true,
                  onTap: _cancelFlow,
                ),
              ],
              if (b.status == BookingStatus.completed) ...[
                _Action(
                  label: 'الفاتورة',
                  icon: Icons.receipt_long_rounded,
                  onTap: () =>
                      AppNav.push(context, InvoiceScreen(bookingId: b.id)),
                ),
                _Action(
                  label: 'فتح نزاع',
                  icon: Icons.gavel_rounded,
                  danger: true,
                  onTap: () => openDisputeSheet(context, bookingId: b.id),
                ),
                _Action(
                  label: 'احجز مجدداً',
                  icon: Icons.replay_rounded,
                  filled: true,
                  onTap: () {
                    final flow = ref.read(bookingFlowProvider.notifier);
                    flow.reset();
                    final w = Catalog.byId(b.workerId);
                    if (w != null) flow.selectWorker(w);
                    AppNav.push(context, const BookingScreen());
                  },
                ),
              ],
              if (b.status == BookingStatus.cancelled)
                _Action(
                  label: 'احجز مجدداً',
                  icon: Icons.replay_rounded,
                  filled: true,
                  onTap: () {
                    final flow = ref.read(bookingFlowProvider.notifier);
                    flow.reset();
                    final w = Catalog.byId(b.workerId);
                    if (w != null) flow.selectWorker(w);
                    AppNav.push(context, const BookingScreen());
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(k, style: TextStyle(fontSize: 12.5, color: context.mutedText)),
          const Spacer(),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;
  final bool danger;

  const _Action({
    required this.label,
    required this.icon,
    required this.onTap,
    this.filled = false,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.error : AppColors.primary;
    return filled
        ? ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: color,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            onPressed: onTap,
            icon: Icon(icon, size: 17),
            label: Text(label, style: const TextStyle(fontSize: 13)),
          )
        : OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              side: BorderSide(color: color.withValues(alpha: 0.5)),
            ),
            onPressed: onTap,
            icon: Icon(icon, size: 17),
            label: Text(label, style: const TextStyle(fontSize: 13)),
          );
  }
}

/// ما يُرجعه `GET /escrow/booking/:id` — حالة مال حقيقية يملكها الخادم.
class _EscrowInfo {
  final String status;
  final double amount;
  final DateTime heldAt;
  final DateTime? releasedAt;

  const _EscrowInfo({
    required this.status,
    required this.amount,
    required this.heldAt,
    this.releasedAt,
  });
}

class _EscrowCard extends StatelessWidget {
  final _EscrowInfo info;
  final AppCurrency currency;
  const _EscrowCard({required this.info, required this.currency});

  @override
  Widget build(BuildContext context) {
    final released = info.status != 'held';
    final accent = released ? AppColors.success : AppColors.warning;
    final date = iraqiDayMonthYear(info.releasedAt ?? info.heldAt);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: accent.withValues(alpha: 0.28)),
        ),
        child: Row(
          children: [
            Icon(
              released ? Icons.lock_open_rounded : Icons.lock_rounded,
              size: 15,
              color: accent,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(switch (info.status) {
                'released' =>
                  'حُرر مبلغ ${currency.format(info.amount)} للعاملة بتاريخ $date بعد انتهاء النزاع.',
                'refunded' =>
                  'أُعيد مبلغ ${currency.format(info.amount)} إليك بتاريخ $date بعد انتهاء النزاع.',
                _ =>
                  'أوقف فريق الدعم تحويل مبلغ ${currency.format(info.amount)} منذ $date ريثما يُحسم النزاع.',
              }, style: const TextStyle(fontSize: 11, height: 1.55)),
            ),
          ],
        ),
      ),
    );
  }
}

/// نافذة إعادة الجدولة: تاريخ من منتقي النظام وساعة من خانات الحجز نفسها،
/// ثم حفظ على الخادم. الخطأ يبقى داخل النافذة لأن الموعد لم يتغيّر بعد.
class _RescheduleSheet extends ConsumerStatefulWidget {
  final String bookingId;
  final DateTime current;

  const _RescheduleSheet({required this.bookingId, required this.current});

  @override
  ConsumerState<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends ConsumerState<_RescheduleSheet> {
  /// الغد أدنى تاريخ مقبول: الموعد الحالي صار اليوم أو مضى، والخادم يرفض
  /// أي تاريخ في الماضي.
  static DateTime get _minDate =>
      DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 1));

  late DateTime _date = DateUtils.dateOnly(
    widget.current.compareTo(_minDate) >= 0 ? widget.current : _minDate,
  );
  late String? _slot = Catalog.timeSlots
      .where((s) => slotHour(s) == widget.current.hour)
      .firstOrNull;
  String _error = '';
  bool _saving = false;

  Future<void> _pickDate() async {
    Haptics.light();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _minDate,
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _error = '';
    });
  }

  Future<void> _submit() async {
    final slot = _slot;
    if (slot == null) {
      setState(() => _error = 'اختر ساعة البداية من الخانات');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final scheduled = DateTime(
      _date.year,
      _date.month,
      _date.day,
      slotHour(slot),
    );
    try {
      await ApiClient.patch('/bookings/${widget.bookingId}/reschedule', {
        'scheduledFor': scheduled.toIso8601String(),
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
      return;
    }
    if (!mounted) return;
    Haptics.success();
    Navigator.pop(context, scheduled);
  }

  @override
  Widget build(BuildContext context) {
    final holiday = holidayNameFor(_date, ref.watch(holidayByDateProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'موعدك الحالي: ${iraqiDateTime(widget.current)}',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.6,
            color: context.mutedText,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _saving ? null : _pickDate,
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(iraqiWeekdayFullDate(_date)),
          ),
        ),
        if (holiday != null) ...[
          const SizedBox(height: 10),
          HolidayNote(date: _date, name: holiday),
        ],
        const SizedBox(height: 16),
        Text(
          'ساعة البداية',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: context.mutedText,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in Catalog.timeSlots)
              ChoiceChip(
                label: Text(s),
                selected: _slot == s,
                selectedColor: AppColors.primary.withValues(alpha: 0.2),
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _slot == s ? AppColors.primary : context.ink,
                ),
                onSelected: _saving
                    ? null
                    : (_) => setState(() {
                        _slot = s;
                        _error = '';
                      }),
              ),
          ],
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            _error,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.6,
              fontWeight: FontWeight.w800,
              color: AppColors.error,
            ),
          ),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _saving ? null : _submit,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.event_repeat_rounded, size: 19),
            label: Text(
              _saving ? 'جارٍ الحفظ على الخادم' : 'تأكيد الموعد الجديد',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}
