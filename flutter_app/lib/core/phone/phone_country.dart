import "package:flutter/widgets.dart";

/// Best-effort initial country for phone fields from device locale.
String detectInitialCountryCode() {
  final locale = WidgetsBinding.instance.platformDispatcher.locale;
  final cc = locale.countryCode?.toUpperCase();
  if (cc != null && cc.length == 2) return cc;
  return "US";
}
