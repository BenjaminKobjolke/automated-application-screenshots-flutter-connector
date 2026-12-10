import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/demo_host_support.dart';
import 'support/demo_server.dart';

void main() {
  silenceLogger();

  testWidgets('read_text reports switch and checkbox state', (tester) async {
    await tester.runAsync(() async {
      final server = await bindLoopback();
      final accepted = server.first;
      await tester.pumpWidget(liveInputHost(server, const _TogglePage()));
      final connection = await accepted;

      final response = await sendAndRead(tester, connection, {
        'command': 'read_text',
      });
      expect(response['event'], 'visible_text');
      final entries = (response['entries'] as List).cast<Map>();
      Map entryWith(String text) => entries.singleWhere(
        (entry) => (entry['text'] as String).contains(text),
      );
      Iterable<Map> unlabeled(String kind) => entries.where(
        (entry) => entry['kind'] == kind && entry['text'] == '',
      );

      final dualPane = entryWith('Dual-pane browsing');
      expect(dualPane['kind'], 'switch');
      expect(dualPane['checked'], isTrue);
      final hidden = entryWith('Hidden files');
      expect(hidden['kind'], 'switch');
      expect(hidden['checked'], isFalse);

      final bareSwitches = unlabeled('switch').toList();
      expect(bareSwitches, hasLength(1));
      expect(bareSwitches.single['checked'], isTrue);

      final terms = entryWith('Accept terms');
      expect(terms['kind'], 'checkbox');
      expect(terms['checked'], isTrue);

      final bareCheckboxes = unlabeled('checkbox').toList();
      expect(
        bareCheckboxes.where((entry) => entry['checked'] == false),
        hasLength(greaterThanOrEqualTo(2)),
      );
      final mixed = bareCheckboxes.where(
        (entry) => !entry.containsKey('checked'),
      );
      expect(mixed, hasLength(1));

      final save = entryWith('Save');
      expect(save['kind'], 'button');
      expect(save.containsKey('checked'), isFalse);

      final tapped = await sendAndRead(tester, connection, {
        'command': 'tap_text',
        'text': 'Hidden files',
      });
      expect(tapped['event'], 'text_tapped');

      await connection.close();
      await server.close();
    });
  });
}

class _TogglePage extends StatelessWidget {
  const _TogglePage();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SwitchListTile(
        title: const Text('Dual-pane browsing'),
        subtitle: const Text('Two panes side by side'),
        value: true,
        onChanged: (_) {},
      ),
      SwitchListTile(
        title: const Text('Hidden files'),
        value: false,
        onChanged: (_) {},
      ),
      Switch(value: true, onChanged: (_) {}),
      Checkbox(value: true, semanticLabel: 'Accept terms', onChanged: (_) {}),
      Checkbox(value: false, onChanged: (_) {}),
      Checkbox(value: false, onChanged: (_) {}),
      Checkbox(tristate: true, value: null, onChanged: (_) {}),
      ElevatedButton(onPressed: () {}, child: const Text('Save')),
    ],
  );
}
