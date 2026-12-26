import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/account.dart';
import '../data/cloud_data.dart';
import '../data/firebase_backend.dart';
import '../data/user_data.dart';
import 'providers.dart';

final backendProvider = FutureProvider<Backend?>((ref) => connectFirebase());

final accountProvider = StreamProvider<Account?>((ref) async* {
  final backend = await ref.watch(backendProvider.future);
  if (backend == null) {
    yield null;
  } else {
    yield* backend.accounts.changes;
  }
});

final syncFailedProvider = StateProvider<bool>((ref) => false);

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

const _joinedKey = 'cloud_joined';
const _lastKey = 'cloud_last';

class _CloudSync {
  _CloudSync(this._ref, this._cloud, this._uid);

  final Ref _ref;
  final CloudStore _cloud;
  final String _uid;

  StreamSubscription<CloudData>? _watching;
  bool _starting = false;
  bool _stopped = false;

  CloudData? _saved;

  CloudData _applied = const {};

  SharedPreferences get _prefs => _ref.read(prefsProvider);

  Future<void> start() async {
    if (_starting || _watching != null || _stopped) return;
    _starting = true;
    try {
      if (_prefs.getString(_joinedKey) == _uid) {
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
      _fail(error);
    } finally {
      _starting = false;
    }
  }

  Future<void> _join() async {
    final cloud = await _cloud.load(_uid);
    if (_stopped) return;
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
    unawaited(_cloud.save(_uid, changes).catchError(_fail));
  }

  void _fail(Object error) {
    debugPrint('Sync: $error');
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

  Future<void> signOut() async {
    await _backend.accounts.signOut();
    await _ref.read(prefsProvider).remove(_joinedKey);
  }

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
      await prefs.remove(_joinedKey);
      _ref.invalidate(cloudSyncProvider);
      throw const AccountFailure(AccountProblem.other);
    }
    await prefs.remove(_joinedKey);
    await prefs.remove(_lastKey);
    return true;
  }
}
