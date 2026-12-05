import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nepnha/app/failure_messages.dart';
import 'package:nepnha/app/paths.dart';
import 'package:nepnha_core/nepnha_core.dart';

import '../controller/person_controller.dart';
import 'strings_vi.dart';

/// Màn Hồ sơ (story 2.7): [id] null thì tạo người mới. Đủ trường FR-005, không có trường sức khỏe.
class PersonScreen extends ConsumerStatefulWidget {
  const PersonScreen({super.key, this.id});

  final String? id;

  @override
  ConsumerState<PersonScreen> createState() => _PersonScreenState();
}

class _PersonScreenState extends ConsumerState<PersonScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _order = TextEditingController();
  final _year = TextEditingController();
  final _home = TextEditingController();
  final _burial = TextEditingController();
  final _bio = TextEditingController();
  late final String _id = widget.id ?? ref.read(personActionsProvider).newId();
  Person? _base;
  Gender _gender = Gender.unknown;
  String? _father;
  String? _mother;
  String? _photo;
  bool _living = true;
  bool _loaded = false;

  @override
  void dispose() {
    for (final c in [_name, _order, _year, _home, _burial, _bio]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(Person? p) {
    if (_loaded) return;
    _loaded = true;
    if (p == null) return;
    _base = p;
    _name.text = p.isUnknownName ? '' : p.fullName;
    _order.text = p.birthOrder?.toString() ?? '';
    _year.text = p.birthYear?.toString() ?? '';
    _home.text = p.hometown ?? '';
    _burial.text = p.burialPlace ?? '';
    _bio.text = p.biography ?? '';
    _gender = p.gender;
    _father = p.fatherId;
    _mother = p.motherId;
    _photo = p.photoPath;
    _living = p.isLiving;
  }

  String _label(Person p) => p.isUnknownName || p.fullName.trim().isEmpty
      ? PersonStrings.unknownName
      : p.fullName;

  String? _opt(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  @override
  Widget build(BuildContext context) {
    final family = ref.watch(personFamilyProvider);
    return Scaffold(
      key: const Key('stub-person'),
      appBar: AppBar(
        title: Text(
          widget.id == null ? PersonStrings.titleNew : PersonStrings.titleEdit,
        ),
      ),
      body: switch (family) {
        AsyncData(:final value) => _body(context, value),
        AsyncError(:final error) => Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            failureMessage(error is NepNhaFailure ? error : Unknown(error)),
          ),
        ),
        _ => const Padding(
          padding: EdgeInsets.all(16),
          child: Text(PersonStrings.loading),
        ),
      },
    );
  }

  Widget _body(BuildContext context, FamilySnapshot s) {
    final existing = widget.id == null ? null : s.personById(widget.id!);
    if (widget.id != null && existing == null && !_loaded) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(PersonStrings.notFound, key: Key('person-not-found')),
      );
    }
    _load(existing);
    final others = s.persons.where((p) => p.id != _id).toList();
    final marriages =
        s.marriages
            .where((m) => m.personAId == _id || m.personBId == _id)
            .toList()
          ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    DropdownButtonFormField<String?> parent(
      String key,
      String label,
      String? value,
      Gender g,
      ValueChanged<String?> set,
    ) => DropdownButtonFormField<String?>(
      key: Key(key),
      initialValue: others.any((p) => p.id == value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        const DropdownMenuItem(value: null, child: Text(PersonStrings.none)),
        for (final p in others.where((p) => p.gender != _opposite(g)))
          DropdownMenuItem(value: p.id, child: Text(_label(p))),
      ],
      onChanged: (v) => setState(() => set(v)),
    );
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            key: const Key('person-name'),
            controller: _name,
            decoration: const InputDecoration(
              labelText: PersonStrings.fullName,
            ),
            validator: (v) => (v ?? '').trim().isEmpty && widget.id == null
                ? PersonStrings.nameRequired
                : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<Gender>(
            key: const Key('person-gender'),
            initialValue: _gender,
            decoration: const InputDecoration(labelText: PersonStrings.gender),
            items: const [
              DropdownMenuItem(
                value: Gender.male,
                child: Text(PersonStrings.male),
              ),
              DropdownMenuItem(
                value: Gender.female,
                child: Text(PersonStrings.female),
              ),
              DropdownMenuItem(
                value: Gender.unknown,
                child: Text(PersonStrings.unknownGender),
              ),
            ],
            onChanged: (v) => setState(() => _gender = v ?? _gender),
          ),
          const SizedBox(height: 12),
          parent(
            'person-father',
            PersonStrings.father,
            _father,
            Gender.male,
            (v) => _father = v,
          ),
          const SizedBox(height: 12),
          parent(
            'person-mother',
            PersonStrings.mother,
            _mother,
            Gender.female,
            (v) => _mother = v,
          ),
          const SizedBox(height: 16),
          Text(
            PersonStrings.spouses,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final m in marriages)
            Padding(
              key: Key('person-spouse-${m.id}'),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${m.orderIndex}. ${_label(s.personById(m.personAId == _id ? m.personBId : m.personAId) ?? const Person(id: '', fullName: ''))}',
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(personActionsProvider).removeMarriage(m.id),
                    child: const Text(PersonStrings.removeSpouse),
                  ),
                ],
              ),
            ),
          if (existing != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('person-add-spouse'),
                icon: const Icon(Icons.add),
                label: const Text(PersonStrings.addSpouse),
                onPressed: () => _pickSpouse(context, s, others),
              ),
            ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('person-order'),
            controller: _order,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: PersonStrings.birthOrder,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('person-year'),
            controller: _year,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: PersonStrings.birthYear,
            ),
            validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return null;
              final y = int.tryParse(t);
              return y == null || y < 1800 || y > DateTime.now().year
                  ? PersonStrings.yearInvalid
                  : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('person-hometown'),
            controller: _home,
            decoration: const InputDecoration(
              labelText: PersonStrings.hometown,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('person-burial'),
            controller: _burial,
            decoration: const InputDecoration(
              labelText: PersonStrings.burialPlace,
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('person-bio'),
            controller: _bio,
            minLines: 2,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: PersonStrings.biography,
            ),
          ),
          SwitchListTile(
            key: const Key('person-living'),
            title: const Text(PersonStrings.isLiving),
            value: _living,
            onChanged: (v) => setState(() => _living = v),
          ),
          Padding(
            key: const Key('person-photo'),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${PersonStrings.photo}: ${_photo == null ? PersonStrings.none : PersonStrings.hasPhoto}',
                ),
                OutlinedButton(
                  onPressed: _pickPhoto,
                  child: const Text(PersonStrings.pickPhoto),
                ),
              ],
            ),
          ),
          if (existing != null && !_living)
            OutlinedButton(
              key: const Key('person-death-date'),
              onPressed: () => context.push('${AppPaths.deathDate}?id=$_id'),
              child: const Text(PersonStrings.deathDate),
            ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('person-save'),
            style: FilledButton.styleFrom(minimumSize: const Size(48, 56)),
            onPressed: () => _save(context),
            child: const Text(PersonStrings.save),
          ),
          if (existing != null) ...[
            const SizedBox(height: 12),
            TextButton(
              key: const Key('person-delete'),
              onPressed: () => _delete(context, s),
              child: const Text(PersonStrings.delete),
            ),
          ],
        ],
      ),
    );
  }

  static Gender _opposite(Gender g) => switch (g) {
    Gender.male => Gender.female,
    Gender.female => Gender.male,
    Gender.unknown => Gender.unknown,
  };

  void _show(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _pickSpouse(
    BuildContext context,
    FamilySnapshot s,
    List<Person> others,
  ) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text(PersonStrings.addSpouse),
        children: [
          for (final p in others)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, p.id),
              child: Text(_label(p)),
            ),
        ],
      ),
    );
    if (picked == null) return;
    final r = await ref.read(personActionsProvider).addSpouse(s, _id, picked);
    if (r case Err(:final failure)) _show(failureMessage(failure));
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
    final r = await ref
        .read(personActionsProvider)
        .savePhoto(await file.readAsBytes(), ext.toLowerCase());
    if (!mounted) return;
    switch (r) {
      case Ok(:final value):
        setState(() => _photo = value);
      case Err(:final failure):
        _show(failureMessage(failure));
    }
  }

  Future<void> _save(BuildContext context) async {
    if (!_form.currentState!.validate()) return;
    final name = _name.text.trim();
    final base = _base;
    // Tạo đối tượng mới (không copyWith) để xóa được trường tùy chọn.
    final p = Person(
      id: _id,
      fullName: name,
      isUnknownName: name.isEmpty,
      gender: _gender,
      fatherId: _father,
      motherId: _mother,
      birthOrder: int.tryParse(_order.text.trim()),
      birthYear: int.tryParse(_year.text.trim()),
      hometown: _opt(_home),
      burialPlace: _opt(_burial),
      biography: _opt(_bio),
      photoPath: _photo,
      isLiving: _living,
      isSelf: base?.isSelf ?? false,
      needsInfo: name.isEmpty,
    );
    final r = await ref.read(personActionsProvider).save(p);
    if (!context.mounted) return;
    switch (r) {
      case Ok():
        _show(PersonStrings.saved);
        if (widget.id == null) context.pop();
      case Err(:final failure):
        _show(failureMessage(failure));
    }
  }

  Future<void> _delete(BuildContext context, FamilySnapshot s) async {
    final hasChildren = s.persons.any(
      (p) => p.fatherId == _id || p.motherId == _id,
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('person-delete-dialog'),
        title: const Text(PersonStrings.deleteTitle),
        content: Text(
          hasChildren
              ? PersonStrings.deleteHasChildren
              : PersonStrings.deleteBody,
          key: Key(
            hasChildren ? 'person-delete-warn-children' : 'person-delete-body',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text(PersonStrings.cancel),
          ),
          FilledButton(
            key: const Key('person-delete-confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: const Text(PersonStrings.confirmDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final r = await ref.read(personActionsProvider).delete(_id);
    if (!context.mounted) return;
    switch (r) {
      case Ok():
        context.pop();
      case Err(:final failure):
        _show(failureMessage(failure));
    }
  }
}
