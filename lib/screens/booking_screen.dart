import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import '../core/storage/local_store.dart';
import '../core/theme/adaptive.dart';
import '../core/ui/time_format.dart';
import '../data/catalog.dart';
import '../data/iraq.dart';
import '../data/models.dart';
import '../providers/address_provider.dart';
import '../providers/booking_provider.dart';
import '../providers/currency_provider.dart';
import '../providers/holidays_provider.dart';
import '../providers/offers_provider.dart';
import '../providers/platform_provider.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_image.dart';
import '../widgets/app_sheet.dart';
import '../widgets/holiday_note.dart';
import '../widgets/motion.dart';
import 'address_screen.dart';
import 'payment_screen.dart';
import '../core/nav/app_nav.dart';

class BookingScreen extends ConsumerStatefulWidget {
  final String? workerId;
  const BookingScreen({super.key, this.workerId});

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen> {
  final _couponCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  int? _selectedDayOffset;
  bool _agreedTerms = false;
  bool _draftLoaded = false;

  static int _slotHour(String slot) {
    final hourPart = int.tryParse(slot.split(':').first) ?? 0;
    if (slot.contains('مساءً')) return hourPart == 12 ? 12 : hourPart + 12;
    if (slot.contains('ظهراً')) return 12;
    return hourPart == 12 ? 0 : hourPart;
  }

  bool _slotDisabled(String slot) {
    if ((_selectedDayOffset ?? 0) != 0) return false;
    return _slotHour(slot) <= DateTime.now().hour;
  }

  Future<void> _saveDraft() async {
    final flow = ref.read(bookingFlowProvider);
    await LocalStore.saveBookingDraft({
      'workerId': flow.worker?.id,
      'dayOffset': _selectedDayOffset,
      'timeSlot': flow.timeSlot,
      'type': flow.bookingType.index,
      'extras': flow.selectedExtras,
      'notes': _notesCtrl.text,
    });
  }

  Future<void> _restoreDraft() async {
    if (_draftLoaded) return;
    _draftLoaded = true;
    final d = await LocalStore.loadBookingDraft();
    if (d == null || !mounted) return;
    final flow = ref.read(bookingFlowProvider);
    if (flow.worker != null) return;
    final notifier = ref.read(bookingFlowProvider.notifier);
    if (d['workerId'] is String) {
      final w = Catalog.byId(d['workerId'] as String);
      if (w != null) notifier.selectWorker(w);
    }
    if (d['dayOffset'] is int) _selectedDayOffset = d['dayOffset'] as int;
    if (d['timeSlot'] is String) {
      notifier.selectTimeSlot(d['timeSlot'] as String);
    }
    if (d['type'] is int &&
        d['type'] >= 0 &&
        d['type'] < BookingType.values.length) {
      notifier.setBookingType(BookingType.values[d['type'] as int]);
    }
    if (d['extras'] is List) {
      for (final e in (d['extras'] as List)) {
        notifier.toggleExtra(e.toString());
      }
    }
    if (d['notes'] is String) _notesCtrl.text = d['notes'] as String;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    if (widget.workerId != null) {
      final w = Catalog.byId(widget.workerId!);
      if (w != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref.read(bookingFlowProvider.notifier).selectWorker(w);
          if (mounted) setState(() {});
        });
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreDraft());
    // العطل من الخادم: ما يُعلنه الإداري يظهر في الشريط، والكاش المحلي يكفي
    // حين تنقطع الشبكة. قائمة فارغة = لا عطلة معلنة، لا خطأ في الشاشة.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(holidaysProvider.notifier).load(),
    );
  }

  @override
  void dispose() {
    _couponCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAddress() async {
    final list = ref.read(addressesProvider);
    final current = ref.read(selectedAddressIdProvider);
    // القائمة قد تطول أو تُقرأ بخط كبير: السحابة الموحّدة تمرّر الجسم وتُبقي
    // زر الإدارة ظاهراً، فلا ينتهي المستخدم أمام عنوان يتيم بلا مخرج.
    final picked = await showOptionSheet<String>(
      context: context,
      title: 'اختر عنوان الخدمة',
      subtitle: 'العنوان يصل للعاملة مع تفاصيل الوصول',
      options: [
        for (final a in list)
          SheetOption<String>(
            value: a.id,
            icon: a.isDefault ? Icons.home_rounded : Icons.location_on_rounded,
            label: '${a.label} — ${a.city}',
            subtitle: a.displayLine,
            badge: a.isDefault ? 'افتراضي' : '',
            selected: a.id == current,
          ),
      ],
      emptyMessage: 'لا عنوان محفوظاً على حسابك بعد',
      footer: SizedBox(
        height: 46,
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(context);
            AppNav.push(context, const AddressScreen());
          },
          icon: const Icon(Icons.add_location_alt_rounded, size: 18),
          label: Text(list.isEmpty ? 'إضافة عنوان الآن' : 'إدارة العناوين'),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    ref.read(selectedAddressIdProvider.notifier).state = picked;
    setState(() {});
  }

  Future<void> _applyCoupon(double subtotal) async {
    final result = await ref
        .read(couponProvider.notifier)
        .apply(_couponCtrl.text, subtotal);
    if (!mounted) return;
    if (result.ok) {
      ref.read(usedCouponFlagProvider.notifier).state = true;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: result.ok ? AppColors.success : AppColors.error,
      ),
    );
    setState(() {});
  }

  Future<void> _continue() async {
    final flow = ref.read(bookingFlowProvider);
    if (flow.worker == null) {
      _toast('اختر عاملة أولاً');
      return;
    }
    if (_selectedDayOffset == null || flow.timeSlot == null) {
      _toast('حدد التاريخ والوقت المناسبين');
      return;
    }
    if (!_agreedTerms) {
      _toast('الرجاء الموافقة على شروط الحجز أولاً');
      return;
    }
    final date = DateTime.now().add(Duration(days: _selectedDayOffset!));
    ref.read(bookingFlowProvider.notifier).selectDate(date);
    final holiday = holidayNameFor(date, ref.read(holidayByDateProvider));
    final totals = ref.read(bookingTotalsProvider);
    final currency = ref.read(currencyProvider);
    // حدود القيمة نفسها التي يفرضها الخادم: أخطاء قبل التأكيد أفضل من
    // رفض بعد نقرة «تأكيد».
    final limits = ref.read(platformFlagsProvider);
    if (totals.total < limits.minimumBookingAmount) {
      _toast('أقل قيمة للحجز ${currency.format(limits.minimumBookingAmount)}');
      return;
    }
    if (totals.total > limits.maximumBookingAmount) {
      _toast(
        'أقصى قيمة للحجز ${currency.format(limits.maximumBookingAmount)} — '
        'قسّم الطلب أو تواصل مع الدعم',
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحجز'),
        content: Text(
          [
            'العاملة: ${flow.worker!.name}',
            'الموعد: ${iraqiWeekdayDayMonth(date)} — ${flow.timeSlot}',
            if (holiday != null) 'تنبيه: $holiday — عطلة رسمية معلنة',
            'التعاقد: ${flow.bookingTypeLabel}',
            'الإجمالي: ${currency.format(totals.total)}',
          ].join('\n'),
          style: const TextStyle(height: 1.7),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('تعديل'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد ومتابعة الدفع'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final result = await confirmCurrentBooking(ref);
    if (!mounted) return;
    if (!result.ok) {
      _toast(result.error ?? 'تعذر إنشاء الحجز');
      return;
    }
    await LocalStore.clearBookingDraft();
    if (!mounted) return;
    AppNav.push(context, const PaymentScreen());
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  String _dayLabel(int offset) {
    final d = DateTime.now().add(Duration(days: offset));
    if (offset == 0) return 'اليوم';
    if (offset == 1) return 'غداً';
    return kArabicWeekdays[d.weekday];
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(bookingFlowProvider);
    final totals = ref.watch(bookingTotalsProvider);
    final currency = ref.watch(currencyProvider);
    final address = ref.watch(selectedAddressProvider);
    final coupon = ref.watch(couponProvider);
    final holidaysByDate = ref.watch(holidayByDateProvider);
    final selectedDay = _selectedDayOffset == null
        ? null
        : DateTime.now().add(Duration(days: _selectedDayOffset!));
    final selectedHoliday = selectedDay == null
        ? null
        : holidayNameFor(selectedDay, holidaysByDate);

    return Scaffold(
      appBar: AppBar(title: const Text('حجز جديد')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionTitle('1. اختر العاملة'),
            const SizedBox(height: 12),
            Reveal(
              index: 0,
              child: SizedBox(
                height: 132,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: Catalog.workers.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, i) {
                    final w = Catalog.workers[i];
                    final selected = flow.worker?.id == w.id;
                    return Semantics(
                      button: true,
                      label: 'اختيار العاملة ${w.name}',
                      child: PressableScale(
                        onTap: () {
                          ref
                              .read(bookingFlowProvider.notifier)
                              .selectWorker(w);
                          _saveDraft();
                          setState(() {});
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 104,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.primary.withValues(alpha: 0.1)
                                : context.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: selected
                                  ? AppColors.primary
                                  : context.stroke,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AppAvatar(
                                url: w.imageUrl,
                                radius: 26,
                                label: w.name,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                w.name.split(' ').first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: context.ink,
                                ),
                              ),
                              Text(
                                '${currency.format(w.hourlyRate)}/س',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            _SectionTitle('2. حدد التاريخ'),
            const SizedBox(height: 12),
            Reveal(
              index: 1,
              child: SizedBox(
                height: 84,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: 14,
                  itemBuilder: (context, i) {
                    final selected = _selectedDayOffset == i;
                    final day = DateTime.now().add(Duration(days: i));
                    final dayNumber = day.day;
                    final holiday = holidayNameFor(day, holidaysByDate);
                    return Semantics(
                      button: true,
                      label:
                          'اختيار ${_dayLabel(i)} — $dayNumber'
                          '${holiday == null ? '' : '، عطلة رسمية: $holiday'}',
                      child: PressableScale(
                        onTap: () => setState(() => _selectedDayOffset = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.only(left: 10),
                          width: 72,
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.primary
                                : context.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: context.stroke),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _dayLabel(i),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white70
                                      : context.mutedText,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$dayNumber',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? Colors.white : context.ink,
                                ),
                              ),
                              // نقطة العطلة: الشاشة لا تتّسع لاسم كامل داخل
                              // خليّة 72px، والاسم يُقرأ في السطر تحت الشريط.
                              if (holiday != null) ...[
                                const SizedBox(height: 3),
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: selected
                                        ? Colors.white
                                        : AppColors.warning,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            // العطلة تُعرض ولا تُمنع: العطلة الرسمية إيقافٌ للدوائر، لا حظر
            // للعمل المنزلي في العراق. المستخدم يختار يومه وهو يعرف.
            if (selectedDay != null && selectedHoliday != null) ...[
              const SizedBox(height: 10),
              HolidayNote(date: selectedDay, name: selectedHoliday),
            ],
            _SectionTitle('3. الوقت'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: Catalog.timeSlots.map((t) {
                final disabled = _slotDisabled(t);
                return ChoiceChip(
                  label: Text(t),
                  selected: flow.timeSlot == t,
                  selectedColor: AppColors.primary.withValues(alpha: 0.2),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: disabled
                        ? context.mutedText.withValues(alpha: 0.5)
                        : flow.timeSlot == t
                        ? AppColors.primary
                        : context.ink,
                  ),
                  onSelected: disabled
                      ? null
                      : (_) {
                          ref
                              .read(bookingFlowProvider.notifier)
                              .selectTimeSlot(t);
                          _saveDraft();
                          setState(() {});
                        },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Reveal(
              index: 2,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.speed_rounded,
                      size: 22,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'خدمة سريعة',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: context.ink,
                            ),
                          ),
                          Text(
                            'وصول خلال 30 دقيقة — +${currency.format(BookingFlowState.expressFeeUsd)}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: context.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: flow.expressFee,
                      onChanged: (_) {
                        ref
                            .read(bookingFlowProvider.notifier)
                            .toggleExpressFee();
                        _saveDraft();
                        setState(() {});
                      },
                      activeThumbColor: AppColors.warning,
                    ),
                  ],
                ),
              ),
            ),
            _SectionTitle('4. نوع التعاقد'),
            const SizedBox(height: 12),
            Reveal(
              index: 3,
              child: GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.9,
                children: [
                  for (final t in BookingType.values)
                    _ContractTypeCard(
                      type: t,
                      selected: flow.bookingType == t,
                      onTap: () {
                        ref
                            .read(bookingFlowProvider.notifier)
                            .setBookingType(t);
                        _saveDraft();
                        setState(() {});
                      },
                    ),
                ],
              ),
            ),
            _SectionTitle('5. خدمات إضافية'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: Catalog.extraServices.map((e) {
                final sel = flow.selectedExtras.contains(e.id);
                return FilterChip(
                  avatar: Icon(
                    AppIcons.extra(e.id),
                    size: 18,
                    color: sel ? AppColors.primary : context.ink,
                  ),
                  label: Text(
                    '${e.name} (${currency.format(e.priceUsd)})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: sel ? AppColors.primary : context.ink,
                    ),
                  ),
                  selected: sel,
                  selectedColor: AppColors.primary.withValues(alpha: 0.15),
                  onSelected: (_) {
                    ref.read(bookingFlowProvider.notifier).toggleExtra(e.id);
                    _saveDraft();
                    setState(() {});
                  },
                );
              }).toList(),
            ),
            _SectionTitle('6. ملاحظات للعاملة'),
            const SizedBox(height: 12),
            TextField(
              controller: _notesCtrl,
              maxLines: 3,
              onChanged: (_) => _saveDraft(),
              decoration: const InputDecoration(
                hintText: 'مثال: التركيز على المطبخ، يوجد قطط في المنزل...',
              ),
            ),
            _SectionTitle('7. العنوان'),
            const SizedBox(height: 12),
            Reveal(
              index: 4,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _pickAddress,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.stroke),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: address == null
                            ? const Text(
                                'اختر العنوان',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${address.label} — ${address.city}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: context.ink,
                                    ),
                                  ),
                                  Text(
                                    address.details,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      Icon(
                        Icons.chevron_left_rounded,
                        color: context.mutedText,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _SectionTitle('8. كود خصم'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _couponCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      hintText: 'مثال: SERVI15',
                      prefixIcon: const Icon(Icons.local_offer_rounded),
                      suffixIcon: coupon != null
                          ? IconButton(
                              tooltip: 'إزالة الكوبون',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                ref.read(couponProvider.notifier).clear();
                                _couponCtrl.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: () => _applyCoupon(flow.total),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(90, 52),
                  ),
                  child: const Text('تطبيق'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Reveal(
              index: 5,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: context.heroSoftGradient,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    _SummaryRow(
                      'الأساس (${flow.bookingTypeLabel})',
                      currency.format(flow.baseTotal),
                      Colors.white,
                    ),
                    if (flow.extrasTotal > 0)
                      _SummaryRow(
                        'خدمات إضافية',
                        currency.format(flow.extrasTotal),
                        Colors.white,
                      ),
                    if (flow.expressFee)
                      _SummaryRow(
                        'خدمة سريعة',
                        '+${currency.format(BookingFlowState.expressFeeUsd)}',
                        const Color(0xFFFFF3CD),
                      ),
                    if (flow.needTools)
                      _SummaryRow(
                        'أدوات التنظيف',
                        '+${currency.format(BookingFlowState.toolsFeeUsd)}',
                        const Color(0xFFFFF3CD),
                      ),
                    if (totals.discount > 0)
                      _SummaryRow(
                        'خصم ${coupon!.code}',
                        '- ${currency.format(totals.discount)}',
                        const Color(0xFFB9F5CE),
                      ),
                    const Divider(color: Colors.white38, height: 24),
                    _SummaryRow(
                      'الإجمالي',
                      currency.format(totals.total),
                      Colors.white,
                      bold: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomSheet: Container(
        color: context.surface,
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 10,
          bottom: 10 + MediaQuery.of(context).padding.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primary,
              value: _agreedTerms,
              onChanged: (v) => setState(() => _agreedTerms = v ?? false),
              title: const Text.rich(
                TextSpan(
                  text: 'أوافق على ',
                  children: [
                    TextSpan(
                      text: 'شروط الاستخدام وسياسة الإلغاء',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextSpan(text: ' (إلغاء مجاني قبل 24 ساعة)'),
                  ],
                ),
                style: TextStyle(fontSize: 12),
              ),
            ),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _continue,
                icon: const Icon(Icons.payments_rounded, size: 20),
                label: Text('متابعة الدفع • ${currency.format(totals.total)}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String label;
  const StatusChip({super.key, required this.label});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool bold;
  const _SummaryRow(this.label, this.value, this.color, {this.bold = false});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: bold ? 15 : 13,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                color: color,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 18 : 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContractTypeCard extends StatelessWidget {
  final BookingType type;
  final bool selected;
  final VoidCallback onTap;

  const _ContractTypeCard({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  (String, String?, IconData) get _meta => switch (type) {
    BookingType.daily => ('يومي', null, Icons.today_rounded),
    BookingType.weekly => ('أسبوعي', 'وفّر 10%', Icons.date_range_rounded),
    BookingType.monthly => ('شهري', 'وفّر 20%', Icons.calendar_month_rounded),
  };

  @override
  Widget build(BuildContext context) {
    final (label, badge, icon) = _meta;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.12)
              : (isDark ? AppColors.surfaceDark : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.stroke,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: selected ? AppColors.primary : AppColors.muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: selected
                          ? AppColors.primary
                          : (isDark ? Colors.white : AppColors.textPrimary),
                    ),
                  ),
                  if (badge != null)
                    Text(
                      badge,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
