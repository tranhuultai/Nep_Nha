import 'package:nepnha_core/nepnha_core.dart';
import 'package:nepnha_core/testing/sample_family.dart';
import 'package:test/test.dart';

import 'prompt_fixtures.dart';

List<PromptSuggestion> ok(Result<List<PromptSuggestion>> r) {
  expect(r, isA<Ok<List<PromptSuggestion>>>());
  return (r as Ok<List<PromptSuggestion>>).value;
}

void main() {
  group('AC#3 TC10 ông nội chưa có lời dặn', () {
    test('AC#3 TC10 câu về lời dặn đứng đầu (bà Hòa kể về ông Khang)', () {
      final r = serviceFor(snapshotMissingOnlyAdvice())
          .promptsFor(hoaId, khangId);
      final list = ok(r);
      expect(list.first.missingItem, MissingItem.advice);
      expect(list.first.fillsMissing, isTrue);
    });

    test(
      'AC#3 TC10 mọi câu lời dặn đứng trước mọi câu mục khác, giữ thứ tự gốc',
      () {
        final list = ok(
          serviceFor(snapshotMissingOnlyAdvice()).promptsFor(hoaId, khangId),
        );
        expect(list.map((s) => s.id).toList(), [
          'q-advice-1',
          'q-advice-2',
          'q-death',
          'q-story',
          'q-worship',
          'q-burial',
          'q-home',
        ]);
        expect(list.where((s) => s.fillsMissing).map((s) => s.id), [
          'q-advice-1',
          'q-advice-2',
        ]);
      },
    );

    test('AC#3 TC10 không mất câu nào: số câu trả về bằng số câu trong bộ', () {
      final list = ok(
        serviceFor(snapshotMissingOnlyAdvice()).promptsFor(hoaId, khangId),
      );
      expect(list, hasLength(testBank.length));
    });
  });

  group('AC#2 xét 6 mục của người được kể', () {
    test(
      'AC#2 đủ cả 6 mục: giữ nguyên thứ tự gốc, không câu nào đánh dấu thiếu',
      () {
        final list = ok(
          serviceFor(snapshotAllSix()).promptsFor(hoaId, khangId),
        );
        expect(
          list.map((s) => s.id).toList(),
          testBank.map((x) => x.id).toList(),
        );
        expect(list.any((s) => s.fillsMissing), isFalse);
      },
    );

    test(
      'AC#2 thiếu ngày mất âm lịch (chưa xác nhận): câu ngày mất lên đầu',
      () {
        // Ông Phúc: DeathDate needsConfirmation, chưa có lunarDate xác nhận (BR-03).
        var s = withPerson(
          sampleFamily(),
          phucId,
          (p) => p.copyWith(biography: 'x', hometown: 'x', burialPlace: 'x'),
        );
        s = s.copyWith(
          recordings: [
            recordingFor('q-worship', phucId, senId),
            recordingFor('q-advice-1', phucId, senId),
          ],
        );
        final list = ok(serviceFor(s).promptsFor(senId, phucId));
        expect(list.first.missingItem, MissingItem.deathLunarDate);
        expect(list.where((x) => x.fillsMissing).map((x) => x.id), ['q-death']);
      },
    );

    test(
      'AC#2 thiếu chuyện đời (biography chuỗi trắng): câu chuyện đời lên đầu',
      () {
        final s = withPerson(
          snapshotAllSix(),
          khangId,
          (p) => p.copyWith(biography: '  '),
        );
        final list = ok(serviceFor(s).promptsFor(hoaId, khangId));
        expect(list.first.missingItem, MissingItem.lifeStory);
      },
    );

    test('AC#2 thiếu quê gốc: câu quê gốc lên đầu', () {
      final s = withPerson(
        snapshotAllSix(),
        khangId,
        (p) => p.copyWith(hometown: ''),
      );
      final list = ok(serviceFor(s).promptsFor(hoaId, khangId));
      expect(list.first.missingItem, MissingItem.homeland);
    });

    test('AC#2 thiếu nơi an táng (người đã mất): câu nơi an táng lên đầu', () {
      final s = withPerson(
        snapshotAllSix(),
        khangId,
        (p) => p.copyWith(burialPlace: ''),
      );
      final list = ok(serviceFor(s).promptsFor(hoaId, khangId));
      expect(list.first.missingItem, MissingItem.burialPlace);
    });

    test('AC#2 thiếu nếp cúng giỗ (chưa có bản ghi gắn câu loại đó): câu nếp cúng giỗ lên đầu', () {
      final base = snapshotAllSix();
      final s = base.copyWith(
        recordings: base.recordings
            .where((r) => r.promptId != 'q-worship')
            .toList(),
      );
      final list = ok(serviceFor(s).promptsFor(hoaId, khangId));
      expect(list.first.missingItem, MissingItem.worshipCustom);
    });

    test(
      'AC#2 bản ghi về người được kể KHÁC không lấp mục thiếu của ông Khang',
      () {
        final base = snapshotAllSix();
        final s = base.copyWith(
          recordings: [
            for (final r in base.recordings)
              r.promptId == 'q-advice-2' ? r.copyWith(subjectId: hoaId) : r,
          ],
        );
        final list = ok(serviceFor(s).promptsFor(hoaId, khangId));
        expect(list.first.missingItem, MissingItem.advice);
      },
    );

    test(
      'AC#2 bản ghi có promptId không có trong bộ câu thì bị bỏ qua, không lỗi',
      () {
        final s = snapshotMissingOnlyAdvice();
        final s2 = s.copyWith(
          recordings: [
            ...s.recordings,
            recordingFor('q-khong-co', khangId, hoaId),
          ],
        );
        final list = ok(serviceFor(s2).promptsFor(hoaId, khangId));
        expect(list.first.missingItem, MissingItem.advice);
      },
    );

    test(
      'AC#2 nhiều mục thiếu: mọi câu mục thiếu đứng trước mọi câu mục đủ',
      () {
        // sample_family gốc: Khang thiếu chuyện đời, quê gốc, nơi an táng, nếp cúng giỗ, lời dặn.
        final list = ok(serviceFor(sampleFamily()).promptsFor(hoaId, khangId));
        final flags = list.map((s) => s.fillsMissing).toList();
        final firstFalse = flags.indexOf(false);
        expect(firstFalse, greaterThan(0));
        expect(flags.skip(firstFalse).any((f) => f), isFalse);
        expect(list.where((s) => !s.fillsMissing).map((s) => s.id), [
          'q-death',
        ]);
        // trong cùng nhóm giữ thứ tự gốc của bộ câu
        final missingIds = list
            .where((s) => s.fillsMissing)
            .map((s) => s.id)
            .toList();
        final orig = testBank
            .map((x) => x.id)
            .where(missingIds.contains)
            .toList();
        expect(missingIds, orig);
      },
    );

    test('AC#2 người được kể còn sống: không coi ngày mất/nơi an táng/nếp cúng giỗ là thiếu', () {
      // Bà Hòa còn sống, không có biography/hometown/lời dặn.
      final list = ok(serviceFor(sampleFamily()).promptsFor(senId, hoaId));
      final missing = list
          .where((s) => s.fillsMissing)
          .map((s) => s.missingItem)
          .toSet();
      expect(missing, {
        MissingItem.lifeStory,
        MissingItem.advice,
        MissingItem.homeland,
      });
      expect(list.first.fillsMissing, isTrue);
    });

    test('AC#2 người được kể chưa rõ tên (isUnknownName) vẫn trả danh sách, không lỗi', () {
      final list = ok(serviceFor(sampleFamily()).promptsFor(hoaId, baCoId));
      expect(list, hasLength(testBank.length));
    });

    test('AC#2 bộ câu rỗng trả Ok(rỗng)', () {
      final r = serviceFor(
        sampleFamily(),
        bank: const [],
      ).promptsFor(hoaId, khangId);
      expect(ok(r), isEmpty);
    });

    test('AC#2 không đổi bộ câu gốc (không tác dụng phụ)', () {
      final before = List.of(testBank);
      serviceFor(snapshotMissingOnlyAdvice()).promptsFor(hoaId, khangId);
      expect(testBank, before);
    });
  });

  group('AC#2 lỗi qua Result (ADR-006)', () {
    test('AC#2 tellerId không tồn tại: Err, không ném exception', () {
      final r = serviceFor(sampleFamily()).promptsFor('khong-co', khangId);
      expect(r, isA<Err<List<PromptSuggestion>>>());
    });

    test('AC#2 subjectId không tồn tại: Err, không ném exception', () {
      final r = serviceFor(sampleFamily()).promptsFor(hoaId, 'khong-co');
      expect(r, isA<Err<List<PromptSuggestion>>>());
    });
  });

  group('AC#2 xưng hô', () {
    const tpl = '{{doi_tuong}} mất ở đâu; {{nguoi_ke}} nhớ không?';
    final bank = [
      const PromptQuestion(
        id: 'q-tpl',
        theme: PromptTheme.ritual,
        missingItem: MissingItem.deathLunarDate,
        text: tpl,
      ),
    ];

    test('AC#2 có KinshipService (resolver): dùng cách gọi của người hỏi (isSelf) với từng người', () {
      final resolver = FakeResolver({
        (anId, khangId): 'ông nội',
        (anId, hoaId): 'bà nội',
      });
      final list = ok(
        serviceFor(
          sampleFamily(),
          bank: bank,
          resolver: resolver,
        ).promptsFor(hoaId, khangId),
      );
      expect(list.single.text, 'Ông nội mất ở đâu; bà nội nhớ không?');
      expect(resolver.calls, containsAll([(anId, khangId), (anId, hoaId)]));
    });

    test('AC#2 không có resolver: dùng họ tên', () {
      final list = ok(
        serviceFor(sampleFamily(), bank: bank).promptsFor(hoaId, khangId),
      );
      expect(
        list.single.text,
        'Trần Văn Khang mất ở đâu; Nguyễn Thị Hòa nhớ không?',
      );
    });

    test('AC#2 resolver trả null cho một người: người đó dùng họ tên, người kia dùng resolver', () {
      final resolver = FakeResolver({(anId, hoaId): 'bà nội'});
      final list = ok(
        serviceFor(
          sampleFamily(),
          bank: bank,
          resolver: resolver,
        ).promptsFor(hoaId, khangId),
      );
      expect(list.single.text, 'Trần Văn Khang mất ở đâu; bà nội nhớ không?');
    });

    test('AC#2 không có người dùng (isSelf) trong gia phả: dùng họ tên, không gọi resolver', () {
      final s = sampleFamily();
      final noSelf = s.copyWith(
        persons: [for (final p in s.persons) p.copyWith(isSelf: false)],
      );
      final resolver = FakeResolver({(anId, khangId): 'ông nội'});
      final list = ok(
        serviceFor(
          noSelf,
          bank: bank,
          resolver: resolver,
        ).promptsFor(hoaId, khangId),
      );
      expect(
        list.single.text,
        'Trần Văn Khang mất ở đâu; Nguyễn Thị Hòa nhớ không?',
      );
      expect(resolver.calls, isEmpty);
    });

    test('AC#2 sau khi thay không còn dấu {{ }} trong văn bản', () {
      final list = ok(
        serviceFor(sampleFamily(), bank: bank).promptsFor(hoaId, khangId),
      );
      expect(list.single.text, isNot(contains('{{')));
      expect(list.single.text, isNot(contains('}}')));
    });

    test('AC#2 câu không có ô thay thế giữ nguyên văn', () {
      final list = ok(
        serviceFor(
          sampleFamily(),
          bank: [q('q-plain', MissingItem.advice, text: 'Câu nguyên văn?')],
        ).promptsFor(hoaId, khangId),
      );
      expect(list.single.text, 'Câu nguyên văn?');
    });
  });

  group(
    'AC#4 người kể dưới 7 tuổi (hôm nay 2026, tuổi = 2026 - birthYear)',
    () {
      FamilySnapshot withTellerBirth(int? year) {
        final s = sampleFamily();
        return s.copyWith(
          persons: [
            for (final p in s.persons)
              p.id == cuongId
                  ? Person(
                      id: p.id,
                      fullName: p.fullName,
                      gender: p.gender,
                      birthYear: year,
                      fatherId: p.fatherId,
                      motherId: p.motherId,
                    )
                  : p,
          ],
        );
      }

      test('AC#4 người kể 5 tuổi: không trả câu nào (Ok rỗng)', () {
        final list = ok(
          serviceFor(withTellerBirth(2021)).promptsFor(cuongId, khangId),
        );
        expect(list, isEmpty);
      });

      test('AC#4 người kể 6 tuổi: không trả câu nào', () {
        expect(
          ok(serviceFor(withTellerBirth(2020)).promptsFor(cuongId, khangId)),
          isEmpty,
        );
      });

      test('AC#4 người kể 0 tuổi (sinh năm nay): không trả câu nào', () {
        expect(
          ok(serviceFor(withTellerBirth(2026)).promptsFor(cuongId, khangId)),
          isEmpty,
        );
      });

      test('AC#4 người kể đủ 7 tuổi (2026 - 2019): có câu hỏi', () {
        expect(
          ok(serviceFor(withTellerBirth(2019)).promptsFor(cuongId, khangId)),
          isNotEmpty,
        );
      });

      test('AC#4 người kể 8 tuổi: có câu hỏi', () {
        expect(
          ok(serviceFor(withTellerBirth(2018)).promptsFor(cuongId, khangId)),
          isNotEmpty,
        );
      });

      test('AC#4 người kể lớn tuổi (Hòa, 1940): có câu hỏi', () {
        expect(
          ok(serviceFor(sampleFamily()).promptsFor(hoaId, khangId)),
          isNotEmpty,
        );
      });

      test('AC#4 người kể chưa rõ năm sinh: không chứng minh được là trẻ nên vẫn trả câu', () {
        expect(
          ok(serviceFor(withTellerBirth(null)).promptsFor(cuongId, khangId)),
          isNotEmpty,
        );
      });

      test('AC#4 lọc theo người KỂ, không theo người được kể: trẻ là người được kể vẫn có câu', () {
        final s = withPerson(
          sampleFamily(),
          cuongId,
          (p) => p.copyWith(birthYear: 2022),
        );
        expect(ok(serviceFor(s).promptsFor(hoaId, cuongId)), isNotEmpty);
      });
    },
  );
}
