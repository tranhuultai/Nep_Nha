# core-kinship: gia phả và xưng hô

Gói `nepnha_core` (Dart thuần, ADR-002). Story 2.5 (FamilyGraph), 4.1 (đường quan hệ), 4.2 (xưng hô). Import: `package:nepnha_core/nepnha_core.dart`.

## Mục đích

Dựng gia phả nhiều đời và tính đúng đời, nhánh; thêm "ông nội" thì tự tạo người trung gian chưa rõ tên (2.5). Tìm đường quan hệ ngắn nhất giữa hai người, ưu tiên huyết thống (4.1), làm nền để cho biết hai người gọi nhau thế nào theo miền Bắc hoặc Nam, kèm câu giải thích (4.2).

## Tệp

| Tệp (`lib/src/`) | Mục đích |
|---|---|
| `family/family_graph.dart` | Dựng đồ thị gia phả từ `FamilySnapshot`: đời, nhánh, cờ cần bổ sung; lập kế hoạch thêm người thân |
| `kinship/path_finder.dart` | Tìm đường quan hệ ngắn nhất giữa hai người (thuyết minh §4.6.1) |
| `kinship/kinship_service.dart` | Cách gọi hai chiều theo vùng, kèm câu giải thích |
| `kinship/kinship_prompt_resolver.dart` | `KinshipPromptResolver`: cài `PromptAddressResolver` (story 5.1) bằng `KinshipService` |
| `kinship/rules_north.dart`, `rules_south.dart` | Luật tên theo miền (Bảng 5.2): Bắc không kèm thứ, chồng cô/dì là "chú"; Nam kèm thứ, chồng cô/dì là "dượng" |

## API

```dart
// FamilyGraph
final g = FamilyGraph.build(snapshot);        // thuần, không ném exception
g.nodes; g.selfId; g.issues; g.node(id);      // FamilyNode: person, generation (tổ tiên > 0, con cháu < 0, null nếu không tính được), branch, needsInfo
// issues: FamilyIssue(personId, kind), kind = selfParent | cycle | danglingParent
Result<AddRelativePlan> plan = g.planAddRelative(fromId, [RelativeStep.father, RelativeStep.father], newId: () => 'x');
// RelativeStep: father, mother, spouse, child. AddRelativePlan: create, update, marriages, targetId.
// Người trung gian được tạo "chưa rõ tên". Không sửa snapshot gốc.

// KinshipPathFinder
final f = KinshipPathFinder(snapshot);
Result<List<KinshipStep>> p = f.findPath(aId, bId);
Result<List<(KinshipStep, String)>> r = f.findRoute(aId, bId);  // kèm id người đến
// KinshipStep: father, mother, spouse, child, olderSibling, youngerSibling, sibling

// KinshipService
final s = KinshipService(snapshot);
Result<KinshipAddress> a = s.address(fromId, toId, Region.south);
// KinshipAddress: fromCallsTo, toCallsFrom, explanation (ví dụ "vợ của em trai mẹ")
```

## Quy tắc

- Đồ thị: mỗi người trỏ cha, mẹ; vợ chồng là cạnh riêng. Dữ liệu lỗi (tự làm cha mẹ, chu trình, cha mẹ không tồn tại) bị bỏ liên kết và ghi vào `issues`, không ném.
- Đường quan hệ: BFS, ưu tiên huyết thống (cùng độ dài thì ít bước vợ chồng nhất). Tối đa 9 bước, tối đa 2 bước vợ chồng.
- Phạm vi đã kiểm (AC3 story 4.1): trực hệ lên/xuống 4 đời, anh chị em, chú/bác/cô/dì/cậu, kèm vợ/chồng của họ, anh chị em họ, vợ chồng, cha mẹ vợ/chồng, dâu rể, và chiều ngược cháu ruột, cháu của vợ/chồng. Ngoài đó trả `Err(OutOfScopeKinship())` ("chưa hỗ trợ").
- Vai vế theo nhánh, không theo tuổi: thứ bậc lấy từ `birthOrder`; thiếu `birthOrder` thì bước là `sibling`, không đoán theo năm sinh.
- Thiếu thứ sinh hoặc giới tính thì nêu đủ khả năng thay vì đoán (K2): "bác/chú", "bác/thím", "chú/cô".
- Xưng hô chiều xuống (con cháu, cháu ruột, dâu rể) lấy từ chiều lên rồi đảo.
- Thứ miền Nam: `birthOrder` n thành "thứ n+1"; lớn nhất trong anh chị em ruột (từ 2 người) là "Út"; thiếu `birthOrder` của ai trong nhóm thì bỏ thứ.
- Hai người trùng nhau hoặc id không có: `Err(Unknown)`.

## Giới hạn và việc chờ người xác nhận

- Thím, mợ, chú, dượng (vợ/chồng của anh chị em cha mẹ) lấy đáp án từ thuyết minh Bảng 5.2. Miền Bắc: bác, chú, cô, cậu, dì, trực hệ (cha mẹ, ông bà, cụ; người đời kỵ cũng gọi "cụ" vì "kị" không dùng để xưng hô), dâu rể, anh chị em họ đã đối chiếu Nguyễn Văn Khang 2014 (`nnds-228-2014`, tr. 40). TODO(người soạn): miền Nam ngoài Bảng 5.2 chưa có nguồn bậc B, đang dùng từ của miền Bắc (riêng cụ, kỵ tạm gọi ông, bà).
- Bộ cặp đáp án `test/kinship/fixtures/kinship_pairs.yaml` mang cờ `pending_crosscheck: true`: chờ đối chiếu chéo với thuyết minh.

## Chạy test

```
cd Code/packages/nepnha_core
dart test test/kinship test/family
dart analyze lib/src/kinship lib/src/family test/kinship test/family
```
