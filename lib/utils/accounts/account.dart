import 'package:PiliPlus/common/constants.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/refresh.dart';
import 'package:PiliPlus/models/common/account_type.dart';
import 'package:PiliPlus/utils/accounts.dart';
import 'package:PiliPlus/utils/accounts/grpc_headers.dart';
import 'package:PiliPlus/utils/id_utils.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/foundation.dart' show kDebugMode, debugPrint;
import 'package:hive_ce/hive.dart';

sealed class Account {
  Map<String, dynamic>? toJson() => null;

  Future<void>? onChange() => null;

  Set<AccountType> get type => const {};

  bool get activated => false;

  set activated(bool value) => throw UnimplementedError();

  String? get accessKey => throw UnimplementedError();

  DefaultCookieJar get cookieJar => throw UnimplementedError();

  String get csrf => throw UnimplementedError();

  Future<void> delete() => throw UnimplementedError();

  Map<String, String> get headers => throw UnimplementedError();

  Map<String, String> get grpcHeaders => throw UnimplementedError();

  bool get isLogin => throw UnimplementedError();

  int get mid => throw UnimplementedError();

  String? get refresh => throw UnimplementedError();

  const Account();
}

@HiveType(typeId: 9)
class LoginAccount extends Account {
  @override
  final bool isLogin = true;
  @override
  @HiveField(0)
  final DefaultCookieJar cookieJar;
  @override
  @HiveField(1)
  String? accessKey;
  @override
  @HiveField(2)
  String? refresh;
  @override
  @HiveField(3)
  final Set<AccountType> type;

  @HiveField(4)
  int? expiresIn;

  @override
  bool activated = false;

  @override
  late final int mid = int.parse(_midStr);

  @override
  late final Map<String, String> headers = {
    ...Constants.baseHeaders,
    'x-bili-mid': _midStr,
    'x-bili-aurora-eid': IdUtils.genAuroraEid(mid),
  };

  @override
  late final Map<String, String> grpcHeaders = GrpcHeaders.newHeaders(
    accessKey,
  );

  @override
  String get csrf => _csrf;
  late String _csrf =
      cookieJar.domainCookies['bilibili.com']!['/']!['bili_jct']!.cookie.value;

  void syncCsrfFromCookies() {
    final cookie = cookieJar
        .domainCookies['bilibili.com']?['/']?['bili_jct']
        ?.cookie
        .value;
    if (cookie != null) _csrf = cookie;
  }

  bool _hasDelete = false;

  @override
  Future<void> delete() {
    assert(_hasDelete = true);
    return Future.wait([cookieJar.deleteAll(), _box.delete(_midStr)]);
  }

  @override
  Future<void> onChange() async {
    assert(!_hasDelete);
    await _box.put(_midStr, this);
    await _box.flush();
  }

  @override
  Map<String, dynamic>? toJson() => {
    'cookies': cookieJar.toJson(),
    'accessKey': accessKey,
    'refresh': refresh,
    'type': type.map((i) => i.index).toList(),
    'expires_in': ?expiresIn,
  };

  late final String _midStr = cookieJar
      .domainCookies['bilibili.com']!['/']!['DedeUserID']!
      .cookie
      .value;

  late final Box<LoginAccount> _box = Accounts.account;

  LoginAccount(
    this.cookieJar,
    this.accessKey,
    this.refresh, [
    Set<AccountType>? type,
  ]) : type = type ?? {} {
    cookieJar.setBuvid3();
  }

  factory LoginAccount.fromJson(Map json) => LoginAccount(
    BiliCookieJar.fromJson(json['cookies']),
    json['accessKey'],
    json['refresh'],
    (json['type'] as Iterable?)?.map((i) => AccountType.values[i]).toSet(),
  )..expiresIn = json['expires_in'] as int?;

  static int get _nowInSeconds => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  Future<void> refreshTokenIfNeeded() async {
    try {
      var expiresIn = this.expiresIn;
      if (expiresIn == null) {
        final oauthInfo = await RefreshHttp.oauthInfo(this);
        if (oauthInfo case Success(:final response)) {
          this.expiresIn = expiresIn =
              _nowInSeconds + (response['expires_in'] as int);
          await onChange();
        }
      }
      if (expiresIn == null) return;

      final expiresInDays =
          (expiresIn - _nowInSeconds) / Duration.secondsPerDay;
      if (expiresInDays >= 5) return;

      final refreshToken = await RefreshHttp.refreshToken(this);
      if (refreshToken case Success(:final response)) {
        if (response['status'] != 0) return;

        final cookies = (response['cookie_info'] as Map)['cookies'] as List;
        final session =
            cookies.firstWhere((e) => e['name'] == 'SESSDATA')['value']
                as String;
        final confirm = await RefreshHttp.confirmRefresh(
          this,
          session: session,
        );
        if (!confirm.isSuccess) return;

        final tokenInfo = response['token_info'] as Map;
        accessKey = tokenInfo['access_token'] as String;
        refresh = tokenInfo['refresh_token'] as String;
        expiresIn = _nowInSeconds + (tokenInfo['expires_in'] as int);
        this.expiresIn = expiresIn;

        final domainCookies = (cookieJar.domainCookies['bilibili.com'] ??= {
          '/': {},
        })['/']!;
        void saveCookie(String key, String value) {
          domainCookies[key] = SerializableCookie(
            Cookie(key, value)..setBiliDomain(),
          );
        }

        saveCookie('SESSDATA', session);
        for (final cookie in cookies) {
          switch (cookie['name']) {
            case 'bili_jct':
              saveCookie('bili_jct', cookie['value'] as String);
              _csrf = cookie['value'] as String;
            case 'DedeUserID':
              saveCookie('DedeUserID', cookie['value'] as String);
            case 'DedeUserID__ckMd5':
              saveCookie('DedeUserID__ckMd5', cookie['value'] as String);
            case 'sid':
              saveCookie('sid', cookie['value'] as String);
          }
        }
        saveCookie('b_nut', _nowInSeconds.toString());
        grpcHeaders
          ..clear()
          ..addAll(GrpcHeaders.newHeaders(accessKey));
        await onChange();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('refresh token failed: $e');
    }
  }

  @override
  int get hashCode => mid.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is LoginAccount && mid == other.mid);
}

class AnonymousAccount extends Account {
  @override
  final bool isLogin = false;
  @override
  final DefaultCookieJar cookieJar = DefaultCookieJar()..setBuvid3();
  @override
  final String? accessKey = null;
  @override
  final String? refresh = null;
  @override
  final Set<AccountType> type = {};
  @override
  final int mid = 0;
  @override
  final String csrf = '';
  @override
  final Map<String, String> headers = Constants.baseHeaders;

  @override
  final Map<String, String> grpcHeaders = GrpcHeaders.newHeaders();

  @override
  bool activated = false;

  @override
  Future<void> delete() {
    grpcHeaders['x-bili-fawkes-req-bin'] = GrpcHeaders.fawkes;
    return cookieJar.deleteAll().whenComplete(cookieJar.setBuvid3);
  }

  static final _instance = AnonymousAccount._();

  AnonymousAccount._();

  factory AnonymousAccount() => _instance;

  @override
  int get hashCode => cookieJar.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AnonymousAccount && cookieJar == other.cookieJar);
}

extension BiliCookie on Cookie {
  void setBiliDomain([String domain = '.bilibili.com']) {
    this.domain = domain;
    httpOnly = false;
    path = '/';
  }
}

extension BiliCookieJar on DefaultCookieJar {
  Map<String, String> toJson() {
    final cookies = domainCookies['bilibili.com']?['/'] ?? const {};
    return {for (final i in cookies.values) i.cookie.name: i.cookie.value};
  }

  List<Cookie> toList() =>
      domainCookies['bilibili.com']?['/']?.entries
          .map((i) => i.value.cookie)
          .toList() ??
      [];

  void setBuvid3() {
    (domainCookies['bilibili.com'] ??= {
      '/': {},
    })['/']!['buvid3'] ??= SerializableCookie(
      Cookie('buvid3', IdUtils.genBuvid3())..setBiliDomain(),
    );
  }

  static DefaultCookieJar fromJson(Map json) =>
      DefaultCookieJar(ignoreExpires: true)
        ..domainCookies['bilibili.com'] = {
          '/': {
            for (final i in json.entries)
              i.key: SerializableCookie(
                Cookie(i.key, i.value)..setBiliDomain(),
              ),
          },
        };

  static DefaultCookieJar fromList(List cookies) =>
      DefaultCookieJar(ignoreExpires: true)
        ..domainCookies['bilibili.com'] = {
          '/': {
            for (final i in cookies)
              i['name']!: SerializableCookie(
                Cookie(i['name']!, i['value']!)..setBiliDomain(),
              ),
          },
        };
}

final class NoAccount extends Account {
  const NoAccount();
}
