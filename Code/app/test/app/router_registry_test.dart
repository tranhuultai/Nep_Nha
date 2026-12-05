// Story 1.1 · AC#3: 3 màn hình vào ứng dụng + mỗi tính năng có
// features/<f>/routes.dart stub được router.dart ghép sẵn (ADR-007, ADR-018).
// Viết từ AC + plan §3 trước khi có mã sản phẩm (RED).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/app.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/router.dart';
import 'package:nepnha/presentation/account/routes.dart';
import 'package:nepnha/presentation/auth/controller/auth_providers.dart';
import 'package:nepnha/presentation/auth/routes.dart';
import 'package:nepnha/presentation/backup/routes.dart';
import 'package:nepnha/features/calendar/routes.dart';
import 'package:nepnha/features/customs/routes.dart';
import 'package:nepnha/presentation/death_date/routes.dart';
import 'package:nepnha/features/export/routes.dart';
import 'package:nepnha/features/family_rules/routes.dart';
import 'package:nepnha/presentation/family_tree/routes.dart';
import 'package:nepnha/features/kinship/routes.dart';
import 'package:nepnha/presentation/person/routes.dart';
import 'package:nepnha/presentation/recording/routes.dart';
import 'package:nepnha/features/reminders/routes.dart';
import 'package:nepnha/features/ritual/routes.dart';
import 'package:nepnha/features/today/routes.dart';

import '../support/fake_auth.dart';

/// 17 path của AppPaths (3 auth + 14 còn lại) → giá trị literal (ADR-007) và key stub.
final _paths = <({String name, String path, String expected, String stubKey})>[
  (name: 'start', path: AppPaths.start, expected: '/auth', stubKey: 'stub-auth-start'),
  (name: 'signIn', path: AppPaths.signIn, expected: '/auth/sign-in', stubKey: 'stub-auth-sign-in'),
  (name: 'signUp', path: AppPaths.signUp, expected: '/auth/sign-up', stubKey: 'stub-auth-sign-up'),
  (name: 'today', path: AppPaths.today, expected: '/today', stubKey: 'stub-today'),
  (name: 'calendar', path: AppPaths.calendar, expected: '/calendar', stubKey: 'stub-calendar'),
  (name: 'familyTree', path: AppPaths.familyTree, expected: '/family-tree', stubKey: 'stub-family-tree'),
  (name: 'customs', path: AppPaths.customs, expected: '/customs', stubKey: 'stub-customs'),
  (name: 'familyRules', path: AppPaths.familyRules, expected: '/family-rules', stubKey: 'stub-family-rules'),
  (name: 'person', path: AppPaths.person, expected: '/person', stubKey: 'stub-person'),
  (name: 'deathDate', path: AppPaths.deathDate, expected: '/death-date', stubKey: 'stub-death-date'),
  (name: 'reminders', path: AppPaths.reminders, expected: '/reminders', stubKey: 'stub-reminders'),
  (name: 'recording', path: AppPaths.recording, expected: '/recording', stubKey: 'stub-recording'),
  (name: 'backup', path: AppPaths.backup, expected: '/backup', stubKey: 'stub-backup'),
  (name: 'export', path: AppPaths.export, expected: '/export', stubKey: 'stub-export'),
  (name: 'account', path: AppPaths.account, expected: '/account', stubKey: 'stub-account'),
  (name: 'kinship', path: AppPaths.kinship, expected: '/kinship', stubKey: 'stub-kinship'),
  (name: 'ritual', path: AppPaths.ritual, expected: '/ritual', stubKey: 'stub-ritual'),
];

/// 15 danh sách route theo ADR-018 (mỗi tính năng export `xxxRoutes`).
final _routeLists = <String, List<RouteBase>>{
  'authRoutes': authRoutes,
  'todayRoutes': todayRoutes,
  'calendarRoutes': calendarRoutes,
  'familyTreeRoutes': familyTreeRoutes,
  'personRoutes': personRoutes,
  'deathDateRoutes': deathDateRoutes,
  'remindersRoutes': remindersRoutes,
  'familyRulesRoutes': familyRulesRoutes,
  'recordingRoutes': recordingRoutes,
  'backupRoutes': backupRoutes,
  'exportRoutes': exportRoutes,
  'accountRoutes': accountRoutes,
  'kinshipRoutes': kinshipRoutes,
  'customsRoutes': customsRoutes,
  'ritualRoutes': ritualRoutes,
};

Iterable<String> _goRoutePaths(Iterable<RouteBase> routes) sync* {
  for (final r in routes) {
    if (r is GoRoute) yield r.path;
    yield* _goRoutePaths(r.routes);
  }
}

final _allStubKeys = _paths.map((p) => p.stubKey).toList();

void main() {
  group('AC#3 AppPaths (ADR-007)', () {
    test('AC#3 17 path đúng giá trị: chữ thường, gạch ngang', () {
      for (final p in _paths) {
        expect(p.path, p.expected, reason: 'AppPaths.${p.name}');
        expect(p.path, matches(RegExp(r'^(/[a-z]+(-[a-z]+)*)+$')),
            reason: 'AppPaths.${p.name} phải là /<feature> chữ thường-gạch-ngang');
      }
      expect(_paths.map((p) => p.path).toSet(), hasLength(17),
          reason: 'các path phải khác nhau');
    });
  });

  group('AC#3 15 stub routes.dart', () {
    test('AC#3 mỗi tính năng export danh sách route không rỗng', () {
      expect(_routeLists, hasLength(15));
      _routeLists.forEach((name, routes) {
        expect(routes, isNotEmpty, reason: '$name rỗng');
      });
    });

    test('AC#3 mọi GoRoute trong 15 danh sách đều là path của AppPaths', () {
      final known = _paths.map((p) => p.path).toSet();
      final declared = <String>[];
      _routeLists.forEach((name, routes) {
        for (final path in _goRoutePaths(routes)) {
          expect(known, contains(path), reason: '$name khai báo path lạ "$path"');
          declared.add(path);
        }
      });
      expect(declared.toSet(), known,
          reason: '17 path phải được 15 danh sách khai báo đủ');
      expect(declared, hasLength(declared.toSet().length),
          reason: 'không path nào bị khai báo 2 lần');
    });

    test('AC#3 authRoutes có đủ 3 màn hình vào ứng dụng', () {
      expect(_goRoutePaths(authRoutes).toSet(),
          {AppPaths.start, AppPaths.signIn, AppPaths.signUp});
    });

    test('AC#3 seam đăng nhập authRedirect/authRefresh tồn tại (Q5)', () {
      expect(authRedirect, isA<Function>());
      expect(authRefresh, isA<Function>());
    });
  });

  group('AC#3 router.dart ghép sẵn mọi route', () {
    testWidgets('AC#3 khởi động mặc định (không override) vào /auth',
        (tester) async {
      await tester.pumpWidget(const ProviderScope(child: NepNhaApp()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('stub-auth-start')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final p in _paths) {
      testWidgets('AC#3 router.go(${p.expected}) hiện ${p.stubKey}',
          (tester) async {
        // Trang tài khoản chỉ mở khi chưa đăng nhập; trang khác cần đăng nhập (1.4).
        final container = ProviderContainer(overrides: [
          authServiceProvider.overrideWithValue(
              p.path.startsWith(AppPaths.start)
                  ? FakeAuthService()
                  : FakeAuthService.signedIn()),
        ]);
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const NepNhaApp(),
          ),
        );
        await tester.pumpAndSettle();

        final router = container.read(routerProvider);
        router.go(p.path);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull,
            reason: 'điều hướng tới ${p.expected} không được ném lỗi');
        expect(router.routerDelegate.currentConfiguration.uri.path, p.expected,
            reason: 'không được bị chuyển hướng hay rơi vào trang lỗi');
        for (final k in _allStubKeys) {
          expect(find.byKey(Key(k)), k == p.stubKey ? findsOneWidget : findsNothing,
              reason: 'ở ${p.expected}: key $k');
        }
      });
    }
  });
}
