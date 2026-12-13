import 'dart:developer';

/// Runs [body] between `setLoading(true)` and `setLoading(false)`, so loading is always reset.
/// Returns the error [body] threw, or null on success.
Future<Object?> runGuarded(Future<void> Function() body, {required void Function(bool loading) setLoading}) async {
  setLoading(true);
  try {
    await body();
    return null;
  } catch (e, st) {
    log('runGuarded body failed', error: e, stackTrace: st);
    return e;
  } finally {
    setLoading(false);
  }
}
