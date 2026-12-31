import 'package:event/event.dart';
import '../basic/methods.dart';

var isPro = false;
var isProEx = 0;
var proLoggedIn = false;
var proAccountUid = 0;
var proUsername = '';
var proExpireText = '';
var proStatusLoaded = false;
String? proStatusError;

// The Mod keeps the existing local feature unlock. Membership state is tracked
// separately and comes from the official JM account profile for display.
bool get hasProAccess => true;

ProInfoAf? _proInfoAf = ProInfoAf.fromJson(const {
  "is_pro": false,
  "expire": 0,
  "expire_text": "",
});
ProInfoPat? _proInfoPat = ProInfoPat.fromJson(const {
  "is_pro": false,
  "pat_id": "",
  "bind_uid": "",
  "request_delete": 0,
  "re_bind": 0,
  "error_type": 0,
  "error_msg": "",
  "access_key": "",
});

ProInfoAf get proInfoAf =>
    _proInfoAf ??
    ProInfoAf.fromJson(const {
      "is_pro": false,
      "expire": 0,
      "expire_text": "",
    });

ProInfoPat get proInfoPat =>
    _proInfoPat ??
    ProInfoPat.fromJson(const {
      "is_pro": false,
      "pat_id": "",
      "bind_uid": "",
      "request_delete": 0,
      "re_bind": 0,
      "error_type": 0,
      "error_msg": "",
      "access_key": "",
    });

final proEvent = Event();

Future<void> reloadIsPro({bool rethrowError = false}) async {
  try {
    final info = await methods.proInfoAll();
    _proInfoAf = info.proInfoAf;
    _proInfoPat = info.proInfoPat;
    isPro = info.proInfoAf.isPro;
    isProEx = info.proInfoAf.expire;
    proLoggedIn = info.loggedIn;
    proAccountUid = info.uid;
    proUsername = info.username;
    proExpireText = info.proInfoAf.expireText;
    proStatusError = null;
  } catch (error) {
    proStatusError = '$error';
    if (rethrowError) {
      rethrow;
    }
  } finally {
    proStatusLoaded = true;
    proEvent.broadcast();
  }
}

Future<bool> ensureProAccess() async {
  return true;
}
