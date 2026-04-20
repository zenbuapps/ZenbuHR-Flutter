import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/api/api_client.dart';
import 'core/api/auth_interceptor.dart';
import 'core/auth/auth_notifier.dart';
import 'core/auth/auth_repository.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  await initializeDateFormatting('zh_TW', null);

  final container = ProviderContainer(
    overrides: [
      authNotifierProvider.overrideWith((ref) {
        final dio = ref.read(dioProvider);
        return AuthNotifier(repository: AuthRepository(dio));
      }),
    ],
  );

  // Attach auth interceptor AFTER providers are ready (breaks circular dep)
  final dio = container.read(dioProvider);
  dio.interceptors.insert(0, AuthInterceptor(container, dio));

  await container.read(authNotifierProvider.notifier).tryAutoLogin();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const ZenbuHRApp(),
    ),
  );
}
