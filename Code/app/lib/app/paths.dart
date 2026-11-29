/// Đường dẫn route của app (ADR-007: `/<feature>`, chữ thường, nối bằng gạch ngang).
///
/// Stub của TV1 (kinship, customs, ritual) viết literal path, không import file này.
abstract final class AppPaths {
  static const start = '/auth';
  static const signIn = '/auth/sign-in';
  static const signUp = '/auth/sign-up';

  static const today = '/today';
  static const calendar = '/calendar';
  static const familyTree = '/family-tree';
  static const customs = '/customs';
  static const familyRules = '/family-rules';

  static const person = '/person';
  static const deathDate = '/death-date';
  static const reminders = '/reminders';
  static const recording = '/recording';
  static const backup = '/backup';
  static const export = '/export';
  static const account = '/account';
  static const kinship = '/kinship';
  static const ritual = '/ritual';
}
