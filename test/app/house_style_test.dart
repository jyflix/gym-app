import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Things that look harmless and aren't, and what to use in their place.
const _rules = [
  (
    pattern: r'\bAnimatedSwitcher\(',
    use: 'CrossFade: an AnimatedSwitcher breaks when someone goes back quickly',
    except: ['lib/core/motion/cross_fade.dart'],
  ),
  (
    pattern:
        r'\bAnimatedDefaultTextStyle\(|\bTextStyle\.lerp\(|\bFontVariation\(',
    use:
        'EasedTextStyle or KTextStyle.flex: the phone keeps every cut of the '
        'font it ever drew',
    except: [
      'lib/core/theme/type.dart',
      'lib/core/motion/eased_text_style.dart',
    ],
  ),
  (
    pattern: r'NotificationListener<ScrollNotification>',
    use: 'ScrollFollower: a page that gets shorter moves without telling',
    except: <String>[],
  ),
  (
    pattern: r'DateTime\.now\(\)',
    use: 'now() from core, so that tests and demos can set the clock',
    except: <String>[],
  ),
  (
    pattern: r'package:flutter/(material|cupertino)\.dart',
    use: 'package:material_ui/material_ui.dart',
    except: <String>[],
  ),
  (
    pattern: r'SystemUiOverlayStyle\.(light|dark)\b',
    use: 'PhoneBars: these put a black strip under the page',
    except: <String>[],
  ),
  (
    pattern: r'ModalRoute\.of\(context\)\?\.canPop',
    use:
        'ModalRoute.canPopOf: the other one builds the page again each time '
        'something opens on top of it',
    except: <String>[],
  ),
];

void main() {
  test('the code keeps to the house style', () {
    final problems = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final lines = file.readAsLinesSync();
      for (final (i, line) in lines.indexed) {
        if (line.trimLeft().startsWith('//')) continue;
        for (final rule in _rules) {
          if (rule.except.contains(file.path)) continue;
          if (RegExp(rule.pattern).hasMatch(line)) {
            problems.add('${file.path}:${i + 1} use ${rule.use}');
          }
        }
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
