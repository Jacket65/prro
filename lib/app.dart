import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prro/core/network/api_client_i.dart';
import 'package:prro/core/router/app_router.dart';
import 'package:prro/core/router/app_router.gr.dart';
import 'package:prro/core/security/token_storage_i.dart';
import 'package:prro/core/theme/theme.dart';
import 'package:prro/features/auth/domain/repositories/auth_repository_i.dart';
import 'package:prro/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:prro/features/auth/presentation/bloc/auth_event.dart';
import 'package:prro/features/auth/presentation/bloc/auth_state.dart';
import 'package:prro/features/device_security/domain/repositories/device_security_probe_i.dart';
import 'package:prro/features/device_security/presentation/cubit/device_security_cubit.dart';
import 'package:prro/features/device_security/presentation/cubit/device_security_state.dart';
import 'package:prro/features/device_security/presentation/widgets/device_security_gate.dart';
import 'package:prro/features/seller/domain/repositories/orders_repository_i.dart';
import 'package:prro/features/seller/domain/repositories/payment_attempt_store_i.dart';
import 'package:prro/features/shift/domain/repositories/shift_repository_i.dart';
import 'package:prro/features/shift/presentation/cubit/shift_cubit.dart';
import 'package:talker/talker.dart';

class MyApp extends StatefulWidget {
  const MyApp({
    required this.router,
    required this.talker,
    required this.authRepository,
    required this.tokenStorage,
    required this.ordersRepository,
    required this.paymentAttemptStore,
    required this.shiftRepository,
    required this.apiClient,
    required this.deviceSecurityProbe,
    required this.bypassDeviceSecurity,
    super.key,
  });

  final AppRouter router;
  final Talker talker;
  final AuthRepositoryI authRepository;
  final TokenStorageI tokenStorage;
  final OrdersRepositoryI ordersRepository;
  final PaymentAttemptStoreI paymentAttemptStore;
  final ShiftRepositoryI shiftRepository;
  final ApiClientI apiClient;
  final DeviceSecurityProbeI deviceSecurityProbe;
  final bool bypassDeviceSecurity;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  StreamSubscription<String?>? _authSub;

  @override
  void initState() {
    super.initState();
    _authSub = widget.apiClient.onUnauthorized.listen((failedToken) {
      final bloc = widget.router.adminGuard.authBloc;
      if (bloc != null) {
        bloc.add(AuthSessionExpired(failedToken: failedToken));
      }
    });
  }

  @override
  void dispose() {
    unawaited(_authSub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = DeviceSecurityCubit(
          probe: widget.deviceSecurityProbe,
          bypassChecks: widget.bypassDeviceSecurity,
        );
        unawaited(cubit.check());
        return cubit;
      },
      child: BlocProvider(
        create: (context) {
          final bloc = AuthBloc(
            authRepository: widget.authRepository,
            tokenStorage: widget.tokenStorage,
            ordersRepository: widget.ordersRepository,
            paymentAttemptStore: widget.paymentAttemptStore,
            talker: widget.talker,
          );
          widget.router.adminGuard.authBloc = bloc;
          return bloc;
        },
        child: BlocProvider(
          create: (context) =>
              ShiftCubit(shiftRepository: widget.shiftRepository),
          child: _DeviceSecurityAuthBootstrap(
            child: BlocListener<AuthBloc, AuthState>(
              listener: (context, state) {
                if (state is AuthUnauthenticated) {
                  context.read<ShiftCubit>().reset();

                  if (widget.router.current.name != LoginRoute.name) {
                    unawaited(widget.router.replaceAll([const LoginRoute()]));
                  }
                }
              },
              child: MaterialApp.router(
                routerConfig: widget.router.config(),
                title: 'Prro beta',
                theme: lightTheme,
                debugShowCheckedModeBanner: false,
                builder: (context, child) =>
                    DeviceSecurityGate(child: child ?? const SizedBox.shrink()),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeviceSecurityAuthBootstrap extends StatefulWidget {
  const _DeviceSecurityAuthBootstrap({required this.child});

  final Widget child;

  @override
  State<_DeviceSecurityAuthBootstrap> createState() =>
      _DeviceSecurityAuthBootstrapState();
}

class _DeviceSecurityAuthBootstrapState
    extends State<_DeviceSecurityAuthBootstrap> {
  bool _authStarted = false;

  @override
  void initState() {
    super.initState();
    if (context.read<DeviceSecurityCubit>().state is DeviceSecurityPassed) {
      _startAuth();
    }
  }

  void _startAuth() {
    if (_authStarted) return;
    _authStarted = true;
    context.read<AuthBloc>().add(const AuthStarted());
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<DeviceSecurityCubit, DeviceSecurityState>(
      listener: (context, state) {
        if (state is DeviceSecurityPassed) {
          _startAuth();
        }
      },
      child: widget.child,
    );
  }
}
