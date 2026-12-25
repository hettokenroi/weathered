import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Thông tin dự án Firebase. Các mã này không phải bí mật, dữ liệu được bảo vệ
/// bằng firestore.rules. [firebaseOptions] trả về null thì app chạy
/// không có đăng nhập.
FirebaseOptions? get firebaseOptions {
  if (kIsWeb) return _web;
  return defaultTargetPlatform == TargetPlatform.android ? _android : null;
}

const FirebaseOptions _web = FirebaseOptions(
  apiKey: 'AIzaSyAAEnO70yry7ck2qmtUBn4_uk1hs61TWhM',
  appId: '1:753830107804:web:be6789ff5240a055016b59',
  messagingSenderId: '753830107804',
  projectId: 'weathered-vn',
  authDomain: 'weathered-vn.firebaseapp.com',
);
const FirebaseOptions _android = FirebaseOptions(
  apiKey: 'AIzaSyCQDkX65rnsE-ezDQUXwMoxP7D0kbzmeH0',
  appId: '1:753830107804:android:84d71620353e016e016b59',
  messagingSenderId: '753830107804',
  projectId: 'weathered-vn',
);

/// Mã OAuth kiểu Web của dự án, Android cần để đăng nhập Google.
const googleServerClientId =
    '753830107804-v1td5lfnc4omshvic6oa5m4ocskkl3do.apps.googleusercontent.com';
