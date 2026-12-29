import 'package:PiliPlus/models/common/enum_with_label.dart';

enum HapticStrength implements EnumWithLabel {
  light('轻'),
  medium('中'),
  heavy('重');

  @override
  final String label;

  const HapticStrength(this.label);
}
