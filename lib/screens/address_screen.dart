import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../data/iraq.dart';
import '../providers/address_provider.dart';
import '../widgets/app_sheet.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

class AddressScreen extends ConsumerStatefulWidget {
  const AddressScreen({super.key});

  @override
  ConsumerState<AddressScreen> createState() => _AddressScreenState();
}

class _AddressScreenState extends ConsumerState<AddressScreen> {
  String? _notice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load();
    });
  }

  Future<void> _load() async {
    final error = await ref.read(addressProvider.notifier).load();
    if (!mounted) return;
    setState(() => _notice = error);
  }

  Future<void> _form({AddressModel? existing}) async {
    await showAppSheet<void>(
      context: context,
      title: existing == null ? 'إضافة عنوان' : 'تعديل العنوان',
      subtitle: 'العنوان العراقي المُهيكَل يصل للعاملة أسهل من سطر واحد حرّ',
      builder: (_) => _AddressSheet(existing: existing),
    );
  }

  Future<void> _delete(AddressModel a) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف العنوان'),
        content: Text('سيُحذف «${a.label}» نهائياً من حسابك.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    Haptics.medium();
    final error = await ref.read(addressProvider.notifier).remove(a.id);
    if (!mounted) return;
    setState(() => _notice = error);
  }

  Future<void> _setDefault(AddressModel a) async {
    Haptics.light();
    final error = await ref.read(addressProvider.notifier).setDefault(a.id);
    if (!mounted) return;
    setState(() => _notice = error);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(addressProvider);
    final addresses = state.list;

    final phase = state.isLoading && addresses.isEmpty
        ? AsyncPhase.loading
        : state.error != null && addresses.isEmpty
        ? AsyncPhase.error
        : addresses.isEmpty
        ? AsyncPhase.empty
        : AsyncPhase.ready;

    return Scaffold(
      appBar: AppBar(
        title: const Text('عناويني'),
        actions: [
          IconButton(
            tooltip: 'تحديث من الخادم',
            onPressed: state.isLoading ? null : _load,
            icon: const Icon(Icons.sync_rounded, size: 20),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _form(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_location_alt_rounded, size: 19),
        label: const Text('عنوان جديد'),
      ),
      body: Column(
        children: [
          if (_notice != null)
            _NoticeBar(
              text: _notice!,
              onClose: () => setState(() => _notice = null),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: AsyncStateView(
                phase: phase,
                errorTitle: 'تعذّر تحميل العناوين',
                errorSubtitle: state.error ?? 'أعد المحاولة بعد قليل.',
                onRetry: _load,
                emptyIcon: Icons.location_off_rounded,
                emptyTitle: 'لا توجد عناوين محفوظة',
                emptySubtitle:
                    'أضف عنوانك الأول ليصل مقدّم الخدمة إليه مباشرة.',
                onEmptyAction: () => _form(),
                emptyActionLabel: 'إضافة عنوان',
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
                  itemCount: addresses.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final a = addresses[i];
                    return Reveal(
                      index: i,
                      child: _AddressCard(
                        address: a,
                        isPending: a.id.startsWith('local-'),
                        onSetDefault: () => _setDefault(a),
                        onEdit: () => _form(existing: a),
                        onDelete: () => _delete(a),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.address,
    required this.isPending,
    required this.onSetDefault,
    required this.onEdit,
    required this.onDelete,
  });

  final AddressModel address;
  final bool isPending;
  final VoidCallback onSetDefault;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final a = address;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: a.isDefault ? AppColors.primary : context.stroke,
          width: a.isDefault ? 1.6 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                a.isDefault ? Icons.home_rounded : Icons.location_on_rounded,
                color: AppColors.primary,
                size: 21,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  a.label,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: context.ink,
                  ),
                ),
              ),
              if (isPending)
                const _Tag(label: 'بانتظار الشبكة', color: AppColors.warning)
              else if (a.isDefault)
                const _Tag(label: 'افتراضي', color: AppColors.primary),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            a.displayLine,
            style: TextStyle(
              fontSize: 13,
              height: 1.55,
              color: context.mutedText,
            ),
          ),
          if (a.lat != null && a.lon != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.gps_fixed_rounded,
                    size: 13,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'إحداثيات: ${a.lat!.toStringAsFixed(4)}, ${a.lon!.toStringAsFixed(4)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (!a.isDefault)
                TextButton.icon(
                  onPressed: onSetDefault,
                  icon: const Icon(Icons.star_border_rounded, size: 16),
                  label: const Text(
                    'تعيين كافتراضي',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              const Spacer(),
              IconButton(
                tooltip: 'تعديل العنوان',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              IconButton(
                tooltip: 'حذف العنوان',
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: AppColors.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// شريط تنبيه للرسائل التي لا تستحق SnackBar: شبكة منقطعة أو ردّ من الخادم.
class _NoticeBar extends StatelessWidget {
  const _NoticeBar({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.warning.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 16,
              color: AppColors.warning,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.5,
                  color: AppColors.warning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              onPressed: onClose,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 16),
              color: AppColors.warning,
            ),
          ],
        ),
      ),
    );
  }
}

/// نموذج عنوان عراقي مُهيكَل: المدينة ثم الحيّ فالشارع فالزقاق مع نقطة دالة،
/// وبحث في الخرائط يملئ وصف الوصول والإحداثيات عند توفر الشبكة.
class _AddressSheet extends ConsumerStatefulWidget {
  const _AddressSheet({this.existing});

  final AddressModel? existing;

  @override
  ConsumerState<_AddressSheet> createState() => _AddressSheetState();
}

class _AddressSheetState extends ConsumerState<_AddressSheet> {
  late final TextEditingController _labelCtrl;
  late final TextEditingController _districtCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _alleyCtrl;
  late final TextEditingController _landmarkCtrl;
  late final TextEditingController _notesCtrl;
  late String _city;
  double? _lat;
  double? _lon;

  var _results = <({String display, double lat, double lon})>[];
  String? _searchError;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _labelCtrl = TextEditingController(text: a?.label ?? '');
    // وصف الوصول لا يُعاد ملؤه إذا كان نسخة من العنوان المُهيكَل.
    _notesCtrl = TextEditingController(
      text: a != null && a.details.trim() != a.displayLine ? a.details : '',
    );
    _districtCtrl = TextEditingController(text: a?.district ?? '');
    _streetCtrl = TextEditingController(text: a?.street ?? '');
    _alleyCtrl = TextEditingController(text: a?.alley ?? '');
    _landmarkCtrl = TextEditingController(text: a?.landmark ?? '');
    _city = a != null && kIraqiCities.contains(a.city)
        ? a.city
        : kIraqiCities.first;
    _lat = a?.lat;
    _lon = a?.lon;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _districtCtrl.dispose();
    _streetCtrl.dispose();
    _alleyCtrl.dispose();
    _landmarkCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  /// سياسة OpenStreetMap تمنع البحث التلقائي أثناء الكتابة —
  /// البحث يتم عند ضغط زر البحث في لوحة المفاتيح فقط.
  Future<void> _searchOsm(String q) async {
    if (q.trim().length < 3) {
      setState(() {
        _results = [];
        _searchError = null;
      });
      return;
    }
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?format=json&limit=5&q=${Uri.encodeComponent(q.trim())}',
      );
      final res = await http
          .get(uri, headers: {'User-Agent': 'ServiApp/1.0'})
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) {
        setState(() {
          _results = [];
          _searchError = 'تعذّر البحث في الخرائط الآن. أعد المحاولة بعد قليل.';
        });
        return;
      }
      final list = jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
      setState(() {
        _results = list
            .map(
              (e) => (
                display: e['display_name'].toString(),
                lat: double.parse(e['lat'].toString()),
                lon: double.parse(e['lon'].toString()),
              ),
            )
            .toList();
        _searchError = _results.isEmpty
            ? 'لم تُسجّل الخرائط عنواناً مطابقاً. أضف اسم المدينة إلى النص.'
            : null;
      });
    } catch (_) {
      setState(() {
        _results = [];
        _searchError = 'تعذّر الاتصال بخدمة الخرائط. تحقّق من الإنترنت أولاً.';
      });
    }
  }

  Future<void> _submit() async {
    final label = _labelCtrl.text.trim();
    final structured = [
      _districtCtrl.text,
      _streetCtrl.text,
      _alleyCtrl.text,
    ].map((v) => v.trim()).where((v) => v.isNotEmpty).join(' ');
    final notes = _notesCtrl.text.trim();
    if (label.isEmpty) {
      setState(() => _error = 'اكتب وسمًا للعنوان: منزل، مكتب...');
      return;
    }
    if (structured.isEmpty && notes.isEmpty) {
      setState(() => _error = 'أدخل الحيّ أو الشارع، أو وصفاً للوصول.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final existing = widget.existing;
    final error = await ref
        .read(addressProvider.notifier)
        .save(
          AddressModel(
            id: existing?.id ?? '',
            label: label,
            city: _city,
            details: notes,
            district: _districtCtrl.text.trim(),
            street: _streetCtrl.text.trim(),
            alley: _alleyCtrl.text.trim(),
            landmark: _landmarkCtrl.text.trim(),
            isDefault: existing?.isDefault ?? false,
            lat: _lat,
            lon: _lon,
          ),
        );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    Haptics.success();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _city == kIraqiCities.first
        ? kBaghdadDistricts
        : kOtherDistricts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _labelCtrl,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'الوسم (منزل، مكتب...)',
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _city,
          decoration: const InputDecoration(labelText: 'المدينة'),
          items: [
            for (final c in kIraqiCities)
              DropdownMenuItem(value: c, child: Text(c)),
          ],
          onChanged: (v) => setState(() => _city = v ?? _city),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _districtCtrl,
          maxLength: 60,
          decoration: InputDecoration(
            labelText: 'الحيّ أو المنطقة',
            counterText: '',
            suffixIcon: PopupMenuButton<String>(
              tooltip: 'أحياء مقترحة',
              icon: const Icon(Icons.expand_more_rounded),
              onSelected: (v) => setState(() => _districtCtrl.text = v),
              itemBuilder: (_) => [
                for (final d in suggestions.take(12))
                  PopupMenuItem(value: d, child: Text(d)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _streetCtrl,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'الشارع',
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _alleyCtrl,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'الزقاق',
                  counterText: '',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _landmarkCtrl,
          maxLength: 120,
          decoration: const InputDecoration(
            labelText: 'أقرب نقطة دالة (مسجد، مستشفى، مدرسة)',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notesCtrl,
          maxLines: 2,
          textInputAction: TextInputAction.search,
          onSubmitted: _searchOsm,
          decoration: const InputDecoration(
            labelText: 'وصف الوصول أو بحث في الخرائط',
            helperText: 'اكتب العنوان واضغط زر البحث في لوحة المفاتيح',
            suffixIcon: Icon(Icons.travel_explore_rounded),
          ),
        ),
        if (_results.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 8),
            constraints: const BoxConstraints(maxHeight: 160),
            decoration: BoxDecoration(
              border: Border.all(color: context.stroke),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _results.length,
              itemBuilder: (_, i) {
                final r = _results[i];
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.place_rounded, size: 17),
                  title: Text(
                    r.display,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: context.ink),
                  ),
                  onTap: () => setState(() {
                    _notesCtrl.text = r.display;
                    _lat = r.lat;
                    _lon = r.lon;
                    _results = [];
                    _searchError = null;
                  }),
                );
              },
            ),
          ),
        if (_searchError != null)
          _SheetLine(
            icon: Icons.wifi_off_rounded,
            color: AppColors.warning,
            text: _searchError!,
          ),
        if (_lat != null && _lon != null)
          _SheetLine(
            icon: Icons.gps_fixed_rounded,
            color: AppColors.success,
            text:
                'الموقع: ${_lat!.toStringAsFixed(4)}, ${_lon!.toStringAsFixed(4)}',
          ),
        if (_error != null)
          _SheetLine(
            icon: Icons.error_outline_rounded,
            color: AppColors.error,
            text: _error!,
            bold: true,
          ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : Text(widget.existing == null ? 'إضافة' : 'حفظ التعديلات'),
          ),
        ),
      ],
    );
  }
}

/// سطر حالة داخل النموذج: خطأ بحث، إحداثيات، أو خطأ حفظ.
class _SheetLine extends StatelessWidget {
  const _SheetLine({
    required this.icon,
    required this.color,
    required this.text,
    this.bold = false,
  });

  final IconData icon;
  final Color color;
  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: color,
                fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
