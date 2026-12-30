import 'package:flutter/foundation.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/user_error_message.dart';
import 'insights_models.dart';
import 'insights_repository.dart';

/// Data layar Wawasan: tampilkan data yang sudah ada di server dulu, lalu
/// perbarui setelah server selesai menarik data terbaru dari platform.
class InsightsController extends ChangeNotifier {
  InsightsController({InsightsRepository? repository})
    : _repository = repository ?? InsightsRepository();

  final InsightsRepository _repository;

  int _days = 7;
  String? _platform;
  String? _postType;
  InsightsPerformance? _performance;
  List<InsightsComment>? _comments;
  String? _error;
  bool _refreshing = false;
  bool _disposed = false;
  int _request = 0;

  int get days => _days;
  String? get platform => _platform;
  String? get postType => _postType;
  InsightsPerformance? get performance => _performance;
  List<InsightsComment>? get comments => _comments;
  String? get error => _error;
  bool get refreshing => _refreshing;

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    _error = null;
    _notify();
    try {
      await _load();
      try {
        await _repository.sync();
        await _load();
      } on ApiException {
        // Data tersimpan sudah tampil; pembaruan dicoba lagi lain kali.
      }
    } on ApiException catch (error) {
      _error = formatUserError(error, fallback: 'Wawasan belum bisa dimuat.');
    } catch (error) {
      _error = formatUserError(error, fallback: 'Wawasan belum bisa dimuat.');
    } finally {
      _refreshing = false;
      _notify();
    }
  }

  Future<void> setFilter({
    required int days,
    required String? platform,
    required String? postType,
  }) async {
    _days = days;
    _platform = platform;
    _postType = postType;
    _performance = null;
    _error = null;
    _notify();
    try {
      await _loadPerformance();
    } on ApiException catch (error) {
      _error = formatUserError(error, fallback: 'Wawasan belum bisa dimuat.');
    } catch (error) {
      _error = formatUserError(error, fallback: 'Wawasan belum bisa dimuat.');
    }
    _notify();
  }

  Future<void> toggleResolved(InsightsComment comment) async {
    final resolved = !comment.isResolved;
    await _repository.setResolved(comment.id, resolved);
    _replace(comment.id, (item) => item.copyWith(isResolved: resolved));
  }

  Future<void> reply(InsightsComment comment, String text) async {
    await _repository.reply(comment.id, text);
    _replace(
      comment.id,
      (item) => item.copyWith(isResolved: true, reply: text),
    );
  }

  Future<void> _load() => Future.wait([
    _loadPerformance(),
    _repository.comments().then((value) => _comments = value),
  ]).then((_) => _notify());

  Future<void> _loadPerformance() async {
    final request = ++_request;
    final result = await _repository.performance(
      days: _days,
      platform: _platform,
      postType: _postType,
    );
    // Filter keburu diganti: jawaban lama tidak dipakai.
    if (request == _request) _performance = result;
  }

  void _replace(
    String id,
    InsightsComment Function(InsightsComment item) change,
  ) {
    _comments = [
      for (final item in _comments ?? const <InsightsComment>[])
        item.id == id ? change(item) : item,
    ];
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _repository.close();
    super.dispose();
  }
}
