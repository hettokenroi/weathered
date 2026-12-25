import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/account.dart';
import '../data/cloud_data.dart';
import '../data/firebase_backend.dart';
import '../data/user_data.dart';
import 'providers.dart';

/// null khi app chưa gắn Firebase. Kết nối chạy nền, không chặn lúc mở app.
final backendProvider = FutureProvider<Backend?>((ref) => connectFirebase());

final accountProvider = StreamProvider<Account?>((ref) async* {
  final backend = await ref.watch(backendProvider.future);
  if (backend == null) {
    yield null;
  } else {
    yield* backend.accounts.changes;
  }
});

/// true khi lần đồng bộ gần nhất bị lỗi.
final syncFailedProvider = StateProvider<bool>((ref) => false);

/// Giữ thành phố và đơn vị khớp với tài khoản trong lúc đăng nhập.
final cloudSyncProvider = Provider<void>((ref) {
  final backend = ref.watch(backendProvider).valueOrNull;
  final uid = ref.watch(accountProvider.select((it) => it.valueOrNull?.uid));
  if (backend == null || uid == null) return;
  final sync = _CloudSync(ref, backend.cloud, uid);
  ref
    ..listen(userProvider, (_, user) => sync.push(user))
    ..listen(onlineProvider, (_, online) {
      if (online.valueOrNull ?? false) unawaited(sync.start());
    })
    ..onDispose(sync.stop);
  unawaited(sync.start());
});

/// Tài khoản đã nhập chung dữ liệu với máy này, bỏ khi đăng xuất.
const _joinedKey = 'cloud_joined';

/// Tài khoản dùng gần nhất trên máy này, giữ cả sau khi đăng xuất.
const _lastKey = 'cloud_last';

class _CloudSync {
  _CloudSync(this._ref, this._cloud, this._uid);

  final Ref _ref;
  final CloudStore _cloud;
  final String _uid;

  StreamSubscription<CloudData>? _watching;
  bool _starting = false;
  bool _stopped = false;

  /// Thành phố đúng như đang nằm trên máy chủ, null khi chưa nhập chung xong.
  CloudData? _saved;

  /// Dữ liệu trên máy ở lần khớp gần nhất.
  CloudData _applied = const {};

  SharedPreferences get _prefs => _ref.read(prefsProvider);

  Future<void> start() async {
    if (_starting || _watching != null || _stopped) return;
    _starting = true;
    try {
      if (_prefs.getString(_joinedKey) == _uid) {
        // Lần mở trước đã khớp, nên sửa được ngay mà không chờ máy chủ.
        _saved = _applied = toCloud(_ref.read(userProvider));
      } else {
        await _join();
      }
      if (_stopped) return;
      _watching = _cloud
          .watch(_uid)
          .listen(
            _receive,
            onError: (Object error) {
              _watching = null;
              _fail(error);
            },
          );
    } catch (error) {
      // Thường là mất mạng, có mạng lại thì start() được gọi lần nữa.
      _fail(error);
    } finally {
      _starting = false;
    }
  }

  Future<void> _join() async {
    final cloud = await _cloud.load(_uid);
    if (_stopped) return;
    // Danh sách trên máy là của tài khoản khác thì không trộn vào.
    final last = _prefs.getString(_lastKey);
    final before = _ref.read(userProvider);
    final user = joinCloud(
      before,
      cloud,
      keepPlaces: last == null || last == _uid,
    );
    _saved = cloud ?? const {};
    _applied = cloud == null ? const {} : toCloud(withCloud(before, cloud));
    _ref.read(userProvider.notifier).replace(user);
    push(user);
    await _prefs.setString(_joinedKey, _uid);
    await _prefs.setString(_lastKey, _uid);
  }

  void _receive(CloudData cloud) {
    if (_stopped) return;
    final before = _ref.read(userProvider);
    final user = withCloud(before, cloud);
    _saved = cloud;
    _applied = toCloud(user);
    if (cloudChanges(toCloud(before), _applied).isNotEmpty) {
      _ref.read(userProvider.notifier).replace(user);
    }
    _ref.read(syncFailedProvider.notifier).state = false;
  }

  /// Gửi những gì người dùng vừa đổi trên máy này.
  void push(UserData user) {
    final saved = _saved;
    if (saved == null || _stopped) return;
    final next = toCloud(user);
    if (cloudChanges(_applied, next).isEmpty) return;
    final changes = {
      ...cloudChanges(_applied, next),
      ...cloudChanges({'places': saved['places']}, {'places': next['places']}),
    };
    _saved = _applied = next;
    // Mất mạng thì Firestore tự giữ lại rồi gửi sau, nên không chờ ở đây.
    unawaited(_cloud.save(_uid, changes).catchError(_fail));
  }

  void _fail(Object error) {
    debugPrint('Đồng bộ: $error');
    if (!_stopped) _ref.read(syncFailedProvider.notifier).state = true;
  }

  void stop() {
    _stopped = true;
    unawaited(_watching?.cancel());
  }
}

final accountActionsProvider = Provider(AccountActions.new);

class AccountActions {
  AccountActions(this._ref);
  final Ref _ref;

  Backend get _backend => _ref.read(backendProvider).requireValue!;

  /// Đăng xuất. Thành phố vẫn còn trên máy.
  Future<void> signOut() async {
    await _backend.accounts.signOut();
    await _ref.read(prefsProvider).remove(_joinedKey);
  }

  /// Xoá tài khoản và dữ liệu trên máy chủ. Trả về false nếu người dùng tự huỷ.
  Future<bool> delete(Account account, {String? password}) async {
    final accounts = _backend.accounts;
    if (!await accounts.confirmIdentity(password: password)) return false;
    final prefs = _ref.read(prefsProvider);
    try {
      await _backend.cloud
          .delete(account.uid)
          .timeout(const Duration(seconds: 15));
      await accounts.delete();
    } catch (_) {
      // Tài khoản vẫn còn thì gửi lại dữ liệu từ máy này lên.
      await prefs.remove(_joinedKey);
      _ref.invalidate(cloudSyncProvider);
      throw const AccountFailure(AccountProblem.other);
    }
    await prefs.remove(_joinedKey);
    await prefs.remove(_lastKey);
    return true;
  }
}
