import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/outbox.dart';
import '../core/nav/app_nav.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../core/ui/time_format.dart';
import 'app_sheet.dart';
import 'motion.dart';

/// شريط الكتابات التي لم يستقبلها الخادم بعد.
///
/// كل شاشة تُؤجل كتابةً تعد المستخدم أنها «ستُرسل عند عودة الشبكة»؛ هذا
/// الشريط هو دليل الوعد أو كذبه: يعرض العدد الحقيقي من الصف، ويسمّي كل
/// كتابة، ولا يختفي إلا حين يفرغ الصف فعلاً.
class PendingWritesBar extends ConsumerWidget {
  const PendingWritesBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(outboxProvider);
    if (pending.isEmpty) return const SizedBox.shrink();
    final sync = ref.watch(outboxSyncProvider);
    final count = pending.length;

    return Material(
      color: AppColors.accent.withValues(alpha: 0.14),
      child: SafeArea(
        bottom: false,
        // الشريط كله هدف واحد قابل للضغط: كلمة «التفاصيل» الصغيرة في زاويته
        // كانت الهدف الوحيد وتحتها حدّ ٤٨، والحال أن الصفّ كله هو المطلوب.
        child: PressableScale(
          onTap: () => _openSheet(context, ref),
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(
                  sync.running
                      ? Icons.sync_rounded
                      : Icons.cloud_upload_rounded,
                  size: 16,
                  color: AppColors.accent,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    sync.running
                        ? 'جارٍ إرسال $count كتابة معلّقة…'
                        : '$count كتابة بانتظار الشبكة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                ),
                Semantics(
                  label: 'تفاصيل الكتابات المعلّقة',
                  child: Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(width: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSheet(BuildContext context, WidgetRef ref) {
    Haptics.light();
    showAppSheet<void>(
      context: context,
      title: 'بانتظار الإرسال',
      subtitle:
          'هذه الإجراءات محفوظة على جهازك ولم تصل للخادم بعد. تبقى مرتّبة '
          'حسب وقتها وتُرسل كما هي عند أول اتصال يعمل.',
      builder: (ctx) => const _PendingWritesBody(),
      footer: const _PendingWritesFooter(),
    );
  }
}

/// جسم السحابة: الكتابات المعلّبة بترتيبها، أو خبرٌ صادق حين لا شيء معلّق.
class _PendingWritesBody extends ConsumerWidget {
  const _PendingWritesBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(outboxProvider);
    final sync = ref.watch(outboxSyncProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pending.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              'أُرسل كل شيء — لا شيء معلّق.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: context.ink),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            // التمرير للسحابة نفسها: قائمتان متداخلتان تسرقان إصبع المستخدم.
            physics: const NeverScrollableScrollPhysics(),
            itemCount: pending.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _PendingWriteRow(write: pending[i]),
          ),
        // نتيجة آخر محاولة تبقى مرئية: «جرّبتُ وأرسلتُ» أو «الشبكة منقطعة».
        if (sync.message != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.stroke),
            ),
            child: Text(
              sync.message!,
              style: TextStyle(fontSize: 12, height: 1.7, color: context.ink),
            ),
          ),
        ],
      ],
    );
  }
}

/// أزرار السحابة ثابتة أسفلها: «أرسل الآن» يبقى في اليد مهما طالت القائمة.
class _PendingWritesFooter extends ConsumerWidget {
  const _PendingWritesFooter();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(outboxProvider);
    final sync = ref.watch(outboxSyncProvider);

    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: sync.running || pending.isEmpty
                ? null
                : () => ref.read(outboxSyncProvider.notifier).sync(),
            icon: sync.running
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_upload_rounded, size: 18),
            label: Text(sync.running ? 'جارٍ الإرسال' : 'أرسل الآن'),
          ),
        ),
        const SizedBox(width: 10),
        TextButton(
          onPressed: pending.isEmpty
              ? null
              : () => _confirmDiscard(context, ref, pending.length),
          child: const Text('تجاهلها'),
        ),
      ],
    );
  }

  /// الحذف من الصف يعني أن الإجراء لن يصل للخادم أبداً، فهو يحتاج تأكيداً
  /// صريحاً لا لمسة واحدة.
  Future<void> _confirmDiscard(
    BuildContext context,
    WidgetRef ref,
    int count,
  ) async {
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تجاهل الكتابات المعلّقة؟'),
        content: Text(
          'سيُحذف $count إجراء من الجهاز ولن يُرسل للخادم. ما فعلته محلياً '
          'في التطبيق يبقى كما هو.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('تجاهل'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(outboxProvider.notifier).clear();
    navigator.pop();
  }
}

class _PendingWriteRow extends StatelessWidget {
  final PendingWrite write;
  const _PendingWriteRow({required this.write});

  static String _methodLabel(String method) => switch (method) {
    'POST' => 'إضافة',
    'PATCH' => 'تعديل',
    'DELETE' => 'حذف',
    _ => 'إجراء',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.stroke),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              _methodLabel(write.method),
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                color: AppColors.accent,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              write.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            timeAgo(write.at),
            style: TextStyle(fontSize: 11, color: context.mutedText),
          ),
        ],
      ),
    );
  }
}
