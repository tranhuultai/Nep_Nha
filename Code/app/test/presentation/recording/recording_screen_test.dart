// Story 5.2: ghi lời kể với micro giả (Testing: mock recorder), kho trong bộ nhớ.
import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/dependency_injection/family_data_providers.dart';
import 'package:nepnha/app/dependency_injection/media_storage_providers.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha/app/router.dart';
import 'package:nepnha/infrastructure/storage/in_memory_media_storage.dart';
import 'package:nepnha/presentation/recording/controller/recording_controller.dart';
import 'package:nepnha/presentation/recording/ui/strings_vi.dart';
import 'package:nepnha_core/nepnha_core.dart' hide Card;
import 'package:nepnha_core/testing/sample_family.dart';

import '../../features/today/today_harness.dart';

final class FakeAudioDevice implements AudioDevice {
  FakeAudioDevice(this.media);

  final InMemoryMediaStorage media;
  bool allowMic = true;
  bool failStop = false;

  /// Có giá trị: dừng micro chờ tới khi hoàn tất (giả lập lưu chậm).
  Completer<void>? stopGate;

  /// false: tệp tạm không có trong kho nguồn, nên chép vào media lỗi.
  bool keepTemp = true;
  int starts = 0;
  int temp = 0;
  final played = <String>[];

  @override
  Future<bool> start() async {
    starts++;
    return allowMic;
  }

  @override
  Future<String?> stop() async {
    if (failStop) throw StateError('micro hỏng');
    await stopGate?.future;
    final path = '/tmp/loi-ke-${temp++}.m4a';
    if (keepTemp) media.seedSource(path, [1, 2, 3]);
    return path;
  }

  @override
  Future<void> discard(String tempPath) async {}

  @override
  Future<void> play(String path) async => played.add(path);
}

final _questions = parsePrompts(File('assets/prompts.yaml').readAsStringSync());

Future<(ProviderContainer, FakeAudioDevice, InMemoryMediaStorage)> _open(
  WidgetTester t, {
  String location = '${AppPaths.recording}?subject=$khangId',
}) async {
  final media = InMemoryMediaStorage();
  final device = FakeAudioDevice(media);
  final c = await pumpNepNha(
    t,
    location: location,
    size: const Size(480, 4000),
    overrides: [
      mediaStorageProvider.overrideWithValue(media),
      audioDeviceProvider.overrideWithValue(device),
      promptQuestionsProvider.overrideWith((ref) async => _questions),
    ],
  );
  return (c, device, media);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> _pickTeller(WidgetTester t, String name) async {
  await _tap(t, find.byKey(const Key('rec-teller')));
  await t.tap(find.text(name).last);
  await t.pumpAndSettle();
}

List<Recording> _recordings(ProviderContainer c) =>
    c.read(familyRepositoryProvider).snapshot().recordings;

void main() {
  test('assets/prompts.yaml trùng Code/content/prompts.yaml và đọc được', () {
    expect(
      File('assets/prompts.yaml').readAsStringSync(),
      File('../content/prompts.yaml').readAsStringSync(),
      reason: 'chép lại tệp nội dung vào assets khi sửa câu hỏi',
    );
    expect(_questions, hasLength(16));
  });

  testWidgets(
    'AC1: chỉ người còn sống được kể; câu hỏi theo thứ tự PromptService',
    (t) async {
      final (c, _, _) = await _open(t);
      expect(find.text(RecordingStrings.pickBoth), findsOneWidget);

      final tellers = t
          .widget<DropdownButton<String>>(
            find.descendant(
              of: find.byKey(const Key('rec-teller')),
              matching: find.byType(DropdownButton<String>),
            ),
          )
          .items!
          .map((i) => i.value)
          .toSet();
      expect(tellers, {
        for (final p in sampleFamily().persons)
          if (p.isLiving) p.id,
      });
      expect(tellers, isNot(contains(khangId)));
      await _pickTeller(t, 'Nguyễn Thị Hòa');

      final expected =
          (PromptService(
                family: c.read(familyReaderProvider),
                questions: _questions,
                clock: defaultClock(),
              ).promptsFor(hoaId, khangId) as Ok<List<PromptSuggestion>>).value
              .map((p) => p.id)
              .toList();
      final shown = t
          .widgetList<Card>(
            find.byWidgetPredicate(
              (w) => w is Card && '${w.key}'.contains('rec-prompt-'),
            ),
          )
          .map((w) => '${w.key}'.split('rec-prompt-').last.split("'").first)
          .toList();
      expect(shown, expected);
    },
  );

  testWidgets(
    'TC10, AC2, AC3: nhắc lời đồng ý trước câu đầu; bản ghi gắn đúng hai người và câu hỏi; nghe lại được',
    (t) async {
      final (c, device, media) = await _open(t);
      final before = _recordings(c).length;
      await _pickTeller(t, 'Nguyễn Thị Hòa');
      final first = find.byWidgetPredicate(
        (w) => w is OutlinedButton && '${w.key}'.contains('rec-record-'),
      );
      final firstKey = t.widget(first.first).key! as ValueKey<String>;
      final promptId = firstKey.value.substring('rec-record-'.length);

      await _tap(t, find.byKey(firstKey));
      expect(find.byKey(const Key('rec-consent')), findsOneWidget);
      expect(
        device.starts,
        0,
        reason: 'chưa xin micro trước khi người kể đồng ý',
      );
      expect(find.textContaining('Tôi là Nguyễn Thị Hòa'), findsOneWidget);
      await _tap(t, find.byKey(const Key('rec-consent-ok')));
      expect(device.starts, 1);
      expect(find.byKey(const Key('rec-active')), findsOneWidget);
      await _tap(t, find.byKey(const Key('rec-stop')));

      var all = _recordings(c);
      expect(all, hasLength(before + 1));
      final r = all.firstWhere((x) => x.promptId == promptId);
      expect(
        (r.tellerId, r.subjectId, r.consentRecorded),
        (hoaId, khangId, true),
      );
      expect(media.files.keys, contains(r.filePath));

      // Câu thứ hai: không hỏi lại lời đồng ý, cờ thuộc bản ghi đầu.
      final second = t.widget(first.at(1)).key! as ValueKey<String>;
      await _tap(t, find.byKey(second));
      expect(find.byKey(const Key('rec-consent')), findsNothing);
      await _tap(t, find.byKey(const Key('rec-stop')));
      all = _recordings(c);
      expect(all, hasLength(before + 2));
      expect(
        all
            .firstWhere(
              (x) => x.promptId == second.value.substring('rec-record-'.length),
            )
            .consentRecorded,
        isFalse,
      );

      await _tap(t, find.byKey(Key('recording-play-${r.id}')));
      expect(device.played, ['memory://${r.filePath}']);
    },
  );

  testWidgets('Từ chối micro: báo cách cho phép, không lưu gì', (t) async {
    final (c, device, _) = await _open(t);
    device.allowMic = false;
    final before = _recordings(c).length;
    await _pickTeller(t, 'Nguyễn Thị Hòa');
    await _tap(
      t,
      find
          .byWidgetPredicate(
            (w) => w is OutlinedButton && '${w.key}'.contains('rec-record-'),
          )
          .first,
    );
    await _tap(t, find.byKey(const Key('rec-consent-ok')));
    expect(find.textContaining('chưa được dùng micro'), findsOneWidget);
    expect(find.byKey(const Key('rec-active')), findsNothing);
    expect(_recordings(c), hasLength(before));
  });

  testWidgets('Bị gián đoạn (có cuộc gọi): dừng và giữ phần đã ghi', (t) async {
    final (c, _, _) = await _open(t);
    final before = _recordings(c).length;
    await _pickTeller(t, 'Nguyễn Thị Hòa');
    await _tap(
      t,
      find
          .byWidgetPredicate(
            (w) => w is OutlinedButton && '${w.key}'.contains('rec-record-'),
          )
          .first,
    );
    await _tap(t, find.byKey(const Key('rec-consent-ok')));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await t.pump();
    expect(_recordings(c), hasLength(before + 1));
    // Ẩn app thì không vẽ khung hình; quay lại mới thấy đã dừng ghi.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rec-active')), findsNothing);
    expect(find.textContaining('bị gián đoạn'), findsOneWidget);
  });

  testWidgets('Rời màn giữa lúc ghi: phần đã ghi vẫn được lưu', (t) async {
    final (c, _, _) = await _open(t, location: AppPaths.familyRules);
    final before = _recordings(c).length;
    await _tap(t, find.byKey(const Key('rules-record')));
    await _pickTeller(t, 'Nguyễn Thị Hòa');
    await _tap(t, find.byKey(const Key('rec-subject')));
    await t.tap(find.text('Trần Văn Khang').last);
    await t.pumpAndSettle();
    await _tap(
      t,
      find
          .byWidgetPredicate(
            (w) => w is OutlinedButton && '${w.key}'.contains('rec-record-'),
          )
          .first,
    );
    await _tap(t, find.byKey(const Key('rec-consent-ok')));
    expect(find.byKey(const Key('rec-active')), findsOneWidget);
    c.read(routerProvider).pop();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('rec-active')), findsNothing);
    final added = _recordings(c).skip(before).toList();
    expect(added, hasLength(1));
    expect(
      (added.single.tellerId, added.single.consentRecorded),
      (hoaId, true),
    );
  });

  Future<ProviderContainer> startFromRules(
    WidgetTester t,
    void Function(FakeAudioDevice) setUp,
  ) async {
    final (c, device, _) = await _open(t, location: AppPaths.familyRules);
    setUp(device);
    await _tap(t, find.byKey(const Key('rules-record')));
    await _pickTeller(t, 'Nguyễn Thị Hòa');
    await _tap(t, find.byKey(const Key('rec-subject')));
    await t.tap(find.text('Trần Văn Khang').last);
    await t.pumpAndSettle();
    await _tap(
      t,
      find
          .byWidgetPredicate(
            (w) => w is OutlinedButton && '${w.key}'.contains('rec-record-'),
          )
          .first,
    );
    await _tap(t, find.byKey(const Key('rec-consent-ok')));
    expect(find.byKey(const Key('rec-active')), findsOneWidget);
    return c;
  }

  testWidgets('Bấm quay lại giữa lúc ghi: lưu xong mới rời màn', (t) async {
    final c = await startFromRules(t, (_) {});
    final before = _recordings(c).length;
    await _tap(t, find.byType(BackButton));
    expect(find.byKey(const Key('stub-recording')), findsNothing);
    expect(_recordings(c), hasLength(before + 1));
    expect(find.text(RecordingStrings.saved), findsOneWidget);
  });

  /// Cho lần chép vào kho kế tiếp thành công, rồi bấm "Lưu lại".
  Future<void> retryOk(WidgetTester t, ProviderContainer c) async {
    (c.read(mediaStorageProvider) as InMemoryMediaStorage).seedSource(
      '/tmp/loi-ke-0.m4a',
      [1, 2, 3],
    );
    await _tap(t, find.byKey(const Key('rec-unsaved-retry')));
  }

  testWidgets('Bấm quay lại mà lưu lỗi: ở lại màn, giữ bản ghi, lưu lại được', (
    t,
  ) async {
    final c = await startFromRules(t, (d) => d.keepTemp = false);
    final before = _recordings(c).length;
    await _tap(t, find.byType(BackButton));
    expect(find.byKey(const Key('stub-recording')), findsOneWidget);
    expect(find.text(RecordingStrings.notSaved), findsOneWidget);
    expect(find.byKey(const Key('rec-active')), findsNothing);
    expect(_recordings(c), hasLength(before));
    expect(find.byKey(const Key('rec-unsaved')), findsOneWidget);

    await retryOk(t, c);
    expect(_recordings(c), hasLength(before + 1));
    expect(find.byKey(const Key('rec-unsaved')), findsNothing);
  });

  testWidgets('Bỏ bản ghi chưa lưu phải xác nhận', (t) async {
    final c = await startFromRules(t, (d) => d.keepTemp = false);
    await _tap(t, find.byKey(const Key('rec-stop')));
    await _tap(t, find.byKey(const Key('rec-unsaved-discard')));
    await _tap(t, find.text(RecordingStrings.cancel));
    expect(find.byKey(const Key('rec-unsaved')), findsOneWidget);
    await _tap(t, find.byKey(const Key('rec-unsaved-discard')));
    await _tap(t, find.byKey(const Key('rec-unsaved-discard-ok')));
    expect(find.byKey(const Key('rec-unsaved')), findsNothing);
    expect(c.read(unsavedRecordingHolderProvider), isNull);
  });

  testWidgets(
    'Dừng ghi lỗi: báo micro không dừng được, không báo "không ghi được gì"',
    (t) async {
      final c = await startFromRules(t, (d) => d.failStop = true);
      final before = _recordings(c).length;
      await _tap(t, find.byKey(const Key('rec-stop')));
      expect(find.text(RecordingStrings.stopFailed), findsOneWidget);
      expect(find.text(RecordingStrings.nothingRecorded), findsNothing);
      expect(_recordings(c), hasLength(before));
    },
  );

  testWidgets(
    'Màn bị đóng ngang (router.pop) mà lưu lỗi: báo ở màn kế tiếp, mở lại thì lưu lại được',
    (t) async {
      final c = await startFromRules(t, (d) => d.keepTemp = false);
      final before = _recordings(c).length;
      c.read(routerProvider).pop();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('stub-recording')), findsNothing);
      expect(find.text(RecordingStrings.notSaved), findsOneWidget);

      await _tap(t, find.byKey(const Key('rules-record')));
      expect(find.byKey(const Key('rec-unsaved')), findsOneWidget);
      await retryOk(t, c);
      expect(_recordings(c), hasLength(before + 1));
    },
  );

  testWidgets(
    'Màn bị đóng ngang khi lưu còn chậm: mở lại thì chưa ghi được tới khi lưu xong',
    (t) async {
      late FakeAudioDevice device;
      final c = await startFromRules(t, (d) => device = d);
      final before = _recordings(c).length;
      device.stopGate = Completer();
      c.read(routerProvider).pop();
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const Key('rules-record')));
      bool tellerEnabled() =>
          t
              .widget<DropdownButton<String>>(
                find.descendant(
                  of: find.byKey(const Key('rec-teller')),
                  matching: find.byType(DropdownButton<String>),
                ),
              )
              .onChanged !=
          null;
      expect(tellerEnabled(), isFalse, reason: 'lần lưu trước chưa xong');

      device.stopGate!.complete();
      await t.pumpAndSettle();
      expect(tellerEnabled(), isTrue);
      expect(_recordings(c), hasLength(before + 1));
    },
  );

  testWidgets('Không còn ai còn sống vẫn bỏ được bản ghi đang chờ', (t) async {
    final (c, _, _) = await _open(t, location: AppPaths.recording);
    final repo = c.read(familyRepositoryProvider);
    final s = repo.snapshot();
    await repo.replaceAll(
      s.copyWith(
        persons: const [],
        marriages: const [],
        deathDates: const [],
        dateSources: const [],
        recordings: const [],
      ),
    );
    c.read(unsavedRecordingHolderProvider.notifier).set((
      tellerId: 'x',
      subjectId: 'x',
      promptId: null,
      tempPath: '/tmp/x.m4a',
      consentRecorded: false,
      durationSeconds: 1,
    ));
    await t.pumpAndSettle();
    expect(find.text(RecordingStrings.noTeller), findsOneWidget);
    await _tap(t, find.byKey(const Key('rec-unsaved-discard')));
    await _tap(t, find.byKey(const Key('rec-unsaved-discard-ok')));
    expect(c.read(unsavedRecordingHolderProvider), isNull);
  });

  testWidgets('AC5: thẻ Nếp nhà liệt kê lời kể đã ghi', (t) async {
    final (_, device, _) = await _open(t, location: AppPaths.familyRules);
    final r = sampleFamily().recordings.first;
    await t.ensureVisible(find.byKey(Key('recording-${r.id}')));
    expect(find.text('Nguyễn Thị Hòa kể về Trần Văn Khang'), findsOneWidget);
    await _tap(t, find.byKey(Key('recording-play-${r.id}')));
    expect(device.played, isEmpty);
    expect(
      find.text(RecordingStrings.fileMissing),
      findsOneWidget,
      reason: 'bản ghi mẫu không có tệp trên máy',
    );
  });
}
