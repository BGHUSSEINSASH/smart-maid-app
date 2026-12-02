import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ui/time_format.dart';
import '../core/theme/adaptive.dart';
import '../core/theme/app_theme.dart';
import '../providers/currency_provider.dart';
import '../providers/wallet_provider.dart';
import '../widgets/motion.dart';
import '../widgets/state_views.dart';

/// محفظة القراءة فقط: الرصيد والسجل يأتيان من الخادم، ولا يوجد في الشاشة أي زر
/// يزيد الرصيد أو يسحبه — الشحن والسحب يحتاجان مزوّد دفع فعلي.
class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(walletProvider.notifier).refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final wallet = ref.watch(walletProvider);
    final phase = wallet.error != null
        ? AsyncPhase.error
        : wallet.loading
        ? AsyncPhase.loading
        : AsyncPhase.ready;

    Future<void> retry() => ref.read(walletProvider.notifier).refresh();

    return Scaffold(
      appBar: AppBar(title: const Text('محفظة Servi')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: retry,
          child: AsyncStateView(
            phase: phase,
            onRetry: retry,
            errorTitle: 'تعذّر تحميل المحفظة',
            errorSubtitle:
                wallet.error ?? 'تحقق من اتصالك بالإنترنت وحاول مجدداً',
            child: _WalletBody(wallet: wallet),
          ),
        ),
      ),
    );
  }
}

class _WalletBody extends StatelessWidget {
  final WalletState wallet;
  const _WalletBody({required this.wallet});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Reveal(index: 0, child: const _BalanceCard()),
        const SizedBox(height: 24),
        Text(
          wallet.transactions.isEmpty
              ? 'سجل المعاملات'
              : 'سجل المعاملات (${wallet.transactions.length})',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: context.ink,
          ),
        ),
        const SizedBox(height: 12),
        if (wallet.transactions.isEmpty)
          const AppEmptyState(
            icon: Icons.receipt_long_rounded,
            title: 'لا معاملات بعد',
            subtitle: 'تُسجَّل هنا المدفوعات والاسترجاعات بعد إتمام خدماتك',
          )
        else
          ...wallet.transactions.indexed.map(
            (e) => Reveal(
              index: e.$1 + 1,
              child: _TxTile(tx: e.$2),
            ),
          ),
      ],
    );
  }
}

class _BalanceCard extends ConsumerWidget {
  const _BalanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider);
    final currency = ref.watch(currencyProvider);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: AppColors.balanceGradient,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_rounded,
                color: Colors.white70,
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                'الرصيد الحالي',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            label: 'الرصيد الحالي',
            child: Text(
              currency.format(wallet.balanceUsd),
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'الشحن والسحب غير مفعّلين في هذا الإصدار. الدفع نقداً بعد إتمام '
            'الخدمة، ويظهر هنا ما مرّ عبر المنصة من مدفوعات واسترجاعات.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _TxTile extends ConsumerWidget {
  final WalletTransaction tx;
  const _TxTile({required this.tx});

  static const Map<WalletTxType, IconData> _icons = {
    WalletTxType.topup: Icons.add_card_rounded,
    WalletTxType.payment: Icons.shopping_bag_rounded,
    WalletTxType.withdrawal: Icons.upload_rounded,
    WalletTxType.earning: Icons.trending_up_rounded,
    WalletTxType.refund: Icons.replay_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    final color = tx.isCredit ? AppColors.success : AppColors.error;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(_icons[tx.type], size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: context.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    iraqiDateTime(tx.date),
                    style: TextStyle(fontSize: 11, color: context.mutedText),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${tx.amountUsd > 0 ? '+' : ''}${currency.format(tx.amountUsd)}',
              style: TextStyle(fontWeight: FontWeight.w800, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
