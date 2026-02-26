import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';

// ─────────────────────────────────────────────
// API Service Provider
// ─────────────────────────────────────────────
final apiServiceProvider = Provider<ApiService>((ref) => createApiService());

// ─────────────────────────────────────────────
// Auth Provider
// ─────────────────────────────────────────────
class AuthNotifier extends StateNotifier<UserModel?> {
  AuthNotifier() : super(null);

  Future<void> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString('email');
    final name = prefs.getString('name');
    final token = prefs.getString('token');
    if (email != null && token != null) {
      state = UserModel(
        id: 'u-001',
        name: name ?? email,
        email: email,
        token: token,
      );
    }
  }

  Future<void> login(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('email', user.email);
    await prefs.setString('name', user.name);
    await prefs.setString('token', user.token);
    state = user;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    state = null;
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, UserModel?>((ref) {
  return AuthNotifier();
});

// ─────────────────────────────────────────────
// Interviews Provider
// ─────────────────────────────────────────────
class InterviewsNotifier extends StateNotifier<AsyncValue<List<InterviewModel>>> {
  final ApiService _api;

  InterviewsNotifier(this._api) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async {
    state = const AsyncValue.loading();
    try {
      final interviews = await _api.getInterviews();
      state = AsyncValue.data(interviews);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<InterviewModel> create(InterviewModel data) async {
    final created = await _api.createInterview(data);
    final current = state.valueOrNull ?? [];
    state = AsyncValue.data([...current, created]);
    return created;
  }

  void updateStatus(String id, InterviewStatus status) {
    final current = state.valueOrNull;
    if (current == null) return;
    final updated = current.map((i) => i.id == id ? i.copyWith(status: status) : i).toList();
    state = AsyncValue.data(updated);
  }
}

final interviewsProvider =
    StateNotifierProvider<InterviewsNotifier, AsyncValue<List<InterviewModel>>>((ref) {
  return InterviewsNotifier(ref.read(apiServiceProvider));
});

// ─────────────────────────────────────────────
// Selected Interview Provider
// ─────────────────────────────────────────────
final selectedInterviewIdProvider = StateProvider<String?>((ref) => null);

// ─────────────────────────────────────────────
// Brief Provider
// ─────────────────────────────────────────────
final briefProvider = FutureProvider.family<BriefModel?, String>((ref, id) async {
  final api = ref.read(apiServiceProvider);
  return api.getInterviewBrief(id);
});

// ─────────────────────────────────────────────
// Packet Provider
// ─────────────────────────────────────────────
final packetProvider = FutureProvider.family<PacketModel?, String>((ref, id) async {
  final api = ref.read(apiServiceProvider);
  return api.getInterviewPacket(id);
});

// ─────────────────────────────────────────────
// Insights Provider
// ─────────────────────────────────────────────
final insightsProvider = FutureProvider.family<InsightsModel?, String>((ref, id) async {
  final api = ref.read(apiServiceProvider);
  return api.getInsights(id);
});

// ─────────────────────────────────────────────
// Summary Provider
// ─────────────────────────────────────────────
final summaryProvider = FutureProvider<InsightsSummaryModel>((ref) async {
  final api = ref.read(apiServiceProvider);
  return api.getInsightsSummary();
});

// ─────────────────────────────────────────────
// Sidebar Collapsed Provider
// ─────────────────────────────────────────────
final sidebarCollapsedProvider = StateProvider<bool>((ref) => false);

// ─────────────────────────────────────────────
// Calendar Selected Day
// ─────────────────────────────────────────────
final selectedDayProvider = StateProvider<DateTime>((ref) => DateTime.now());
