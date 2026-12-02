import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/api/api_client.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

/// تسميات عربية لحالة التذكرة وأولويتها كما يرسلهما الخادم بالإنجليزية.
/// قيمة غير معروفة تُعرض بنص الخادم كما هي بدل نسبها لحالة أخرى.
const Map<String, (String, Color)> _statusLabels = {
  'open': ('مفتوحة', AppColors.error),
  'in_progress': ('قيد المعالجة', AppColors.warning),
  'resolved': ('محلولة', AppColors.success),
  'closed': ('مغلقة', AppColors.muted),
};

const Map<String, (String, Color)> _priorityLabels = {
  'low': ('أولوية منخفضة', AppColors.muted),
  'medium': ('أولوية متوسطة', AppColors.primary),
  'high': ('أولوية عالية', AppColors.warning),
};

(String, Color) _labelled(
  Map<String, (String, Color)> table,
  String value,
  String fallback,
) => table[value] ?? (value.isEmpty ? fallback : value, AppColors.muted);

(String, Color) statusOf(String value) =>
    _labelled(_statusLabels, value, 'حالة غير محددة');

(String, Color) priorityOf(String value) =>
    _labelled(_priorityLabels, value, 'أولوية غير محددة');

/// زمن الخادم يُعرض نسبياً، ويعرض المصدر نفسه عند تعذّر التحليل.
String ago(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return iso.isEmpty ? 'بدون تاريخ' : iso;
  return timeAgo(dt);
}

/// تذكرة دعم واحدة كما يرسلها `GET /support/tickets`.
class _TicketRow {
  final String id;
  final String subject;
  final String description;
  final String category;
  final String priority;
  final String status;
  final String createdAt;

  /// ردّ الدعم كما حفظته الإدارة؛ فارغ ما لم يُجب أحد.
  final String reply;
  final String repliedAt;

  const _TicketRow({
    required this.id,
    required this.subject,
    required this.description,
    required this.category,
    required this.priority,
    required this.status,
    required this.createdAt,
    this.reply = '',
    this.repliedAt = '',
  });

  factory _TicketRow.from(Map<String, dynamic> j) => _TicketRow(
    id: j['id']?.toString() ?? '',
    subject: j['subject']?.toString() ?? '',
    description: j['description']?.toString() ?? '',
    category: j['category']?.toString() ?? '',
    priority: j['priority']?.toString() ?? '',
    status: j['status']?.toString() ?? '',
    createdAt: j['createdAt']?.toString() ?? '',
    reply: j['reply']?.toString() ?? '',
    repliedAt: j['repliedAt']?.toString() ?? '',
  );
}

/// تذاكر الدعم المسجَّل: تُقرأ من الخادم فقط، والتذكرة الجديدة تُفتح من
/// مسار `/support` نفسه حتى لا يوجد نموذج ثانٍ يخالف تحقق الخادم.
class MyTicketsScreen extends StatefulWidget {
  const MyTicketsScreen({super.key});

  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen> {
  List<_TicketRow> _tickets = const [];
  AsyncPhase _phase = AsyncPhase.loading;
  String _errorText = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _phase = AsyncPhase.loading;
      _errorText = '';
    });
    try {
      final res = await ApiClient.get('/support/tickets');
      final list = res['tickets'];
      setState(() {
        _tickets = [
          if (list is List)
            for (final e in list)
              if (e is Map<String, dynamic>) _TicketRow.from(e),
        ];
        _phase = _tickets.isEmpty ? AsyncPhase.empty : AsyncPhase.ready;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = AsyncPhase.error;
        _errorText = e.message;
      });
    }
  }

  Future<void> _openNewTicket() async {
    Haptics.light();
    final before = _tickets.length;
    await context.push('/support');
    if (!mounted) return;
    // المسار الموجود لا يُحدّث قائمة التذاكر، فتُعاد القراءة بعد الرجوع
    // حتى تظهر التذكرة الجديدة دون اختراع إضافة محلية.
    if (_tickets.length == before) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تذاكر الدعم'),
        actions: [
          if (_tickets.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 14),
              child: Center(
                child: Text(
                  '${_tickets.length} تذكرة',
                  style: TextStyle(fontSize: 12, color: context.mutedText),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: AsyncStateView(
          phase: _phase,
          onRetry: _load,
          onRefresh: _load,
          errorTitle: 'تعذّر تحميل تذاكرك',
          errorSubtitle: _errorText.isEmpty
              ? 'تحقق من اتصالك بالإنترنت وحاول مجدداً'
              : _errorText,
          emptyIcon: Icons.support_agent_rounded,
          emptyTitle: 'لا تذاكر بعد',
          emptySubtitle:
              'افتح تذكرة من زر «تذكرة جديدة» ويصلك الرد هنا وفي الإشعارات',
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            itemCount: _tickets.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => Reveal(
              index: i,
              child: _TicketCard(ticket: _tickets[i]),
            ),
          ),
        ),
      ),
      bottomNavigationBar: _NewTicketBar(onOpen: _openNewTicket),
    );
  }
}

class _TicketCard extends StatelessWidget {
  final _TicketRow ticket;
  const _TicketCard({required this.ticket});

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusColor) = statusOf(ticket.status);
    final (priorityLabel, priorityColor) = priorityOf(ticket.priority);
    final done = ticket.status == 'resolved' || ticket.status == 'closed';

    return PressableScale(
      onTap: () => _showDetail(context, ticket),
      child: SurfaceCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    ticket.subject.isEmpty
                        ? 'تذكرة بدون عنوان'
                        : ticket.subject,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      height: 1.45,
                      color: context.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    done
                        ? Icons.mark_email_read_rounded
                        : Icons.mark_email_unread_rounded,
                    size: 17,
                    color: statusColor,
                  ),
                ),
              ],
            ),
            if (ticket.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                ticket.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.7,
                  color: context.mutedText,
                ),
              ),
            ],
            if (ticket.reply.isNotEmpty) ...[
              const SizedBox(height: 10),
              _ReplyBlock(ticket: ticket, maxLines: 2),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Pill(label: statusLabel, color: statusColor),
                _Pill(label: priorityLabel, color: priorityColor),
                if (ticket.category.isNotEmpty)
                  _Pill(label: ticket.category, color: AppColors.primary),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 13,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      ago(ticket.createdAt),
                      style: TextStyle(fontSize: 11, color: context.mutedText),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// الوصف الكامل في نافذة: القائمة تعرض مقتطفاً فقط حتى لا تُطوى التفاصيل.
  void _showDetail(BuildContext context, _TicketRow ticket) {
    Haptics.light();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          ticket.subject.isEmpty ? 'تذكرة بدون عنوان' : ticket.subject,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ticket.description.isEmpty
                    ? 'لم يُرفق وصف بهذه التذكرة.'
                    : ticket.description,
                style: const TextStyle(fontSize: 13.5, height: 1.9),
              ),
              // النافذة تعرض الرد كاملاً؛ البطاقة تقتطعه لسطرين فقط.
              if (ticket.reply.isNotEmpty) ...[
                const SizedBox(height: 14),
                _ReplyBlock(ticket: ticket),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _Pill(
                    label: 'رقم التذكرة ${ticket.id.isEmpty ? '—' : ticket.id}',
                    color: AppColors.primary,
                  ),
                  _Pill(
                    label: statusOf(ticket.status).$1,
                    color: statusOf(ticket.status).$2,
                  ),
                  _Pill(
                    label: priorityOf(ticket.priority).$1,
                    color: priorityOf(ticket.priority).$2,
                  ),
                  if (ticket.category.isNotEmpty)
                    _Pill(label: ticket.category, color: AppColors.accent),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }
}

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

/// ردّ الدعم كما وصل من الإدارة؛ البطاقة تقتطعه والنافذة تعرضه كاملاً.
class _ReplyBlock extends StatelessWidget {
  final _TicketRow ticket;
  final int? maxLines;
  const _ReplyBlock({required this.ticket, this.maxLines});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.support_agent_rounded,
            size: 17,
            color: AppColors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'رد الدعم: ${ticket.reply}',
                  maxLines: maxLines,
                  overflow: maxLines == null ? null : TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.65,
                    color: context.ink,
                  ),
                ),
                if (maxLines == null && ticket.repliedAt.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    ago(ticket.repliedAt),
                    style: TextStyle(fontSize: 10.5, color: context.mutedText),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NewTicketBar extends StatelessWidget {
  final VoidCallback onOpen;
  const _NewTicketBar({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.surface,
        border: Border(top: BorderSide(color: context.stroke)),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'تراجَع التذاكر من فريق الدعم، والرد يصلك هنا',
                  style: TextStyle(fontSize: 11.5, color: context.mutedText),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text(
                    'تذكرة جديدة',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
