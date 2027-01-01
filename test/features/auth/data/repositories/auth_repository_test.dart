import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:prro/core/config/network_timeouts.dart';
import 'package:prro/core/data/outlet_scope.dart';
import 'package:prro/core/network/api_client_i.dart';
import 'package:prro/core/security/token_storage_i.dart';
import 'package:prro/features/auth/data/repositories/auth_repository.dart';
import 'package:prro/features/auth/domain/entities/auth_user.dart';
import 'package:prro/features/auth/domain/repositories/auth_repository_i.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talker/talker.dart';

class MockApiClient extends Mock implements ApiClientI {}

class MockTokenStorage extends Mock implements TokenStorageI {}

class _FakeRequestOptions extends Fake implements RequestOptions {}

/// Builds an unsigned JWT-shaped token with the given claims, so restore's
/// expiry check sees the same shape a real backend issues.
String _jwt(Map<String, dynamic> claims) {
  String segment(Map<String, dynamic> map) =>
      base64Url.encode(utf8.encode(jsonEncode(map))).replaceAll('=', '');
  return '${segment({'alg': 'HS256', 'typ': 'JWT'})}.${segment(claims)}.sig';
}

Response<dynamic> _resp({
  int status = 200,
  Map<String, dynamic>? body,
  String? bearer,
}) {
  final headers = Headers.fromMap({
    if (bearer != null) 'authorization': [bearer],
  });
  return Response<dynamic>(
    requestOptions: RequestOptions(path: '/auth/login'),
    statusCode: status,
    data: body,
    headers: headers,
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeRequestOptions());
    registerFallbackValue(<String, dynamic>{});
  });

  late MockApiClient apiClient;
  late MockTokenStorage tokenStorage;
  late SharedPreferences prefs;
  late AuthRepositoryImpl repo;

  setUp(() async {
    apiClient = MockApiClient();
    tokenStorage = MockTokenStorage();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();

    when(
      () => tokenStorage.saveSession(
        accessToken: any(named: 'accessToken'),
        refreshToken: any(named: 'refreshToken'),
      ),
    ).thenAnswer((_) async {});
    when(() => tokenStorage.clear()).thenAnswer((_) async {});

    repo = AuthRepositoryImpl(
      tokenStorage: tokenStorage,
      apiClient: apiClient,
      prefs: prefs,
      outlets: OutletSession(prefs),
      talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
    );
  });

  void stubLogin(Response<dynamic> response) {
    when(
      () => apiClient.post(
        any<String>(),
        data: any<dynamic>(named: 'data'),
        timeout: any(named: 'timeout'),
      ),
    ).thenAnswer((_) async => response);
  }

  void stubRestore({String? accessToken}) {
    when(
      () => tokenStorage.hasValidSession(),
    ).thenAnswer((_) async => accessToken != null && accessToken.isNotEmpty);
    when(
      () => tokenStorage.getAccessToken(),
    ).thenAnswer((_) async => accessToken);
  }

  group('F9: role parsing', () {
    test('maps cashier to cashier', () async {
      stubLogin(
        _resp(
          bearer: 'Bearer tok',
          body: {
            'data': {
              'id': 1,
              'role': 'cashier',
              'outlet_id': 1,
              'refresh_token': 'r',
            },
          },
        ),
      );
      final user = await repo.login(username: 'cashier', password: 'p');
      expect(user.role, UserRole.cashier);
    });

    test('maps admin to admin', () async {
      stubLogin(
        _resp(
          bearer: 'Bearer tok',
          body: {
            'data': {'id': 1, 'role': 'admin', 'outlet_id': 1},
          },
        ),
      );
      final user = await repo.login(username: 'a', password: 'p');
      expect(user.role, UserRole.admin);
    });

    test('F9: throws invalidCredentials on unknown role', () async {
      stubLogin(
        _resp(
          bearer: 'Bearer tok',
          body: {
            'data': {'id': 1, 'role': 'supervisor', 'outlet_id': 1},
          },
        ),
      );
      expect(
        () => repo.login(username: 'a', password: 'p'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.invalidCredentials,
          ),
        ),
      );
    });
  });

  group('F5: outlet resolution with fallback', () {
    test('missing outlet in login body falls back to GET /retail-outlets/ '
        'and uses the first outlet', () async {
      stubLogin(
        _resp(
          bearer: 'Bearer tok',
          body: {
            'data': {'id': 1, 'role': 'cashier', 'refresh_token': 'r'},
          },
        ),
      );
      when(
        () => apiClient.get(
          any<String>(),
          headers: any(named: 'headers'),
          timeout: any(named: 'timeout'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/retail-outlets/'),
          statusCode: 200,
          data: {
            'data': [
              {'id': 5, 'name': 'Outlet A'},
              {'id': 6, 'name': 'Outlet B'},
            ],
          },
        ),
      );

      final user = await repo.login(username: 'a', password: 'p');

      expect(user.role, UserRole.cashier);
      expect(prefs.getInt('outlet_id'), 5);
      verify(
        () => apiClient.get(
          '/retail-outlets/',
          headers: {'Authorization': 'Bearer tok'},
          timeout: NetworkTimeouts.auth,
        ),
      ).called(1);
    });

    test('fallback skips zero ids and takes the first usable outlet', () async {
      stubLogin(
        _resp(
          bearer: 'Bearer tok',
          body: {
            'data': {'id': 1, 'role': 'cashier'},
          },
        ),
      );
      when(
        () => apiClient.get(
          any<String>(),
          headers: any(named: 'headers'),
          timeout: any(named: 'timeout'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/retail-outlets/'),
          statusCode: 200,
          data: {
            'data': [
              {'id': 0},
              {'id': 9},
            ],
          },
        ),
      );

      await repo.login(username: 'a', password: 'p');

      expect(prefs.getInt('outlet_id'), 9);
    });

    test('empty outlet list is treated as invalid credentials', () async {
      stubLogin(
        _resp(
          bearer: 'Bearer tok',
          body: {
            'data': {'id': 1, 'role': 'cashier'},
          },
        ),
      );
      when(
        () => apiClient.get(
          any<String>(),
          headers: any(named: 'headers'),
          timeout: any(named: 'timeout'),
        ),
      ).thenAnswer(
        (_) async => Response<dynamic>(
          requestOptions: RequestOptions(path: '/retail-outlets/'),
          statusCode: 200,
          data: const {'data': <Map<String, dynamic>>[]},
        ),
      );

      expect(
        () => repo.login(username: 'a', password: 'p'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.invalidCredentials,
          ),
        ),
      );
      expect(prefs.getInt('outlet_id'), isNull);
    });

    test(
      'outlet list call failure is treated as invalid credentials',
      () async {
        stubLogin(
          _resp(
            bearer: 'Bearer tok',
            body: {
              'data': {'id': 1, 'role': 'cashier', 'outlet_id': 0},
            },
          ),
        );
        when(
          () => apiClient.get(
            any<String>(),
            headers: any(named: 'headers'),
            timeout: any(named: 'timeout'),
          ),
        ).thenThrow(
          DioException(
            requestOptions: RequestOptions(path: '/retail-outlets/'),
            type: DioExceptionType.connectionError,
          ),
        );

        expect(
          () => repo.login(username: 'a', password: 'p'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.invalidCredentials,
            ),
          ),
        );
      },
    );

    test(
      'missing outlet AND no fallback reachable is invalid credentials',
      () async {
        stubLogin(
          _resp(
            bearer: 'Bearer tok',
            body: {
              'data': {'id': 1, 'role': 'cashier'},
            },
          ),
        );
        when(
          () => apiClient.get(
            any<String>(),
            headers: any(named: 'headers'),
            timeout: any(named: 'timeout'),
          ),
        ).thenAnswer(
          (_) async => Response<dynamic>(
            requestOptions: RequestOptions(path: '/retail-outlets/'),
            statusCode: 401,
            data: const {'code': 'UNAUTHORIZED'},
          ),
        );

        expect(
          () => repo.login(username: 'a', password: 'p'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.invalidCredentials,
            ),
          ),
        );
      },
    );
  });

  group('login response parsing', () {
    test('F8: reads outlet_id from login response (no extra call)', () async {
      stubLogin(
        _resp(
          bearer: 'Bearer token-1',
          body: {
            'data': {
              'id': 42,
              'login': 'cashier',
              'role': 'cashier',
              'outlet_id': 7,
              'refresh_token': 'r',
            },
          },
        ),
      );

      final user = await repo.login(username: 'cashier', password: 'pw');

      expect(user.username, 'cashier');
      expect(user.role, UserRole.cashier);
      verify(
        () =>
            tokenStorage.saveSession(accessToken: 'token-1', refreshToken: 'r'),
      ).called(1);
      expect(prefs.getString('username'), 'cashier');
      expect(prefs.getInt('outlet_id'), 7);
      expect(prefs.getInt('user_id'), 42);
      expect(prefs.getString('user_role'), 'cashier');
      verifyNever(
        () => apiClient.get(
          any<String>(),
          headers: any(named: 'headers'),
          timeout: any(named: 'timeout'),
        ),
      );
    });

    test('F8/F10: tolerates bare object without data envelope', () async {
      stubLogin(
        _resp(
          bearer: 'Bearer t',
          body: {'id': 1, 'role': 'admin', 'outlet_id': 3},
        ),
      );

      final user = await repo.login(username: 'a', password: 'b');

      expect(user.role, UserRole.admin);
      expect(prefs.getInt('outlet_id'), 3);
    });

    test('missing Authorization header maps to networkError', () async {
      stubLogin(
        _resp(
          body: {
            'data': {'role': 'admin', 'id': 1, 'outlet_id': 1},
          },
        ),
      );

      expect(
        () => repo.login(username: 'u', password: 'p'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.networkError,
          ),
        ),
      );
    });

    test('200 without parsable body maps to networkError', () async {
      stubLogin(_resp(bearer: 'Bearer t'));

      expect(
        () => repo.login(username: 'u', password: 'p'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.networkError,
          ),
        ),
      );
    });

    test('non-200 response value maps to invalidCredentials', () async {
      stubLogin(_resp(status: 401, body: {'code': 'INVALID'}));

      expect(
        () => repo.login(username: 'u', password: 'p'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            AuthErrorCode.invalidCredentials,
          ),
        ),
      );
    });
  });

  group('F3: logout endpoint', () {
    test('calls POST /auth/logout before clearing local state', () async {
      final callOrder = <String>[];
      when(
        () => apiClient.post(any<String>(), data: any<dynamic>(named: 'data')),
      ).thenAnswer((_) async {
        callOrder.add('logout');
        return Response<dynamic>(
          requestOptions: RequestOptions(path: '/auth/logout'),
          statusCode: 204,
        );
      });
      when(() => tokenStorage.clear()).thenAnswer((_) async {
        callOrder.add('clear');
      });

      await repo.logout();

      expect(callOrder, ['logout', 'clear']);
      verify(() => apiClient.post('/auth/logout')).called(1);
    });

    test(
      'swallows logout endpoint failure and still clears local state',
      () async {
        when(
          () =>
              apiClient.post(any<String>(), data: any<dynamic>(named: 'data')),
        ).thenThrow(
          DioException(
            requestOptions: RequestOptions(path: '/auth/logout'),
            type: DioExceptionType.connectionError,
          ),
        );

        await repo.logout();

        verify(() => tokenStorage.clear()).called(1);
      },
    );
  });

  group('restoreSession', () {
    test('an expired access token restores no session', () async {
      stubRestore(accessToken: _jwt({'exp': 1000}));
      await prefs.setString('username', 'cashier');
      await prefs.setString('user_role', 'cashier');

      expect(await repo.restoreSession(), isNull);
    });

    test('a token with a future exp restores the stored user', () async {
      stubRestore(
        accessToken: _jwt({
          'exp':
              DateTime.now()
                  .add(const Duration(hours: 1))
                  .millisecondsSinceEpoch ~/
              1000,
        }),
      );
      await prefs.setString('username', 'cashier');
      await prefs.setString('user_role', 'cashier');

      final user = await repo.restoreSession();

      expect(user?.username, 'cashier');
      expect(user?.role, UserRole.cashier);
    });

    test('a non-JWT token falls through to presence-only validity', () async {
      // Mock-mode tokens are opaque: the expiry is unknown, so the previous
      // behaviour must apply unchanged or every mock session breaks.
      stubRestore(accessToken: 'mock_token_1767000000000');
      await prefs.setString('username', 'cashier');
      await prefs.setString('user_role', 'admin');

      final user = await repo.restoreSession();

      expect(user?.username, 'cashier');
      expect(user?.role, UserRole.admin);
    });

    test('no stored token restores no session', () async {
      stubRestore();
      await prefs.setString('username', 'cashier');
      await prefs.setString('user_role', 'cashier');

      expect(await repo.restoreSession(), isNull);
    });
  });

  group('F1: invalid credentials mapping', () {
    test(
      'DioException 401 with server error body maps to invalidCredentials',
      () async {
        final dioErr = DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: '/auth/login'),
            statusCode: 401,
            data: {
              'error': {
                'code': 'UNAUTHORIZED',
                'message': 'Невірний логін або пароль',
              },
            },
          ),
          type: DioExceptionType.badResponse,
        );
        when(
          () => apiClient.post(
            any<String>(),
            data: any<dynamic>(named: 'data'),
            timeout: any(named: 'timeout'),
          ),
        ).thenThrow(dioErr);

        expect(
          () => repo.login(username: 'u', password: 'p'),
          throwsA(
            isA<AuthException>().having(
              (e) => e.code,
              'code',
              AuthErrorCode.invalidCredentials,
            ),
          ),
        );
      },
    );
  });
}
