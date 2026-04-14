import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/sites_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Sites page filters loaded sites locally', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = _FakeModulesService([
      {
        'id': 1,
        'name': 'Arena Norte',
        'ubication': 'Bogota',
        'direction': 'Calle 100 # 10-20',
        'phone': '3001234567',
        'email': 'arena@carivent.co',
        'capacity': 8000,
        'status': 'ACTIVE',
        'latitude': 4.68,
        'longitude': -74.05,
        'events': [
          {'name': 'Electro Fest', 'type': 'Music', 'status': 'CONFIRMED'},
        ],
      },
      {
        'id': 2,
        'name': 'Sala Sur',
        'ubication': 'Medellin',
        'direction': 'Carrera 70 # 45-10',
        'phone': '3000000000',
        'email': 'sur@carivent.co',
        'capacity': 1200,
        'status': 'INACTIVE',
        'events': const [],
      },
      {
        'id': 3,
        'name': 'Terraza Central',
        'ubication': 'Cali',
        'direction': 'Avenida 6N # 14-18',
        'phone': '3201112233',
        'email': 'terraza@carivent.co',
        'capacity': 3500,
        'status': 'ACTIVE',
        'latitude': 3.45,
        'longitude': -76.53,
        'events': [
          {'name': 'Sunset Party', 'type': 'Party', 'status': 'PENDING'},
        ],
      },
    ]);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SitesPage(
          service: service,
          canCreate: true,
          canUpdate: true,
          canDelete: true,
          currentUserId: 1,
          isAdmin: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3 visibles'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'medellin');
    await tester.pumpAndSettle();

    expect(find.text('1 visibles'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Sala Sur'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sala Sur'), findsOneWidget);

    await tester.tap(find.text('Restablecer filtros'));
    await tester.pumpAndSettle();

    expect(find.text('3 visibles'), findsOneWidget);

    await tester.tap(find.text('Con eventos'));
    await tester.pumpAndSettle();

    expect(find.text('2 visibles'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Terraza Central'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Terraza Central'), findsOneWidget);
  });
}

class _FakeModulesService extends ModulesService {
  _FakeModulesService(this.items);

  final List<Map<String, dynamic>> items;

  @override
  Future<PagedResult> getSites({
    int page = 1,
    int limit = 10,
    bool all = true,
  }) async {
    return PagedResult(
      items: items,
      page: page,
      limit: limit,
      total: items.length,
      totalPages: 1,
      message: 'ok',
    );
  }
}
