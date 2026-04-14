import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:flutter/material.dart';

import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/features/home/presentation/public_dashboard_page.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/public/data/public_catalog_service.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting('es');
    Intl.defaultLocale = 'es';
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Public dashboard renders guest experience', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: PublicDashboardPage(
          publicCatalogService: PublicCatalogService(),
          modulesService: ModulesService(),
          onOpenLogin: () async {},
          onOpenRegister: () async {},
          autoLoad: false,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Descubre experiencias inolvidables'), findsOneWidget);
    expect(find.text('Entrar'), findsOneWidget);
  });
}
