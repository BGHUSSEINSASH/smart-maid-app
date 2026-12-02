import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api/api_client.dart';
import '../data/repository.dart';

// ---------------- Settlements ----------------

class SettlementsState {
  final List<SettlementRecord> records;
  final bool loading;
  final String? error;

  const SettlementsState({
    this.records = const [],
    this.loading = false,
    this.error,
  });
}

class SettlementsNotifier extends StateNotifier<SettlementsState> {
  SettlementsNotifier() : super(const SettlementsState()) {
    _load();
  }

  Future<void> _load() async {
    state = const SettlementsState(loading: true);
    try {
      final records = await TrustRepository.settlementHistory();
      if (!mounted) return;
      state = SettlementsState(records: records);
    } on ApiException catch (e) {
      if (!mounted) return;
      state = SettlementsState(error: e.message);
    }
  }

  Future<void> refresh() => _load();
}

final settlementsProvider =
    StateNotifierProvider<SettlementsNotifier, SettlementsState>(
      (ref) => SettlementsNotifier(),
    );

// ---------------- Disputes ----------------

class DisputesState {
  final List<DisputeRecord> records;
  final bool loading;
  final String? error;

  const DisputesState({
    this.records = const [],
    this.loading = false,
    this.error,
  });
}

class DisputesNotifier extends StateNotifier<DisputesState> {
  DisputesNotifier() : super(const DisputesState()) {
    _load();
  }

  Future<void> _load() async {
    state = const DisputesState(loading: true);
    try {
      final records = await TrustRepository.myDisputes();
      if (!mounted) return;
      state = DisputesState(records: records);
    } on ApiException catch (e) {
      if (!mounted) return;
      state = DisputesState(error: e.message);
    }
  }

  Future<void> refresh() => _load();
}

final disputesProvider = StateNotifierProvider<DisputesNotifier, DisputesState>(
  (ref) => DisputesNotifier(),
);

// ---------------- Admin audit ----------------

class AuditEntriesState {
  final List<AuditServerEntry> records;
  final bool loading;
  final String? error;

  const AuditEntriesState({
    this.records = const [],
    this.loading = false,
    this.error,
  });
}

class AuditEntriesNotifier extends StateNotifier<AuditEntriesState> {
  AuditEntriesNotifier() : super(const AuditEntriesState()) {
    _load();
  }

  Future<void> _load() async {
    state = const AuditEntriesState(loading: true);
    try {
      final records = await AuditRepository.entries();
      if (!mounted) return;
      state = AuditEntriesState(records: records);
    } on ApiException catch (e) {
      if (!mounted) return;
      state = AuditEntriesState(error: e.message);
    }
  }

  Future<void> refresh() => _load();
}

final auditEntriesProvider =
    StateNotifierProvider<AuditEntriesNotifier, AuditEntriesState>(
      (ref) => AuditEntriesNotifier(),
    );
