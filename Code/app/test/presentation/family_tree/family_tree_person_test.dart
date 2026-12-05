// Story 2.6, 2.7: màn Gia phả, hồ sơ, thêm nhanh (TC07 trên giao diện).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/router.dart';
import 'package:nepnha/presentation/family_tree/ui/strings_vi.dart';
import 'package:nepnha/presentation/person/controller/person_controller.dart';
import 'package:nepnha/presentation/person/ui/person_screen.dart';
import 'package:nepnha_core/nepnha_core.dart' hide Card;
import 'package:nepnha_core/testing/sample_family.dart';

import '../../features/today/today_harness.dart';

FamilySnapshot onlyMe() => sampleFamily().copyWith(
  persons: const [
    Person(id: 'me', fullName: 'Người Thử', gender: Gender.male, isSelf: true),
  ],
  marriages: const [],
  deathDates: const [],
  dateSources: const [],
  recordings: const [],
  customRules: const [],
);

int? gen(ProviderContainer c, String id) =>
    FamilyGraph.build(c.read(familyRepositoryProvider).snapshot())
        .node(id)
        ?.generation;

final personScroll = find
    .descendant(
      of: find.byType(PersonScreen),
      matching: find.byType(Scrollable),
    )
    .first;

void main() {
  testWidgets('2.6 AC1-2: theo đời, theo nhánh, dấu cần bổ sung', (t) async {
    await pumpNepNha(t, location: AppPaths.familyTree);
    await t.scrollUntilVisible(find.text('Trần Văn An (Tôi)'), 300);
    expect(find.byKey(const Key('tree-group-0')), findsOneWidget);
    expect(find.textContaining('cần bổ sung'), findsWidgets);
    await t.scrollUntilVisible(find.text('Theo nhánh'), -300);
    await t.tap(find.text('Theo nhánh'));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('tree-group-0')), findsNothing);
    expect(find.textContaining('Nhánh '), findsWidgets);
  });

  testWidgets('2.6 AC3: chạm một người mở hồ sơ', (t) async {
    await pumpNepNha(t, location: AppPaths.familyTree);
    await t.scrollUntilVisible(find.text('Trần Văn An (Tôi)'), 300);
    await t.tap(find.text('Trần Văn An (Tôi)'));
    await t.pumpAndSettle();
    expect(find.byType(PersonScreen), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Trần Văn An'), findsOneWidget);
  });

  testWidgets(
    'TC07: thêm nhanh "ông nội" tạo bố chưa rõ tên, ông nội ở đời +2',
    (t) async {
      final c = await pumpNepNha(
        t,
        location: AppPaths.familyTree,
        snapshot: onlyMe(),
      );
      await t.tap(find.byKey(const Key('tree-add')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('quick-relation')));
      await t.pumpAndSettle();
      await t.tap(find.text('Ông nội').last);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('quick-name')), 'Ông Nội Thử');
      await t.tap(find.byKey(const Key('quick-submit')));
      await t.pumpAndSettle();

      final s = c.read(familyRepositoryProvider).snapshot();
      final me = s.personById('me')!;
      final father = s.personById(me.fatherId!)!;
      final grandpa = s.personById(father.fatherId!)!;
      expect(father.isUnknownName, isTrue);
      expect(grandpa.fullName, 'Ông Nội Thử');
      expect(gen(c, father.id), 1);
      expect(gen(c, grandpa.id), 2);
      // Trên giao diện: ông nội nằm ở nhóm đời +2, bố "Chưa rõ tên" có dấu cần bổ sung.
      expect(
        find.descendant(
          of: find.byKey(const Key('tree-group-2')),
          matching: find.text('Ông Nội Thử'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(Key('tree-needs-info-${father.id}')), findsOneWidget);
      expect(find.text('Đời ông bà'), findsOneWidget);
      expect(find.text('Đời cha mẹ'), findsOneWidget);
    },
  );

  testWidgets('2.7 AC4: xóa người có con thì cảnh báo, xác nhận mới xóa', (
    t,
  ) async {
    final c = await pumpNepNha(t, location: AppPaths.familyTree);
    final s = c.read(familyRepositoryProvider).snapshot();
    final parent = s.persons.firstWhere(
      (p) => s.persons.any((q) => q.fatherId == p.id),
    );
    c.read(routerProvider).push('${AppPaths.person}?id=${parent.id}');
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.byKey(const Key('person-delete')),
      200,
      scrollable: personScroll,
    );
    await t.tap(find.byKey(const Key('person-delete')));
    await t.pumpAndSettle();
    expect(
      find.byKey(const Key('person-delete-warn-children')),
      findsOneWidget,
    );
    await t.tap(find.text('Hủy'));
    await t.pumpAndSettle();
    expect(
      c.read(familyRepositoryProvider).snapshot().personById(parent.id),
      isNotNull,
    );
    await t.tap(find.byKey(const Key('person-delete')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('person-delete-confirm')));
    await t.pumpAndSettle();
    expect(
      c.read(familyRepositoryProvider).snapshot().personById(parent.id),
      isNull,
    );
  });

  testWidgets('2.7 AC1: sửa hồ sơ lưu đủ trường', (t) async {
    final c = await pumpNepNha(
      t,
      location: AppPaths.familyTree,
      snapshot: onlyMe(),
    );
    c.read(routerProvider).push('${AppPaths.person}?id=me');
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('person-year')), '1990');
    await t.enterText(find.byKey(const Key('person-hometown')), 'Huế');
    await t.enterText(find.byKey(const Key('person-order')), '2');
    await t.scrollUntilVisible(
      find.byKey(const Key('person-save')),
      200,
      scrollable: personScroll,
    );
    await t.tap(find.byKey(const Key('person-save')));
    await t.pumpAndSettle();
    final me = c.read(familyRepositoryProvider).snapshot().personById('me')!;
    expect(
      (me.birthYear, me.hometown, me.birthOrder, me.isSelf),
      (1990, 'Huế', 2, true),
    );
  });

  test('2.7 AC5: nhập được gia phả 4 đời, 25 người bằng thêm nhanh', () async {
    final c = makeFamilyContainer(snapshot: onlyMe(), clock: defaultClock());
    final a = c.read(personActionsProvider);
    Future<String> add(String from, QuickRelation r) async =>
        switch (await a.quickAdd(from, r, name: 'N')) {
          Ok(:final value) => value,
          Err(:final failure) => throw StateError('$failure'),
        };
    final father = await add('me', QuickRelation.father);
    await add(father, QuickRelation.spouse);
    await add('me', QuickRelation.spouse);
    for (var i = 0; i < 6; i++) {
      await add('me', QuickRelation.olderBrother);
    }
    for (var i = 0; i < 3; i++) {
      final kid = await add('me', QuickRelation.child);
      await add(kid, QuickRelation.spouse);
      for (var j = 0; j < 3; j++) {
        await add(kid, QuickRelation.child);
      }
    }
    final s = c.read(familyRepositoryProvider).snapshot();
    final gens = {for (final n in FamilyGraph.build(s).nodes) n.generation};
    expect(s.persons.length, 25);
    expect(gens, {1, 0, -1, -2});
  });

  test('tên đời theo cửu tộc, ngoài 4 đời trên, 5 đời dưới thì ghi số', () {
    expect(
      [for (var g = 5; g >= -6; g--) FamilyTreeStrings.generation(g)],
      [
        'Trên tôi 5 đời',
        'Đời kỵ',
        'Đời cụ',
        'Đời ông bà',
        'Đời cha mẹ',
        'Đời của tôi',
        'Đời con',
        'Đời cháu',
        'Đời chắt',
        'Đời chút',
        'Đời chít',
        'Dưới tôi 6 đời',
      ],
    );
  });
}
