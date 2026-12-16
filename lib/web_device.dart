import 'dart:js_interop';

@JS('window.SudokuHost')
external _Host? get _host;
extension type _Host(JSObject _) implements JSObject {
  external bool isDark();
  external void setBars(bool dark);
  external void pulse(String event);
}

bool? systemDark() => _host?.isDark();
void syncBars(bool dark) => _host?.setBars(dark);
void pulse(String event) => _host?.pulse(event);
