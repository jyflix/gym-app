import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/core.dart';

/// Starts a phone call. On a device that can't call, it shows the number and
/// offers to copy it, unless [quiet].
Future<void> callNumber(
  BuildContext context, {
  required String name,
  required String phone,
  bool quiet = false,
}) async {
  final number = phone.replaceAll(RegExp('[^0-9+]'), '');
  var calls = false;
  try {
    calls = await launchUrl(Uri(scheme: 'tel', path: number));
  } on Object {
    // No phone app, or no plugin to open it with.
  }
  if (calls || quiet || !context.mounted) return;
  KToast.show(
    context,
    '$name is at $phone',
    icon: Ph.phoneFill,
    tone: Tone.neutral,
    action: 'Copy',
    onAction: () => Clipboard.setData(ClipboardData(text: phone)),
    stay: const Duration(seconds: 6),
  );
}
