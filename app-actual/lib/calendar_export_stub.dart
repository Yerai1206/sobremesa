Future<String?> scanKitchenImage(String kind, bool camera) async => null;

Future<void> showShoppingWorkspace(String snapshot, Future<String> Function(String) action) async {}
void downloadCalendar(String contents) {}
Map<String,String> shoppingStorage(String scope)=>{};
void clearShoppingStorage(String scope){}
void downloadText(String contents,String filename,String mime) {}

bool browserAlertsGranted() => false;
Future<bool> requestBrowserAlerts() async => false;
void notifyFromBrowser(String title, String message) {}
Future<String?> pickPurchasePhoto() async => null;

void showMashFilm() {}

void showCurryFilm() {}

void showSalmonFilm() {}
void showPastaFilm() {}

void showToastFilm() {}

void refreshBrowserAppearance() {}
String chefDevice(String action,[String value='']) => '';
