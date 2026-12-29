import 'package:PiliPlus/models/common/haptic_strength.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart' show HapticFeedback;

bool enableFeedback = Pref.feedBackEnable;

void hapticByStrength(HapticStrength strength) {
  switch (strength) {
    case HapticStrength.light:
      HapticFeedback.selectionClick();
    case HapticStrength.medium:
      HapticFeedback.mediumImpact();
    case HapticStrength.heavy:
      HapticFeedback.heavyImpact();
  }
}

void feedBack() {
  if (enableFeedback) {
    hapticByStrength(Pref.feedBackStrength);
  }
}
