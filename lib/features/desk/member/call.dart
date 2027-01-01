import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// Starts a phone call. On a device that can't call, it shows the number and
/// offers to copy it.
Future<void> callPerson(BuildContext context, Person who) async {
  final number = who.phone.replaceAll(RegExp('[^0-9+]'), '');
  var calls = false;
  try {
    calls = await launchUrl(Uri(scheme: 'tel', path: number));
  } on Object {
    // No phone app, or no plugin to open it with.
  }
  if (calls || !context.mounted) return;
  KToast.show(
    context,
    '${who.firstName}: ${who.phone}',
    icon: Ph.phoneFill,
    tone: Tone.neutral,
    action: 'Copy',
    onAction: () => Clipboard.setData(ClipboardData(text: who.phone)),
    stay: const Duration(seconds: 6),
  );
}
