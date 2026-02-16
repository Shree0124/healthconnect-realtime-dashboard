
import 'dart:convert';
import 'package:crypto/crypto.dart';


class AppSalt {
  static const String _packageName = String.fromEnvironment(
    'APP_PACKAGE_NAME',
    defaultValue: 'com.archlelabs.healthdashboard',
  );

  static const String _firstCommitHash = "c067328c1335a72d0c5a3ade5245187f0fb8d8d1";
  
  // String.fromEnvironment(
  //   'FIRST_GIT_COMMIT',
  //   defaultValue: '',
  // );

  static String compute() {
    if (_firstCommitHash.isEmpty) {
      return 'pending_git_init';
    }
    final input = '$_packageName:$_firstCommitHash';
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  static String get value => compute();
}
