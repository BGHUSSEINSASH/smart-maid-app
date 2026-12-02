import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';
import '../data/iraq.dart';
import '../widgets/app_sheet.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

/// مركز الإدارة: سبعة أقسام تقرأ بيانات الخادم الحقيقي كما هي.
///
/// كل قسم يحمّل قائمته من المسار المخصص له ويعرض حالات التحميل والخطأ
/// والفراغ، ثم ينفّذ إجراءاته على المسار نفسه بلا اختراع حقول أو حالات.
/// الحذف وحده يحتاج تأكيداً صريحاً لأنه يمسح بيانات المستخدم المرتبطة.
/// الوصول للأقسام محكوم بالدور في الراوتر وفي الخادم معاً (`requireRole`).
class AdminConsoleScreen extends StatelessWidget {
  const AdminConsoleScreen({super.key});

  static const List<String> _tabs = [
    'المستخدمون',
    'التحقق من العاملات',
    'النزاعات',
    'الشركات',
    'العروض والعمولات',
    'تذاكر الدعم',
    'العطل الرسمية',
  ];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('مركز الإدارة'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            labelColor: AppColors.primary,
            unselectedLabelColor: context.mutedText,
            indicatorColor: AppColors.primary,
            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
            unselectedLabelStyle: const TextStyle(fontSize: 13),
            tabs: [for (final t in _tabs) Tab(text: t)],
          ),
        ),
        body: const SafeArea(
          child: TabBarView(
            children: [
              _UsersTab(),
              _KycTab(),
              _DisputesTab(),
              _CompaniesTab(),
              _OffersTab(),
              _TicketsTab(),
              _HolidaysTab(),
            ],
          ),
        ),
      ),
    );
  }
}

// ── أدوات مشتركة ──────────────────────────────────────────────────

/// Mixin لحالات التبويبات: حالة تحميل واحدة + تنفيذ إجراء مع رسالة عربية.
mixin _ServerTab<T extends StatefulWidget> on State<T> {
  AsyncPhase phase = AsyncPhase.loading;
  String errorText = '';
  String busyId = '';

  /// يقرر هل القائمة الفارغة بعد التحميل تعني فراغاً فعلاً.
  bool get isEmpty;

  void setBusy(String id) {
    if (mounted) setState(() => busyId = id);
  }

  Future<void> reload(Future<void> Function() fetch) async {
    if (mounted) {
      setState(() {
        phase = AsyncPhase.loading;
        errorText = '';
      });
    }
    try {
      await fetch();
      if (!mounted) return;
      setState(() => phase = isEmpty ? AsyncPhase.empty : AsyncPhase.ready);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        phase = AsyncPhase.error;
        errorText = e.message;
      });
    }
  }

  /// تنفيذ إجراء إداري: النجاح يعطي هزّة تأكيد ورسالة عربية، والفشل يعرض
  /// رسالة الخادم العربية نفسها بلا تحويل صامت.
  Future<bool> run(Future<void> Function() action, String okMessage) async {
    try {
      await action();
      if (!mounted) return false;
      Haptics.success();
      _snack(context, okMessage, AppColors.success);
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      _snack(context, e.message, AppColors.error);
      return false;
    }
  }
}

void _snack(BuildContext context, String message, Color color) {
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

/// صفوف JSON الصالحة فقط؛ أي عنصر مجهول الشكل يُتجاهل بدل أن ينفجر النص.
List<Map<String, dynamic>> _rowsOf(Map<String, dynamic> res, String key) {
  final list = res[key];
  if (list is! List) return const [];
  return [
    for (final e in list)
      if (e is Map<String, dynamic>) e,
  ];
}

String _str(Map<String, dynamic> row, String key) => row[key]?.toString() ?? '';

double _dbl(Map<String, dynamic> row, String key) =>
    (row[key] as num?)?.toDouble() ?? 0;

int _int(Map<String, dynamic> row, String key) =>
    (row[key] as num?)?.toInt() ?? 0;

/// التواريخ قد تصل ISO أو تاريخاً قصيراً؛ يُعرض المصدر نفسه عند الفشل.
String _ago(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return iso.isEmpty ? 'بدون تاريخ' : iso;
  return timeAgo(dt);
}

String _roleLabel(String role) => switch (role) {
  'customer' => 'عميل',
  'worker' => 'عاملة',
  'admin' => 'مدير',
  'company' => 'شركة',
  _ => role.isEmpty ? 'غير محدد' : role,
};

String _planLabel(String plan) => switch (plan) {
  'basic' => 'أساسي',
  'pro' => 'احترافي',
  'enterprise' => 'مؤسسات',
  _ => plan.isEmpty ? 'غير محدد' : plan,
};

String _percent(double rate) => '${(rate * 100).toStringAsFixed(1)}%';

class _Pill extends StatelessWidget {
  final String label;
  final Color color;
  const _Pill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _Leading extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _Leading({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, size: 19, color: color),
    );
  }
}

class _ErrorNote extends StatelessWidget {
  final String message;
  const _ErrorNote({required this.message});

  @override
  Widget build(BuildContext context) {
    if (message.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Text(
        message,
        style: TextStyle(
          fontSize: 12,
          height: 1.5,
          color: AppColors.error,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// زر تبويب واحد بحالة انضغاط مشتركة.
class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool busy;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: busy ? null : onTap,
      icon: Icon(icon, size: 16, color: color),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
      ),
    );
  }
}

// ── 1. المستخدمون ─────────────────────────────────────────────────

class _UserRow {
  final String id;
  final String name;
  final String email;
  final String role;
  final bool isActive;

  const _UserRow({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
  });

  factory _UserRow.from(Map<String, dynamic> j) => _UserRow(
    id: _str(j, 'id'),
    name: _str(j, 'name'),
    email: _str(j, 'email'),
    role: _str(j, 'role'),
    isActive: j['isActive'] == true,
  );
}

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> with _ServerTab<_UsersTab> {
  List<_UserRow> _users = const [];

  @override
  bool get isEmpty => _users.isEmpty;

  @override
  void initState() {
    super.initState();
    reload(_fetch);
  }

  Future<void> _fetch() async {
    final res = await ApiClient.get('/admin/users');
    setState(() => _users = _rowsOf(res, 'users').map(_UserRow.from).toList());
  }

  Future<void> _suspend(_UserRow user) async {
    if (busyId.isNotEmpty) return;
    final reason = await _askReason(context, user.name);
    if (!mounted || reason == null) return;
    setBusy(user.id);
    final body = reason.isEmpty ? <String, dynamic>{} : {'reason': reason};
    if (await run(
      () => ApiClient.patch('/admin/users/${user.id}/suspend', body),
      'تم إيقاف ${user.name}',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  Future<void> _activate(_UserRow user) async {
    if (busyId.isNotEmpty) return;
    setBusy(user.id);
    if (await run(
      () => ApiClient.patch('/admin/users/${user.id}/activate', {}),
      'تم تفعيل ${user.name}',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  Future<void> _delete(_UserRow user) async {
    if (busyId.isNotEmpty) return;
    final confirmed = await _confirmDanger(
      context,
      title: 'حذف المستخدم نهائياً',
      body:
          'سيُحذف ${user.name} مع كل بياناته المرتبطة: حجوزاته ورسائله '
          'وتقييماته وعناوينه. لا يمكن التراجع عن هذا الإجراء.',
      actionLabel: 'حذف نهائي',
    );
    if (!mounted || !confirmed) return;
    setBusy(user.id);
    if (await run(
      () => ApiClient.delete('/admin/users/${user.id}'),
      'تم حذف ${user.name}',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  @override
  Widget build(BuildContext context) {
    return AsyncStateView(
      phase: phase,
      onRetry: () => reload(_fetch),
      onRefresh: () => reload(_fetch),
      errorTitle: 'تعذّر تحميل المستخدمين',
      errorSubtitle: errorText.isEmpty
          ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
          : errorText,
      emptyIcon: Icons.people_alt_outlined,
      emptyTitle: 'لا يوجد مستخدمون',
      emptySubtitle: 'يظهر هنا كل من سجّل في التطبيق بحساب فعّال أو موقوف',
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        itemCount: _users.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final user = _users[i];
          return Reveal(
            index: i,
            child: _Card(
              leading: _Leading(
                icon: user.isActive
                    ? Icons.person_rounded
                    : Icons.person_off_rounded,
                color: user.isActive ? AppColors.success : AppColors.error,
              ),
              title: user.name.isEmpty ? 'بدون اسم' : user.name,
              subtitle: user.email,
              pills: [
                _Pill(label: _roleLabel(user.role), color: AppColors.primary),
                _Pill(
                  label: user.isActive ? 'حساب فعّال' : 'حساب موقوف',
                  color: user.isActive ? AppColors.success : AppColors.error,
                ),
              ],
              actions: [
                if (user.isActive)
                  _ActionButton(
                    label: 'إيقاف',
                    icon: Icons.block_rounded,
                    color: AppColors.warning,
                    busy: busyId == user.id,
                    onTap: () => _suspend(user),
                  )
                else
                  _ActionButton(
                    label: 'تفعيل',
                    icon: Icons.lock_open_rounded,
                    color: AppColors.success,
                    busy: busyId == user.id,
                    onTap: () => _activate(user),
                  ),
                _ActionButton(
                  label: 'حذف',
                  icon: Icons.delete_forever_rounded,
                  color: AppColors.error,
                  busy: busyId == user.id,
                  onTap: () => _delete(user),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── 2. التحقق من العاملات ─────────────────────────────────────────

class _KycRow {
  final String userId;
  final String name;
  final String role;
  final String status;
  final String nationalIdMasked;
  final String submittedAt;

  const _KycRow({
    required this.userId,
    required this.name,
    required this.role,
    required this.status,
    required this.nationalIdMasked,
    required this.submittedAt,
  });

  factory _KycRow.from(Map<String, dynamic> j) => _KycRow(
    userId: _str(j, 'userId'),
    name: _str(j, 'name'),
    role: _str(j, 'role'),
    status: _str(j, 'status'),
    nationalIdMasked: _str(j, 'nationalIdMasked'),
    submittedAt: _str(j, 'submittedAt'),
  );

  bool get isPending => status == 'pending';
}

class _KycTab extends StatefulWidget {
  const _KycTab();

  @override
  State<_KycTab> createState() => _KycTabState();
}

class _KycTabState extends State<_KycTab> with _ServerTab<_KycTab> {
  List<_KycRow> _records = const [];

  @override
  bool get isEmpty => _records.isEmpty;

  @override
  void initState() {
    super.initState();
    reload(_fetch);
  }

  Future<void> _fetch() async {
    final res = await ApiClient.get('/kyc/pending');
    setState(
      () => _records = _rowsOf(res, 'records').map(_KycRow.from).toList(),
    );
  }

  Future<void> _decide(_KycRow record, String status) async {
    if (busyId.isNotEmpty) return;
    final label = status == 'approved' ? 'اعتماد' : 'رفض';
    final confirmed = await _confirmDanger(
      context,
      title: '$label طلب التحقق',
      body:
          'سيصبح قرار ${record.name} «$status»'
          '${record.isPending ? '' : ' بدلاً من ${_statusStyle(record.status).$1} المسجّل حالياً'}، '
          'ويُسجَّل الإجراء في سجل التدقيق.',
      actionLabel: label,
      danger: status == 'rejected',
    );
    if (!mounted || !confirmed) return;
    setBusy(record.userId);
    if (await run(
      () =>
          ApiClient.patch('/kyc/${record.userId}/decision', {'status': status}),
      'تم $label طلب ${record.name}',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  static (String, Color) _statusStyle(String status) => switch (status) {
    'pending' => ('قيد المراجعة', AppColors.warning),
    'approved' => ('موثّقة', AppColors.success),
    'rejected' => ('مرفوضة', AppColors.error),
    _ => (status.isEmpty ? 'غير محدد' : status, AppColors.muted),
  };

  @override
  Widget build(BuildContext context) {
    final pendingCount = _records.where((r) => r.isPending).length;

    return Column(
      children: [
        _ErrorNote(message: errorText),
        if (phase == AsyncPhase.ready && pendingCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(
              children: [
                _Pill(
                  label: '$pendingCount طلباً قيد المراجعة',
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'القرار الحالي يظهر حالته هنا، وأي قرار جديد يستبدله '
                    'في سجل التدقيق',
                    style: TextStyle(fontSize: 11, color: context.mutedText),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: AsyncStateView(
            phase: phase,
            onRetry: () => reload(_fetch),
            onRefresh: () => reload(_fetch),
            errorTitle: 'تعذّر تحميل طلبات التحقق',
            errorSubtitle: errorText.isEmpty
                ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
                : errorText,
            emptyIcon: Icons.verified_user_outlined,
            emptyTitle: 'لا طلبات تحقق',
            emptySubtitle:
                'تظهر هنا الطلبات التي أرسلتها العاملات برقم البطاقة الوطنية',
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              itemCount: _records.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final record = _records[i];
                final (label, color) = _statusStyle(record.status);
                return Reveal(
                  index: i,
                  child: _Card(
                    leading: _Leading(icon: Icons.badge_rounded, color: color),
                    title: record.name.isEmpty ? 'بدون اسم' : record.name,
                    subtitle:
                        'البطاقة ${record.nationalIdMasked.isEmpty ? 'غير متوفرة' : record.nationalIdMasked}'
                        ' • ${_ago(record.submittedAt)}',
                    pills: [
                      _Pill(
                        label: _roleLabel(record.role),
                        color: AppColors.primary,
                      ),
                      _Pill(label: label, color: color),
                    ],
                    actions: [
                      _ActionButton(
                        label: 'اعتماد',
                        icon: Icons.check_circle_rounded,
                        color: AppColors.success,
                        busy: busyId == record.userId,
                        onTap: () => _decide(record, 'approved'),
                      ),
                      _ActionButton(
                        label: 'رفض',
                        icon: Icons.cancel_rounded,
                        color: AppColors.error,
                        busy: busyId == record.userId,
                        onTap: () => _decide(record, 'rejected'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

// ── 3. النزاعات ───────────────────────────────────────────────────

class _DisputeRow {
  final String id;
  final String bookingId;
  final String subject;
  final String detail;
  final String category;
  final String status;
  final String createdAt;

  const _DisputeRow({
    required this.id,
    required this.bookingId,
    required this.subject,
    required this.detail,
    required this.category,
    required this.status,
    required this.createdAt,
  });

  factory _DisputeRow.from(Map<String, dynamic> j) => _DisputeRow(
    id: _str(j, 'id'),
    bookingId: _str(j, 'bookingId'),
    subject: _str(j, 'subject'),
    detail: _str(j, 'detail'),
    category: _str(j, 'category'),
    status: _str(j, 'status'),
    createdAt: _str(j, 'createdAt'),
  );
}

class _DisputesTab extends StatefulWidget {
  const _DisputesTab();

  @override
  State<_DisputesTab> createState() => _DisputesTabState();
}

class _DisputesTabState extends State<_DisputesTab>
    with _ServerTab<_DisputesTab> {
  List<_DisputeRow> _disputes = const [];
  int _total = 0;

  /// bookingId -> حالة الحجز الضامن كما يقررها الخادم: بلا هذه الحالة تُعرض
  /// أزرار تسوية لمبلغ لم يُحفظ أصلاً.
  final Map<String, String> _escrow = {};

  @override
  bool get isEmpty => _disputes.isEmpty;

  @override
  void initState() {
    super.initState();
    reload(_fetch);
  }

  Future<void> _fetch() async {
    final res = await ApiClient.get('/disputes');
    _disputes = _rowsOf(res, 'disputes').map(_DisputeRow.from).toList();
    _total = _int(res, 'total');
    await _loadEscrow();
    if (mounted) setState(() {});
  }

  Future<void> _loadEscrow() async {
    for (final bookingId in _disputes.map((d) => d.bookingId).toSet()) {
      if (bookingId.isEmpty) continue;
      try {
        final res = await ApiClient.get('/escrow/booking/$bookingId');
        _escrow[bookingId] = res['status']?.toString() ?? 'none';
      } on ApiException {
        // 404 للحجز المحذوف: عدم معرفة الحالة أدق من ادّعاء 'none'.
        _escrow.remove(bookingId);
      }
    }
  }

  Future<void> _escrowAction(
    _DisputeRow dispute,
    String path,
    String ok,
  ) async {
    if (busyId.isNotEmpty) return;
    final key = 'escrow:${dispute.bookingId}';
    setBusy(key);
    await run(() => ApiClient.post(path, {'bookingId': dispute.bookingId}), ok);
    await _fetch();
    if (mounted) setBusy('');
  }

  Future<void> _setStatus(_DisputeRow dispute, String status) async {
    if (busyId.isNotEmpty) return;
    setBusy(dispute.id);
    if (await run(
      () =>
          ApiClient.post('/disputes/${dispute.id}/status', {'status': status}),
      'تم تحديث النزاع إلى ${_disputeLabel(status).$1}',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  /// أزرار المال على النزاع: الخادم وحده يقرر إن كان مبلغ محجوز أصلاً،
  /// فلا تظهر تسوية على حجز لم يُحفظ عليه شيء.
  List<Widget> _escrowButtons(_DisputeRow dispute) {
    if (dispute.bookingId.isEmpty) return const [];
    final hold = _escrow[dispute.bookingId];
    final key = 'escrow:${dispute.bookingId}';
    Widget button(
      String label,
      IconData icon,
      Color color,
      String path,
      String ok,
    ) => _ActionButton(
      label: label,
      icon: icon,
      color: color,
      busy: busyId == key,
      onTap: () => _escrowAction(dispute, path, ok),
    );
    return switch (hold) {
      'held' => [
        button(
          'تسوية للعميل',
          Icons.assignment_return_rounded,
          AppColors.primary,
          '/escrow/refund',
          'أُعيد المبلغ إلى العميل',
        ),
        button(
          'تسوية للعاملة',
          Icons.lock_open_rounded,
          AppColors.success,
          '/escrow/release',
          'حُرر المبلغ للعاملة',
        ),
      ],
      'none' => [
        button(
          'حجز المبلغ',
          Icons.lock_rounded,
          AppColors.warning,
          '/escrow/hold',
          'حُجز مبلغ الحجز ريثما يُحسم النزاع',
        ),
      ],
      _ => const [],
    };
  }

  static (String, Color)? _escrowLabelOf(String? hold) => switch (hold) {
    'held' => ('مبلغ محجوز', AppColors.warning),
    'released' => ('حُرر للعاملة', AppColors.success),
    'refunded' => ('أُعيد للعميل', AppColors.primary),
    _ => null,
  };

  static (String, Color) _disputeLabel(String status) => switch (status) {
    'open' => ('مفتوح', AppColors.error),
    'reviewing' => ('قيد المراجعة', AppColors.warning),
    'resolved' => ('محلول', AppColors.success),
    _ => (status.isEmpty ? 'غير محدد' : status, AppColors.muted),
  };

  @override
  Widget build(BuildContext context) {
    return AsyncStateView(
      phase: phase,
      onRetry: () => reload(_fetch),
      onRefresh: () => reload(_fetch),
      errorTitle: 'تعذّر تحميل النزاعات',
      errorSubtitle: errorText.isEmpty
          ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
          : errorText,
      emptyIcon: Icons.gavel_rounded,
      emptyTitle: 'لا نزاعات مسجّلة',
      emptySubtitle:
          'يفتح المستخدمون نزاعاً من صفحة الحجز نفسه عند عدم الرضا عن الخدمة',
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          if (_total > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'إجمالي النزاعات على الخادم: $_total',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: context.mutedText,
                ),
              ),
            ),
          for (var i = 0; i < _disputes.length; i++)
            () {
              final dispute = _disputes[i];
              final (label, color) = _disputeLabel(dispute.status);
              final hold = _escrowLabelOf(_escrow[dispute.bookingId]);
              return Reveal(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _Card(
                    leading: _Leading(icon: Icons.gavel_rounded, color: color),
                    title: dispute.subject.isEmpty
                        ? 'نزاع بدون عنوان'
                        : dispute.subject,
                    subtitle:
                        '${dispute.category.isEmpty ? 'غير مصنف' : dispute.category}'
                        ' • ${_ago(dispute.createdAt)}'
                        '${dispute.bookingId.isEmpty ? '' : ' • حجز ${_short(dispute.bookingId)}'}',
                    body: dispute.detail,
                    pills: [
                      _Pill(label: label, color: color),
                      if (hold case final named?)
                        _Pill(label: named.$1, color: named.$2),
                    ],
                    actions: [
                      for (final status in const [
                        'open',
                        'reviewing',
                        'resolved',
                      ])
                        if (status != dispute.status)
                          _ActionButton(
                            label: _disputeLabel(status).$1,
                            icon: Icons.swap_horiz_rounded,
                            color: _disputeLabel(status).$2,
                            busy: busyId == dispute.id,
                            onTap: () => _setStatus(dispute, status),
                          ),
                      ..._escrowButtons(dispute),
                    ],
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}

String _short(String id) => id.length <= 8 ? id : id.substring(id.length - 6);

// ── 4. الشركات ────────────────────────────────────────────────────

class _CompanyRow {
  final String id;
  final String name;
  final String commercialRegNo;
  final String contactPerson;
  final String contactPhone;
  final String email;
  final String city;
  final String plan;
  final double commissionRate;
  final int maxWorkers;
  final bool isPro;
  final bool isActive;

  const _CompanyRow({
    required this.id,
    required this.name,
    required this.commercialRegNo,
    required this.contactPerson,
    required this.contactPhone,
    required this.email,
    required this.city,
    required this.plan,
    required this.commissionRate,
    required this.maxWorkers,
    required this.isPro,
    required this.isActive,
  });

  factory _CompanyRow.from(Map<String, dynamic> j) => _CompanyRow(
    id: _str(j, 'id'),
    name: _str(j, 'name'),
    commercialRegNo: _str(j, 'commercialRegNo'),
    contactPerson: _str(j, 'contactPerson'),
    contactPhone: _str(j, 'contactPhone'),
    email: _str(j, 'email'),
    city: _str(j, 'city'),
    plan: _str(j, 'plan'),
    commissionRate: _dbl(j, 'commissionRate'),
    maxWorkers: _int(j, 'maxWorkers'),
    isPro: j['isPro'] == true,
    isActive: j['isActive'] != false,
  );

  Map<String, dynamic> get payload => {
    'name': name,
    'commercialRegNo': commercialRegNo,
    'contactPerson': contactPerson,
    'contactPhone': contactPhone,
    'email': email,
    'city': city,
    'commissionRate': commissionRate,
    'maxWorkers': maxWorkers,
    'plan': plan,
    'isPro': isPro,
  };
}

class _CompaniesTab extends StatefulWidget {
  const _CompaniesTab();

  @override
  State<_CompaniesTab> createState() => _CompaniesTabState();
}

class _CompaniesTabState extends State<_CompaniesTab>
    with _ServerTab<_CompaniesTab> {
  List<_CompanyRow> _companies = const [];

  @override
  bool get isEmpty => _companies.isEmpty;

  @override
  void initState() {
    super.initState();
    reload(_fetch);
  }

  Future<void> _fetch() async {
    final res = await ApiClient.get('/admin/companies');
    setState(
      () =>
          _companies = _rowsOf(res, 'companies').map(_CompanyRow.from).toList(),
    );
  }

  Future<void> _openForm({_CompanyRow? existing}) async {
    Haptics.light();
    await showAppSheet<void>(
      context: context,
      title: existing == null ? 'إضافة شركة' : 'تعديل بيانات الشركة',
      subtitle:
          'الحقول بنفس قيود التحقق على الخادم: الاسم حرفان، السجل التجاري '
          'مطلوب، العمولة بين 1% و 50%، وعدد العاملات بين 1 و 500.',
      builder: (_) => _CompanyFormSheet(
        existing: existing,
        onSubmit: (payload) =>
            existing == null ? _create(payload) : _update(existing.id, payload),
      ),
    );
  }

  Future<void> _create(Map<String, dynamic> payload) async {
    if (await run(
      () => ApiClient.post('/admin/companies', payload),
      'تمت إضافة الشركة',
    )) {
      await _fetch();
    }
  }

  Future<void> _update(String id, Map<String, dynamic> payload) async {
    if (await run(
      () => ApiClient.patch('/admin/companies/$id', payload),
      'تم تحديث بيانات الشركة',
    )) {
      await _fetch();
    }
  }

  Future<void> _toggleActive(_CompanyRow company) async {
    if (busyId.isNotEmpty) return;
    setBusy(company.id);
    if (await run(
      () => ApiClient.patch('/admin/companies/${company.id}', {
        'isActive': !company.isActive,
      }),
      company.isActive ? 'تم إيقاف الشركة' : 'تم تفعيل الشركة',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  Future<void> _delete(_CompanyRow company) async {
    if (busyId.isNotEmpty) return;
    final confirmed = await _confirmDanger(
      context,
      title: 'حذف الشركة نهائياً',
      body:
          'سيُحذف سجل «${company.name}» من قائمة الشركات لدى الإدارة، '
          'ومعه تضيع بيانات العمولة وعدد العاملات المسموح بها.',
      actionLabel: 'حذف نهائي',
    );
    if (!mounted || !confirmed) return;
    setBusy(company.id);
    if (await run(
      () => ApiClient.delete('/admin/companies/${company.id}'),
      'تم حذف ${company.name}',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  @override
  Widget build(BuildContext context) {
    return AsyncStateView(
      phase: phase,
      onRetry: () => reload(_fetch),
      onRefresh: () => reload(_fetch),
      errorTitle: 'تعذّر تحميل الشركات',
      errorSubtitle: errorText.isEmpty
          ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
          : errorText,
      emptyIcon: Icons.business_center_outlined,
      emptyTitle: 'لا شركات مضافة',
      emptySubtitle:
          'الشركات تُنشأ من هنا أو تُسجَّل من موقع Servi؛ القائمة لا تحتوي '
          'على أمثلة تجريبية',
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        children: [
          Reveal(
            index: 0,
            child: SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text(
                  'إضافة شركة',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < _companies.length; i++)
            () {
              final company = _companies[i];
              return Reveal(
                index: i + 1,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _Card(
                    leading: _Leading(
                      icon: Icons.business_rounded,
                      color: company.isActive
                          ? AppColors.success
                          : AppColors.error,
                    ),
                    title: company.name.isEmpty
                        ? 'شركة بدون اسم'
                        : company.name,
                    subtitle:
                        'سجل ${company.commercialRegNo.isEmpty ? '—' : company.commercialRegNo}'
                        '${company.city.isEmpty ? '' : ' • ${company.city}'}'
                        ' • ${company.maxWorkers} عاملة • عمولة ${_percent(company.commissionRate)}',
                    body: [
                      if (company.contactPerson.isNotEmpty)
                        'مسؤول التواصل: ${company.contactPerson}',
                      if (company.contactPhone.isNotEmpty)
                        'هاتف: ${company.contactPhone}',
                      if (company.email.isNotEmpty) 'بريد: ${company.email}',
                    ].join('\n'),
                    pills: [
                      _Pill(
                        label: _planLabel(company.plan),
                        color: AppColors.primary,
                      ),
                      if (company.isPro)
                        _Pill(label: 'باقة Pro', color: AppColors.accent),
                      _Pill(
                        label: company.isActive ? 'فعّالة' : 'موقوفة',
                        color: company.isActive
                            ? AppColors.success
                            : AppColors.error,
                      ),
                    ],
                    actions: [
                      _ActionButton(
                        label: 'تعديل',
                        icon: Icons.edit_rounded,
                        color: AppColors.primary,
                        busy: busyId == company.id,
                        onTap: () => _openForm(existing: company),
                      ),
                      _ActionButton(
                        label: company.isActive ? 'إيقاف' : 'تفعيل',
                        icon: company.isActive
                            ? Icons.block_rounded
                            : Icons.lock_open_rounded,
                        color: company.isActive
                            ? AppColors.warning
                            : AppColors.success,
                        busy: busyId == company.id,
                        onTap: () => _toggleActive(company),
                      ),
                      _ActionButton(
                        label: 'حذف',
                        icon: Icons.delete_forever_rounded,
                        color: AppColors.error,
                        busy: busyId == company.id,
                        onTap: () => _delete(company),
                      ),
                    ],
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}

/// نموذج إنشاء/تعديل شركة بحقول تطابق تحقق الخادم نفسه.
class _CompanyFormSheet extends StatefulWidget {
  final _CompanyRow? existing;
  final Future<void> Function(Map<String, dynamic> payload) onSubmit;

  const _CompanyFormSheet({required this.onSubmit, this.existing});

  @override
  State<_CompanyFormSheet> createState() => _CompanyFormSheetState();
}

class _CompanyFormSheetState extends State<_CompanyFormSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _reg = TextEditingController(
    text: widget.existing?.commercialRegNo ?? '',
  );
  late final TextEditingController _person = TextEditingController(
    text: widget.existing?.contactPerson ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.existing?.contactPhone ?? '',
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.existing?.email ?? '',
  );
  late final TextEditingController _city = TextEditingController(
    text: widget.existing?.city ?? '',
  );
  late final TextEditingController _commission = TextEditingController(
    text: widget.existing == null
        ? '20'
        : (widget.existing!.commissionRate * 100)
              .toStringAsFixed(1)
              .replaceFirst(RegExp(r'\.?0+$'), ''),
  );
  late final TextEditingController _workers = TextEditingController(
    text: (widget.existing?.maxWorkers ?? 5).toString(),
  );
  late String _plan = widget.existing?.plan ?? 'basic';
  late bool _isPro = widget.existing?.isPro ?? false;

  String _error = '';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _reg.dispose();
    _person.dispose();
    _phone.dispose();
    _email.dispose();
    _city.dispose();
    _commission.dispose();
    _workers.dispose();
    super.dispose();
  }

  /// رسائل تحقق بالعربية تطابق قيود `POST /admin/commissions` على الخادم؛
  /// تبقى فارغة حين تكون كل الحقول صالحة.
  List<String> _validationMessages() {
    final errors = <String>[];
    if (_name.text.trim().length < 2) {
      errors.add('اسم الشركة حرفان على الأقل');
    }
    if (_reg.text.trim().isEmpty) {
      errors.add('رقم السجل التجاري مطلوب');
    }
    final email = _email.text.trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      errors.add('صيغة البريد غير صحيحة');
    }
    final rate = double.tryParse(_commission.text.trim());
    if (rate == null || rate < 1 || rate > 50) {
      errors.add('العمولة بين 1% و 50%');
    }
    final workers = int.tryParse(_workers.text.trim());
    if (workers == null || workers < 1 || workers > 500) {
      errors.add('عدد العاملات بين 1 و 500');
    }
    return errors;
  }

  Future<void> _submit() async {
    final errors = _validationMessages();
    if (errors.isNotEmpty) {
      setState(() => _error = errors.join(' • '));
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final payload = <String, dynamic>{
      'name': _name.text.trim(),
      'commercialRegNo': _reg.text.trim(),
      'contactPerson': _person.text.trim(),
      'contactPhone': _phone.text.trim(),
      'email': _email.text.trim(),
      'city': _city.text.trim(),
      'commissionRate': double.parse(_commission.text.trim()) / 100,
      'maxWorkers': int.parse(_workers.text.trim()),
      'plan': _plan,
      'isPro': _isPro,
    };
    await widget.onSubmit(payload);
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _field(_name, 'اسم الشركة', marker: 'اسم الشركة'),
        _field(_reg, 'رقم السجل التجاري', marker: 'السجل التجاري'),
        _field(_person, 'مسؤول التواصل'),
        _field(_phone, 'هاتف التواصل', keyboard: TextInputType.phone),
        _field(
          _email,
          'البريد الإلكتروني',
          keyboard: TextInputType.emailAddress,
          marker: 'البريد',
        ),
        _field(_city, 'المدينة'),
        Row(
          children: [
            Expanded(
              child: _field(
                _commission,
                'العمولة %',
                keyboard: TextInputType.number,
                marker: 'العمولة',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(
                _workers,
                'أقصى عدد عاملات',
                keyboard: TextInputType.number,
                marker: 'العاملات',
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'الخطة',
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
            for (final plan in const ['basic', 'pro', 'enterprise'])
              ChoiceChip(
                label: Text(_planLabel(plan)),
                selected: _plan == plan,
                onSelected: (_) => setState(() => _plan = plan),
                selectedColor: AppColors.primarySoft,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _plan == plan
                      ? AppColors.primaryDark
                      : context.mutedText,
                ),
                side: BorderSide(color: context.stroke),
              ),
          ],
        ),
        SwitchListTile.adaptive(
          value: _isPro,
          onChanged: (v) => setState(() => _isPro = v),
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'حساب Pro',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            'العلامة التي يقرأها الخادم لفتح ميزات الشركة الموسومة',
            style: TextStyle(fontSize: 11.5, color: context.mutedText),
          ),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            _error,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              fontWeight: FontWeight.w800,
              color: AppColors.error,
            ),
          ),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: ElevatedButton.icon(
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
                : const Icon(Icons.save_rounded, size: 19),
            label: Text(
              _saving
                  ? 'جارٍ الحفظ...'
                  : (isEditing ? 'حفظ التعديلات' : 'إضافة الشركة'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  /// حقل يحمّر حدّه حين تكون رسالة التحقق الحالية تذكر هذا الوصف.
  Widget _field(
    TextEditingController ctrl,
    String label, {
    TextInputType? keyboard,
    String? marker,
  }) {
    final invalid = marker != null && _error.contains(marker);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: ctrl,
        keyboardType: keyboard,
        decoration: InputDecoration(
          labelText: label,
          enabledBorder: OutlineInputBorder(
            borderRadius: AppRadii.input,
            borderSide: BorderSide(
              color: invalid ? AppColors.error : AppColors.stroke,
            ),
          ),
        ),
      ),
    );
  }
}

// ── 5. العروض والعمولات ───────────────────────────────────────────

class _DiscountRow {
  final String id;
  final String code;
  final String title;
  final double discountPercent;
  final double minTotal;
  final int maxUses;
  final int usedCount;
  final bool isActive;

  const _DiscountRow({
    required this.id,
    required this.code,
    required this.title,
    required this.discountPercent,
    required this.minTotal,
    required this.maxUses,
    required this.usedCount,
    required this.isActive,
  });

  factory _DiscountRow.from(Map<String, dynamic> j) => _DiscountRow(
    id: _str(j, 'id'),
    code: _str(j, 'code'),
    title: _str(j, 'title'),
    discountPercent: _dbl(j, 'discountPercent'),
    minTotal: _dbl(j, 'minTotal'),
    maxUses: _int(j, 'maxUses'),
    usedCount: _int(j, 'usedCount'),
    isActive: j['isActive'] == true,
  );
}

class _OffersTab extends StatefulWidget {
  const _OffersTab();

  @override
  State<_OffersTab> createState() => _OffersTabState();
}

class _OffersTabState extends State<_OffersTab> with _ServerTab<_OffersTab> {
  List<_DiscountRow> _discounts = const [];
  Map<String, double> _commissions = const {};
  double _defaultRate = 0;
  List<_CompanyRow> _companies = const [];
  String _selectedCompany = '';

  @override
  bool get isEmpty =>
      _discounts.isEmpty && _commissions.isEmpty && _companies.isEmpty;

  @override
  void initState() {
    super.initState();
    reload(_fetch);
  }

  /// الخصومات للعملاء والعمولات للشركات: مسار إداري واحد لكل مجموعة.
  Future<void> _fetch() async {
    final results = await Future.wait([
      ApiClient.get('/admin/discounts'),
      ApiClient.get('/admin/commissions'),
      ApiClient.get('/admin/companies'),
    ]);

    final commissions = results[1]['commissions'];
    final companyRows = _rowsOf(
      results[2],
      'companies',
    ).map(_CompanyRow.from).toList();

    setState(() {
      _discounts = _rowsOf(
        results[0],
        'discounts',
      ).map(_DiscountRow.from).toList();
      _defaultRate = _dbl(results[1], 'default');
      _commissions = {
        if (commissions is Map)
          for (final entry in commissions.entries)
            entry.key.toString(): (entry.value as num?)?.toDouble() ?? 0,
      };
      _companies = companyRows;
      if (_selectedCompany.isEmpty && companyRows.isNotEmpty) {
        _selectedCompany = companyRows.first.id;
      }
    });
  }

  Future<void> _toggleDiscount(_DiscountRow discount) async {
    if (busyId.isNotEmpty) return;
    setBusy(discount.id);
    if (await run(
      () => ApiClient.patch('/admin/discounts/${discount.id}/toggle', {}),
      discount.isActive
          ? 'تم إيقاف ${discount.code}'
          : 'تم تفعيل ${discount.code}',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  Future<void> _deleteDiscount(_DiscountRow discount) async {
    if (busyId.isNotEmpty) return;
    final confirmed = await _confirmDanger(
      context,
      title: 'حذف رمز الخصم',
      body:
          'سيُحذف «${discount.code}» نهائياً ولا يمكن للمستخدمين استخدامه '
          'بعد ذلك. الكوبونات التي استُخدمت ${discount.usedCount} مرة تبقى في سجلاتهم.',
      actionLabel: 'حذف الرمز',
    );
    if (!mounted || !confirmed) return;
    setBusy(discount.id);
    if (await run(
      () => ApiClient.delete('/admin/discounts/${discount.id}'),
      'تم حذف ${discount.code}',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  Future<void> _createDiscount() async {
    Haptics.light();
    final payload = await showAppSheet<Map<String, dynamic>>(
      context: context,
      title: 'رمز خصم جديد',
      subtitle:
          'يُقبل الرمز في شاشة الدفع لدى العميل، والحد الأدنى يُقارن '
          'بإجمالي الحجز على الخادم.',
      builder: (_) => const _DiscountFormSheet(),
    );
    if (payload == null || !mounted) return;
    if (await run(
      () => ApiClient.post('/admin/discounts', payload),
      'تمت إضافة رمز الخصم',
    )) {
      await _fetch();
    }
  }

  Future<void> _saveCommission() async {
    if (_selectedCompany.isEmpty) {
      _snack(context, 'اختر شركة أولاً لتعيين عمولتها', AppColors.warning);
      return;
    }
    final company = _companies.firstWhere((c) => c.id == _selectedCompany);
    // القيمة المرجعية: العمولة المخصصة المحفوظة أولاً، ثم معدل الشركة نفسه.
    final current = _commissions[company.id] ?? company.commissionRate;
    final rate = await _askRate(context, company, current);
    if (!mounted || rate == null) return;
    if (await run(
      () => ApiClient.post('/admin/commissions', {
        'companyId': company.id,
        'rate': rate,
      }),
      'تم تعيين عمولة ${company.name} عند ${_percent(rate)}',
    )) {
      await _fetch();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncStateView(
      phase: phase,
      onRetry: () => reload(_fetch),
      onRefresh: () => reload(_fetch),
      errorTitle: 'تعذّر تحميل العروض والعمولات',
      errorSubtitle: errorText.isEmpty
          ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
          : errorText,
      emptyIcon: Icons.percent_rounded,
      emptyTitle: 'لا عروض ولا عمولات مخصصة',
      emptySubtitle:
          'لم تُنشأ أي رمز خصم من الإدارة بعد، ولم تُخزَّن عمولة لشركة بعينها؛ '
          'العمولة الافتراضية تُطبَّق من إعدادات الخادم',
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Reveal(
            index: 0,
            child: _SectionHeader(
              icon: Icons.confirmation_number_rounded,
              title: 'رموز الخصم للعملاء',
            ),
          ),
          if (_discounts.isEmpty)
            Reveal(
              index: 1,
              child: _HintCard(
                text: 'لا رموز خصم محفوظة على الخادم في هذه الفترة',
              ),
            )
          else
            for (var i = 0; i < _discounts.length; i++)
              () {
                final discount = _discounts[i];
                return Reveal(
                  index: i + 1,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _Card(
                      leading: _Leading(
                        icon: discount.isActive
                            ? Icons.local_offer_rounded
                            : Icons.local_offer_outlined,
                        color: discount.isActive
                            ? AppColors.success
                            : AppColors.muted,
                      ),
                      title: discount.title,
                      subtitle:
                          'خصم ${discount.discountPercent.toStringAsFixed(0)}% '
                          '• حد أدنى ${discount.minTotal.toStringAsFixed(0)}'
                          ' • استُخدم ${discount.usedCount} من ${discount.maxUses}',
                      pills: [
                        _Pill(label: discount.code, color: AppColors.primary),
                        _Pill(
                          label: discount.isActive ? 'فعّال' : 'موقوف',
                          color: discount.isActive
                              ? AppColors.success
                              : AppColors.muted,
                        ),
                      ],
                      actions: [
                        _ActionButton(
                          label: discount.isActive ? 'إيقاف' : 'تفعيل',
                          icon: discount.isActive
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: discount.isActive
                              ? AppColors.warning
                              : AppColors.success,
                          busy: busyId == discount.id,
                          onTap: () => _toggleDiscount(discount),
                        ),
                        _ActionButton(
                          label: 'حذف',
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.error,
                          busy: busyId == discount.id,
                          onTap: () => _deleteDiscount(discount),
                        ),
                      ],
                    ),
                  ),
                );
              }(),
          const SizedBox(height: 10),
          Reveal(
            child: SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                onPressed: _createDiscount,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('رمز خصم جديد'),
              ),
            ),
          ),
          const SizedBox(height: 26),
          Reveal(
            index: 0,
            child: _SectionHeader(
              icon: Icons.percent_rounded,
              title: 'عمولة المنصة لكل شركة',
            ),
          ),
          Reveal(
            child: _HintCard(
              text:
                  'العمولة الافتراضية على الخادم: ${_percent(_defaultRate)}'
                  '${_commissions.isEmpty ? '' : ' • عمولات مخصصة مخزّنة: ${_commissions.length}'}',
            ),
          ),
          const SizedBox(height: 10),
          if (_companies.isEmpty)
            _HintCard(
              text:
                  'لا شركات في قائمة الإدارة لتعيين عمولة لها؛ أضِف شركة من '
                  'تبويب الشركات أولاً',
            )
          else ...[
            DropdownButtonFormField<String>(
              initialValue: _selectedCompany.isEmpty
                  ? _companies.first.id
                  : _selectedCompany,
              decoration: const InputDecoration(labelText: 'الشركة'),
              items: [
                for (final c in _companies)
                  DropdownMenuItem(
                    value: c.id,
                    child: Text(
                      '${c.name}${c.city.isEmpty ? '' : ' — ${c.city}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) =>
                  setState(() => _selectedCompany = v ?? _selectedCompany),
            ),
            const SizedBox(height: 12),
            for (final c in _companies)
              if (_commissions.containsKey(c.id))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: context.ink,
                          ),
                        ),
                      ),
                      _Pill(
                        label: _percent(_commissions[c.id] ?? 0),
                        color: AppColors.accent,
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 8),
            Reveal(
              child: SizedBox(
                height: 46,
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _saveCommission,
                  icon: const Icon(Icons.percent_rounded, size: 18),
                  label: const Text('تعيين عمولة الشركة المحددة'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: context.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _HintCard extends StatelessWidget {
  final String text;
  const _HintCard({required this.text});

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 17,
            color: AppColors.muted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: context.mutedText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة صف إدارية واحدة ببنفس التنسيق في التبويبات الخمسة.
class _Card extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final String body;
  final List<Widget> pills;
  final List<Widget> actions;

  const _Card({
    required this.leading,
    required this.title,
    this.subtitle = '',
    this.body = '',
    this.pills = const [],
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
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
                        height: 1.4,
                        color: context.ink,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.5,
                          color: context.mutedText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (body.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              body,
              style: TextStyle(fontSize: 12.5, height: 1.7, color: context.ink),
            ),
          ],
          if (pills.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: pills),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(spacing: 4, runSpacing: 2, children: actions),
            ),
          ],
        ],
      ),
    );
  }
}

/// رمز خصم جديد: نفس حقول `POST /admin/discounts`.
class _DiscountFormSheet extends StatefulWidget {
  const _DiscountFormSheet();

  @override
  State<_DiscountFormSheet> createState() => _DiscountFormSheetState();
}

class _DiscountFormSheetState extends State<_DiscountFormSheet> {
  final _code = TextEditingController();
  final _title = TextEditingController();
  final _percent = TextEditingController(text: '10');
  final _minTotal = TextEditingController(text: '0');
  final _maxUses = TextEditingController(text: '100');
  String _error = '';

  @override
  void dispose() {
    _code.dispose();
    _title.dispose();
    _percent.dispose();
    _minTotal.dispose();
    _maxUses.dispose();
    super.dispose();
  }

  void _submit() {
    final code = _code.text.trim().toUpperCase();
    final title = _title.text.trim();
    final percent = double.tryParse(_percent.text.trim());
    final minTotal = double.tryParse(_minTotal.text.trim());
    final maxUses = int.tryParse(_maxUses.text.trim());

    if (code.length < 2) {
      setState(() => _error = 'رمز الخصم حرفان على الأقل');
      return;
    }
    if (title.length < 2) {
      setState(() => _error = 'اكتب وصفاً واضحاً للخصم');
      return;
    }
    if (percent == null || percent < 1 || percent > 100) {
      setState(() => _error = 'نسبة الخصم بين 1% و 100%');
      return;
    }
    if (minTotal == null || minTotal < 0) {
      setState(() => _error = 'الحد الأدنى للمبلغ غير صحيح');
      return;
    }
    if (maxUses == null || maxUses < 1) {
      setState(() => _error = 'عدد الاستخدامات المسموح بها 1 على الأقل');
      return;
    }

    Navigator.pop(context, <String, dynamic>{
      'code': code,
      'title': title,
      'discountPercent': percent,
      'minTotal': minTotal,
      'maxUses': maxUses,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sheetField(_code, 'الرمز (مثال: SERVI10)'),
        _sheetField(_title, 'وصف الخصم'),
        Row(
          children: [
            Expanded(
              child: _sheetField(
                _percent,
                'النسبة %',
                keyboard: TextInputType.number,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _sheetField(
                _minTotal,
                'حد المبلغ الأدنى',
                keyboard: TextInputType.number,
              ),
            ),
          ],
        ),
        _sheetField(
          _maxUses,
          'أقصى عدد استخدامات',
          keyboard: TextInputType.number,
        ),
        if (_error.isNotEmpty)
          Text(
            _error,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.error,
            ),
          ),
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.add_rounded, size: 19),
            label: const Text(
              'إضافة الرمز',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}

Widget _sheetField(
  TextEditingController ctrl,
  String label, {
  TextInputType? keyboard,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: ctrl,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label),
    ),
  );
}

/// حوار سبب الإيقاف — السبب اختياري على الخادم.
Future<String?> _askReason(BuildContext context, String name) async {
  final ctrl = TextEditingController();
  final reason = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('إيقاف $name'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'لن يتمكن المستخدم من الدخول أو إنشاء حجوزات جديدة حتى يُفعَّل '
            'حسابه من هنا.',
            style: TextStyle(fontSize: 13, height: 1.7),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'سبب الإيقاف (اختياري)',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: const Text(
            'إيقاف',
            style: TextStyle(
              color: AppColors.warning,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return reason;
}

/// سؤال عن عمولة شركة، بنفس قيود `POST /admin/commissions` (1% إلى 50%).
Future<double?> _askRate(
  BuildContext context,
  _CompanyRow company,
  double current,
) async {
  final ctrl = TextEditingController(text: (current * 100).round().toString());
  final rate = await showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('عمولة ${company.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'العمولة المحفوظة حالياً ${_percent(current)}، والخادم يقبل ما '
            'بين 1% و 50% فقط.',
            style: TextStyle(fontSize: 13, height: 1.7, color: ctx.mutedText),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'النسبة %'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
        TextButton(
          onPressed: () {
            final value = double.tryParse(ctrl.text.trim());
            if (value == null || value < 1 || value > 50) {
              _snack(ctx, 'أدخل نسبة بين 1 و 50', AppColors.error);
              return;
            }
            Navigator.pop(ctx, value / 100);
          },
          child: const Text(
            'حفظ',
            style: TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return rate;
}

/// تأكيد الإجراءات التي لا يمكن التراجع عنها.
Future<bool> _confirmDanger(
  BuildContext context, {
  required String title,
  required String body,
  required String actionLabel,
  bool danger = true,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body, style: const TextStyle(fontSize: 13, height: 1.7)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('تراجع'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            actionLabel,
            style: TextStyle(
              color: danger ? AppColors.error : AppColors.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    ),
  );
  return confirmed == true;
}

// ── 6. تذاكر الدعم ────────────────────────────────────────────────

/// تذكرة كما يبعثها `GET /support/tickets` لحساب إدارة: نصّها plus اسم صاحبها.
class _TicketRow {
  final String id;
  final String subject;
  final String description;
  final String category;
  final String priority;
  final String status;
  final String createdAt;
  final String ownerName;
  final String ownerEmail;
  final String reply;

  const _TicketRow({
    required this.id,
    required this.subject,
    required this.description,
    required this.category,
    required this.priority,
    required this.status,
    required this.createdAt,
    required this.ownerName,
    required this.ownerEmail,
    required this.reply,
  });

  factory _TicketRow.from(Map<String, dynamic> j) => _TicketRow(
    id: _str(j, 'id'),
    subject: _str(j, 'subject'),
    description: _str(j, 'description'),
    category: _str(j, 'category'),
    priority: _str(j, 'priority'),
    status: _str(j, 'status'),
    createdAt: _str(j, 'createdAt'),
    ownerName: _str(j, 'ownerName'),
    ownerEmail: _str(j, 'ownerEmail'),
    reply: _str(j, 'reply'),
  );
}

class _TicketsTab extends StatefulWidget {
  const _TicketsTab();

  @override
  State<_TicketsTab> createState() => _TicketsTabState();
}

class _TicketsTabState extends State<_TicketsTab> with _ServerTab<_TicketsTab> {
  List<_TicketRow> _tickets = const [];
  int _total = 0;

  @override
  bool get isEmpty => _tickets.isEmpty;

  @override
  void initState() {
    super.initState();
    reload(_fetch);
  }

  Future<void> _fetch() async {
    final res = await ApiClient.get('/support/tickets');
    _tickets = _rowsOf(res, 'tickets').map(_TicketRow.from).toList();
    _total = _int(res, 'total');
    if (mounted) setState(() {});
  }

  static (String, Color) _statusLabel(String status) => switch (status) {
    'open' => ('مفتوحة', AppColors.error),
    'in_progress' => ('قيد المعالجة', AppColors.warning),
    'resolved' => ('محلولة', AppColors.success),
    'closed' => ('مغلقة', AppColors.muted),
    _ => (status.isEmpty ? 'غير محددة' : status, AppColors.muted),
  };

  static (String, Color) _priorityLabel(String p) => switch (p) {
    'low' => ('أولوية منخفضة', AppColors.muted),
    'medium' => ('أولوية متوسطة', AppColors.primary),
    'high' => ('أولوية عالية', AppColors.warning),
    _ => (p.isEmpty ? 'غير محددة' : p, AppColors.muted),
  };

  /// الردّ والحالة يُرسلان معاً: الخادم يحفظ الرد ويبلغ صاحبه بإشعار،
  /// فأي «تم» محلي قبل هذه الاستجابة يكون وعداً كاذباً للمستخدم.
  Future<void> _reply(_TicketRow ticket) async {
    if (busyId.isNotEmpty) return;
    final result = await showAppSheet<Map<String, dynamic>>(
      context: context,
      title:
          'رد على: ${ticket.subject.isEmpty ? 'تذكرة بدون عنوان' : ticket.subject}',
      subtitle: ticket.ownerEmail.isEmpty
          ? 'صاحب التذكرة: ${ticket.ownerName}'
          : '${ticket.ownerName} • ${ticket.ownerEmail}',
      builder: (ctx) => _TicketReplySheet(ticket: ticket),
    );
    if (result == null || !mounted) return;
    setBusy(ticket.id);
    if (await run(
      () => ApiClient.patch('/support/tickets/${ticket.id}/status', result),
      'تم حفظ الرد وإبلاغ صاحب التذكرة',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  @override
  Widget build(BuildContext context) {
    return AsyncStateView(
      phase: phase,
      onRetry: () => reload(_fetch),
      onRefresh: () => reload(_fetch),
      errorTitle: 'تعذّر تحميل التذاكر',
      errorSubtitle: errorText.isEmpty
          ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
          : errorText,
      emptyIcon: Icons.support_agent_rounded,
      emptyTitle: 'لا تذاكر دعم مفتوحة',
      emptySubtitle: 'تصل هنا كل تذكرة يفتحها مستخدم من شاشة الدعم',
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          if (_total > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'إجمالي التذاكر على الخادم: $_total',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: context.mutedText,
                ),
              ),
            ),
          for (var i = 0; i < _tickets.length; i++)
            () {
              final t = _tickets[i];
              final (statusLabel, statusColor) = _statusLabel(t.status);
              final (priorityLabel, priorityColor) = _priorityLabel(t.priority);
              return Reveal(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _Card(
                    leading: _Leading(
                      icon: Icons.support_agent_rounded,
                      color: statusColor,
                    ),
                    title: t.subject.isEmpty ? 'تذكرة بدون عنوان' : t.subject,
                    subtitle:
                        '${t.ownerName} • ${t.category.isEmpty ? 'غير مصنف' : t.category}'
                        ' • ${_ago(t.createdAt)}',
                    body: t.description,
                    pills: [
                      _Pill(label: statusLabel, color: statusColor),
                      _Pill(label: priorityLabel, color: priorityColor),
                    ],
                    actions: [
                      _ActionButton(
                        label: t.reply.isEmpty
                            ? 'ردّ وتحديث الحالة'
                            : 'تعديل الرد',
                        icon: Icons.reply_rounded,
                        color: AppColors.primary,
                        busy: busyId == t.id,
                        onTap: () => _reply(t),
                      ),
                    ],
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}

/// ورقة ردّ الدعم: الحالة + نص يصل لصاحب التذكرة كما هو في إشعاره.
class _TicketReplySheet extends StatefulWidget {
  final _TicketRow ticket;
  const _TicketReplySheet({required this.ticket});

  @override
  State<_TicketReplySheet> createState() => _TicketReplySheetState();
}

class _TicketReplySheetState extends State<_TicketReplySheet> {
  late final TextEditingController _reply = TextEditingController(
    text: widget.ticket.reply,
  );
  late String _status = widget.ticket.status.isEmpty
      ? 'open'
      : widget.ticket.status;
  String _error = '';

  static const _statuses = ['open', 'in_progress', 'resolved', 'closed'];

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _reply.text.trim();
    // النص اختياري (تغيير حالة وحدها قرار كافٍ)، لكن إن وُجد يجب أن يبلغ
    // الحد الذي يفرضه الخادم، وإلا يرجع 400 بعد أن ظن المدير أنه أجاب.
    if (text.isNotEmpty && text.length < 3) {
      setState(() => _error = 'الرد ثلاثة أحرف على الأقل');
      return;
    }
    if (text.length > 1000) {
      setState(() => _error = 'الرد طويل: ألف حرف كحد أقصى');
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'status': _status,
      if (text.isNotEmpty) 'reply': text,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _statuses)
              ChoiceChip(
                label: Text(_TicketsTabState._statusLabel(s).$1),
                selected: _status == s,
                selectedColor: AppColors.primary.withValues(alpha: 0.18),
                onSelected: (_) => setState(() => _status = s),
              ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _reply,
          maxLines: 4,
          maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'نص الرد (يصل المستخدم كما كتبته)',
            hintText: 'مثال: رجعنا المبلغ إلى محفظتك، يصلك خلال 24 ساعة',
          ),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            _error,
            style: const TextStyle(fontSize: 12, color: AppColors.error),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          height: 50,
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.send_rounded, size: 18),
            label: const Text('إرسال الرد وحفظ الحالة'),
          ),
        ),
      ],
    );
  }
}

// ── 7. العطل الرسمية ──────────────────────────────────────────────

/// عطلة كما يبعثها `GET /admin/holidays`: تاريخ مفتاحي بصيغة الخادم واسم حر.
class _HolidayRow {
  final String id;
  final String date;
  final String name;

  const _HolidayRow._({
    required this.id,
    required this.date,
    required this.name,
  });

  factory _HolidayRow.from(Map<String, dynamic> j) => _HolidayRow._(
    id: _str(j, 'id'),
    date: _str(j, 'date'),
    name: _str(j, 'name'),
  );

  /// تاريخ تالف في المخزّن لا يكسر البطاقة: يُعرض نصه الخام.
  DateTime? get day => DateTime.tryParse(date);

  String get dateLabel {
    final day = this.day;
    if (day != null) return iraqiWeekdayFullDate(day);
    return date.isEmpty ? 'تاريخ غير محدد' : date;
  }
}

class _HolidaysTab extends StatefulWidget {
  const _HolidaysTab();

  @override
  State<_HolidaysTab> createState() => _HolidaysTabState();
}

class _HolidaysTabState extends State<_HolidaysTab>
    with _ServerTab<_HolidaysTab> {
  List<_HolidayRow> _holidays = const [];

  @override
  bool get isEmpty => _holidays.isEmpty;

  @override
  void initState() {
    super.initState();
    reload(_fetch);
  }

  Future<void> _fetch() async {
    final res = await ApiClient.get('/admin/holidays');
    _holidays = _rowsOf(res, 'holidays').map(_HolidayRow.from).toList();
    if (mounted) setState(() {});
  }

  Future<void> _addHoliday() async {
    Haptics.light();
    final payload = await showAppSheet<Map<String, dynamic>>(
      context: context,
      title: 'إعلان عطلة رسمية',
      subtitle:
          'العطل الهجرية تتغير برؤية الهلال وقرارات مجلس الوزراء كل سنة، لذا '
          'لا يزرع التطبيق أي تاريخ: ما تُعلنه الإدارة وحده يظهر للمستخدم.',
      builder: (_) => const _HolidayFormSheet(),
    );
    if (payload == null || !mounted) return;
    if (await run(
      () => ApiClient.post('/admin/holidays', payload),
      'تمت إضافة العطلة إلى التقويم',
    )) {
      await _fetch();
    }
  }

  Future<void> _deleteHoliday(_HolidayRow holiday) async {
    if (busyId.isNotEmpty) return;
    final confirmed = await _confirmDanger(
      context,
      title: 'حذف عطلة رسمية',
      body:
          'سيُحذف تنبيه «${holiday.name}» من منتقي الموعد ومن جدول العاملات. '
          'الحجوزات القائمة لا تتغيّر بها.',
      actionLabel: 'حذف العطلة',
    );
    if (!mounted || !confirmed) return;
    setBusy(holiday.id);
    if (await run(
      () => ApiClient.delete('/admin/holidays/${holiday.id}'),
      'تم حذف ${holiday.name}',
    )) {
      await _fetch();
    }
    if (mounted) setBusy('');
  }

  @override
  Widget build(BuildContext context) {
    // المفتاح النصي `YYYY-MM-DD` يقارن ترتيبياً بلا تحويل منطقة زمنية.
    final today = dateKey(DateTime.now());
    final upcoming = _holidays
        .where((h) => h.date.compareTo(today) >= 0)
        .toList();
    final past = _holidays.where((h) => h.date.compareTo(today) < 0).toList();

    return AsyncStateView(
      phase: phase,
      onRetry: () => reload(_fetch),
      onRefresh: () => reload(_fetch),
      errorTitle: 'تعذّر تحميل العطل الرسمية',
      errorSubtitle: errorText.isEmpty
          ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
          : errorText,
      emptyIcon: Icons.event_busy_rounded,
      emptyTitle: 'لا عطل رسمية معلنة',
      emptySubtitle:
          'التقويم يعمل بلا قائمة عطل: يرى المستخدم أيامه العادية فقط. أضِف '
          'عطلة هنا لتظهر تنبيهاً في منتقي الموعد وفي جدول العاملة',
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Reveal(
            index: 0,
            child: _HintCard(
              text:
                  'العطلة المعلنة تنبيه لا منع: المستخدم يبقى قادراً على الحجز '
                  'فيها، وتُعرض له قبل تأكيد الحجز وبجانب اليوم في الجدول.',
            ),
          ),
          const SizedBox(height: 16),
          if (upcoming.isEmpty)
            _HintCard(text: 'لا عطلة معلنة قادمة')
          else ...[
            Reveal(
              index: 0,
              child: const _SectionHeader(
                icon: Icons.event_busy_rounded,
                title: 'العطل القادمة',
              ),
            ),
            for (var i = 0; i < upcoming.length; i++)
              _holidayCard(upcoming[i], i),
          ],
          if (past.isNotEmpty) ...[
            const SizedBox(height: 18),
            const _SectionHeader(icon: Icons.history_rounded, title: 'عطل مضت'),
            for (var i = 0; i < past.length; i++) _holidayCard(past[i], i),
          ],
          const SizedBox(height: 10),
          Reveal(
            child: SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                onPressed: _addHoliday,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('إعلان عطلة رسمية'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _holidayCard(_HolidayRow holiday, int index) {
    return Reveal(
      index: index + 1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _Card(
          leading: const _Leading(
            icon: Icons.event_busy_rounded,
            color: AppColors.warning,
          ),
          title: holiday.name.isEmpty ? 'عطلة بدون اسم' : holiday.name,
          subtitle: holiday.dateLabel,
          actions: [
            _ActionButton(
              label: 'حذف',
              icon: Icons.delete_outline_rounded,
              color: AppColors.error,
              busy: busyId == holiday.id,
              onTap: () => _deleteHoliday(holiday),
            ),
          ],
        ),
      ),
    );
  }
}

/// عطلة جديدة: حقلا `POST /admin/holidays` — الاسم والتاريخ، بلا نوع ولا مدة.
class _HolidayFormSheet extends StatefulWidget {
  const _HolidayFormSheet();

  @override
  State<_HolidayFormSheet> createState() => _HolidayFormSheetState();
}

class _HolidayFormSheetState extends State<_HolidayFormSheet> {
  final _name = TextEditingController();
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// الغد أدنى مسموح: الخادم يرفض تاريخاً في الماضي، والتاريخ المحلي قد
  /// يسبق تاريخ الخادم بوقت قصير عند منتصف الليل.
  static DateTime get _minDate =>
      DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 1));

  Future<void> _pickDate() async {
    Haptics.light();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.compareTo(_minDate) >= 0 ? _date : _minDate,
      firstDate: _minDate,
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'اكتب اسم العطلة كما يعرفه المستخدم');
      return;
    }
    if (name.length > 80) {
      setState(() => _error = 'اسم العطلة 80 حرفاً على الأكثر');
      return;
    }
    Navigator.pop(context, {'date': dateKey(_date), 'name': name});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sheetField(_name, 'الاسم (مثال: عيد الفطر المبارك)'),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(iraqiWeekdayFullDate(_date)),
          ),
        ),
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            _error,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.error,
            ),
          ),
        ],
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.add_rounded, size: 19),
            label: const Text(
              'إعلان العطلة',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}
