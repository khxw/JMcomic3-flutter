import 'package:flutter/material.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

import 'bool_property.dart';

const _propertyName = 'reader_info_bar_visible';
bool _readerInfoBarVisible = true;

bool get currentReaderInfoBarVisible => _readerInfoBarVisible;

Future<void> initReaderInfoBar() async {
  try {
    _readerInfoBarVisible = parseBoolPropertyValue(
      await methods.loadProperty(_propertyName),
      fallback: true,
    );
  } catch (_) {
    _readerInfoBarVisible = true;
  }
}

Future<void> setReaderInfoBarVisible(bool visible) async {
  await methods.saveProperty(_propertyName, '$visible');
  _readerInfoBarVisible = visible;
}

String readerInfoBarVisibilityName(BuildContext context) {
  return _readerInfoBarVisible
      ? context.l10n.tr('显示', en: 'Shown')
      : context.l10n.tr('关闭', en: 'Off');
}
