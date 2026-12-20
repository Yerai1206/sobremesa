import 'dart:js_interop';

import 'package:web/web.dart' as web;
Map<String,String> shoppingStorage(String scope){
 final storage=web.window.localStorage;
 return {for(int i=0;i<storage.length;i++) if(storage.key(i) case final String key when key.startsWith('${scope}sobremesa.compra.'))key:storage.getItem(key)!};
}
void clearShoppingStorage(String scope){for(final key in shoppingStorage(scope).keys){web.window.localStorage.removeItem(key);}}

void downloadCalendar(String contents) {
  downloadText(contents,'sobremesa.ics','text/calendar;charset=utf-8');
}
void downloadText(String contents,String filename,String mime) {
  final file = web.Blob(
    [contents.toJS].toJS,
    web.BlobPropertyBag(type: mime),
  );
  final url = web.URL.createObjectURL(file);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(
    const Duration(seconds: 1),
    () => web.URL.revokeObjectURL(url),
  );
}

bool browserAlertsGranted() {
  try {
    return web.Notification.permission == 'granted';
  } catch (_) {
    return false;
  }
}

Future<bool> requestBrowserAlerts() async {
  try {
    return (await web.Notification.requestPermission().toDart).toDart ==
        'granted';
  } catch (_) {
    return false;
  }
}

void notifyFromBrowser(String title, String message) {
  if (!browserAlertsGranted()) return;
  try {
    web.Notification(title, web.NotificationOptions(body: message));
  } catch (_) {
    // The in-app reminder is still shown if this browser cannot display a system notification.
  }
}

@JS('sobremesaShopping') external JSPromise<JSAny?> _shopping(JSString snapshot, JSFunction handler);
Future<void> showShoppingWorkspace(String snapshot, Future<String> Function(String) action) async {
  await _shopping(snapshot.toJS, ((JSString message) => action(message.toDart).then((value)=>value.toJS).toJS).toJS).toDart;
}

@JS('sobremesaScanImage')
external JSPromise<JSString?> _scanKitchenImage(JSString kind, JSBoolean camera);
Future<String?> scanKitchenImage(String kind, bool camera) async =>
    (await _scanKitchenImage(kind.toJS, camera.toJS).toDart)?.toDart;

@JS('sobremesaPickPhoto')
external JSPromise<JSString?> _pickPhoto();
Future<String?> pickPurchasePhoto() async =>
    (await _pickPhoto().toDart)?.toDart;

@JS('sobremesaMashFilm')
external void _showMashFilm();
void showMashFilm() => _showMashFilm();

@JS('sobremesaCurryFilm')
external void _showCurryFilm();
void showCurryFilm() => _showCurryFilm();

@JS('sobremesaSalmonFilm')
external void _showSalmonFilm();
void showSalmonFilm() => _showSalmonFilm();
@JS('sobremesaPastaFilm') external void _showPastaFilm(); void showPastaFilm() => _showPastaFilm();

@JS('sobremesaToastFilm')
external void _showToastFilm();
void showToastFilm() => _showToastFilm();

@JS('refreshAppearance')
external void refreshBrowserAppearance();
@JS('sobremesaChef')
external JSString _chefDevice(JSString action, JSString value);
String chefDevice(String action,[String value='']) => _chefDevice(action.toJS,value.toJS).toDart;
