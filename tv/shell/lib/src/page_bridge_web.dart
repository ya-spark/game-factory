import 'dart:js_interop';

@JS('tvPage')
external _TvPage? get _page;

extension type _TvPage(JSObject _) implements JSObject {
  external void exitApp();
  external void startMeasuring(JSString label);
}

/// The page around the game (games-firestick's tv_page.js). Missing in a plain desktop browser.
class PageBridge {
  void exitApp() => _page?.exitApp();
  void startMeasuring(String label) => _page?.startMeasuring(label.toJS);
}
