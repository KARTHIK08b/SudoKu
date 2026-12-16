import 'package:flutter/services.dart';

bool? systemDark() => null;
void syncBars(bool dark) {
  SystemChrome.setSystemUIOverlayStyle(
      dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark);
}

void pulse(String event) {
  switch (event) {
    case 'lock':
      HapticFeedback.selectionClick();
    case 'solved':
      HapticFeedback.mediumImpact();
    default:
      HapticFeedback.lightImpact();
  }
}
