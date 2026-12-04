import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:live_screens_example/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('live commands open named screens and capture a PNG', (
    tester,
  ) async {
    final binding = tester.binding as IntegrationTestWidgetsFlutterBinding;
    binding.shouldPropagateDevicePointerEvents = true;
    final semanticsHandle = tester.ensureSemantics();
    try {
      await tester.pump();
      await tester.runAsync(() async {
        final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
        final accepted = server.first;

        await tester.pumpWidget(
          LiveScreensExample(host: '127.0.0.1:${server.port}'),
        );
        final connection = await accepted;
        final events = StreamIterator<String>(
          connection
              .cast<List<int>>()
              .transform(utf8.decoder)
              .transform(const LineSplitter()),
        );

        Future<Map<String, dynamic>> send(Map<String, Object?> command) async {
          connection.write('${jsonEncode(command)}\n');
          await connection.flush();
          var done = false;
          final result = events.moveNext().then((hasEvent) {
            done = true;
            if (!hasEvent) throw StateError('app closed the connection');
            return Map<String, dynamic>.from(jsonDecode(events.current) as Map);
          });
          while (!done) {
            await tester.pump(const Duration(milliseconds: 16));
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
          return result;
        }

        expect(await send({'command': 'list_screens'}), {
          'event': 'screens',
          'screens': [
            {
              'name': 'home',
              'description': 'Home screen',
              'needs_login': false,
            },
            {
              'name': 'details',
              'description': 'Details screen',
              'needs_login': false,
            },
            {
              'name': 'long',
              'description': 'Long scrollable screen',
              'needs_login': false,
              'sections': ['bottom'],
            },
          ],
        });
        expect(await send({'command': 'navigate', 'screen': 'details'}), {
          'event': 'navigated',
          'screen': 'details',
        });
        await tester.pumpAndSettle();
        expect(find.text('Details screen'), findsOneWidget);

        final screenshot = await send({
          'command': 'screenshot',
          'name': 'details',
        });
        final png = base64Decode(screenshot['png'] as String);
        expect(screenshot['event'], 'screenshot');
        final image = await ui.instantiateImageCodec(png);
        final frame = await image.getNextFrame();
        expect(frame.image.width, greaterThan(0));
        expect(frame.image.height, greaterThan(0));
        frame.image.dispose();
        image.dispose();

        expect(await send({'command': 'navigate', 'screen': 'long'}), {
          'event': 'navigated',
          'screen': 'long',
        });
        await tester.pumpAndSettle();
        var currentVisibleText = await send({'command': 'read_text'});
        final scrollableFinder = find.ancestor(
          of: find.text('Bottom section'),
          matching: find.byType(Scrollable),
        );
        final scrollable = tester.state<ScrollableState>(
          scrollableFinder.first,
        );
        final scrollableRect = tester.getRect(scrollableFinder.first);
        final viewportSize =
            tester.view.physicalSize / tester.view.devicePixelRatio;
        final dragStart = [
          scrollableRect.center.dx / viewportSize.width,
          scrollableRect.center.dy / viewportSize.height,
        ];
        final dragEnd = [
          dragStart[0],
          (scrollableRect.top + scrollableRect.height * 0.1) /
              viewportSize.height,
        ];
        bool containsBottomSection(Map<String, dynamic> response) =>
            (response['entries'] as List).any(
              (entry) => (entry as Map)['text'] == 'Bottom section',
            );

        expect(containsBottomSection(currentVisibleText), isFalse);
        for (
          var drag = 0;
          drag < 4 && !containsBottomSection(currentVisibleText);
          drag++
        ) {
          final offsetBeforeDrag = scrollable.position.pixels;
          expect(
            await send({
              'command': 'gesture',
              'kind': 'drag',
              'from': dragStart,
              'to': dragEnd,
              'duration_ms': 300,
            }),
            {'event': 'gestured', 'kind': 'drag'},
          );
          expect(
            scrollable.position.pixels,
            greaterThan(offsetBeforeDrag),
            reason: 'live drag ${drag + 1} should scroll the active content',
          );
          currentVisibleText = await send({'command': 'read_text'});
        }
        expect(containsBottomSection(currentVisibleText), isTrue);

        expect(await send({'command': 'navigate', 'screen': 'home'}), {
          'event': 'navigated',
          'screen': 'home',
        });
        await tester.pumpAndSettle();

        expect(
          await send({
            'command': 'navigate',
            'screen': 'long',
            'theme': 'dark',
            'section': 'bottom',
          }),
          {'event': 'navigated', 'screen': 'long'},
        );
        await tester.pumpAndSettle();
        expect(find.text('Bottom section'), findsOneWidget);
        expect(
          Theme.of(tester.element(find.byType(Scaffold).last)).brightness,
          Brightness.dark,
        );

        final viewportCapture = await send({
          'command': 'screenshot',
          'name': 'long_viewport',
        });
        final fullCapture = await send({
          'command': 'screenshot',
          'name': 'long_full',
          'full': true,
        });
        final viewportCodec = await ui.instantiateImageCodec(
          base64Decode(viewportCapture['png'] as String),
        );
        final fullCodec = await ui.instantiateImageCodec(
          base64Decode(fullCapture['png'] as String),
        );
        final viewportFrame = await viewportCodec.getNextFrame();
        final fullFrame = await fullCodec.getNextFrame();
        expect(fullFrame.image.height, greaterThan(viewportFrame.image.height));
        viewportFrame.image.dispose();
        fullFrame.image.dispose();
        viewportCodec.dispose();
        fullCodec.dispose();

        expect(await send({'command': 'navigate', 'screen': 'home'}), {
          'event': 'navigated',
          'screen': 'home',
        });
        await tester.pumpAndSettle();
        expect(find.text('Home screen'), findsOneWidget);
        final visibleText = await send({'command': 'read_text'});
        expect(visibleText['event'], 'visible_text');
        expect(
          (visibleText['entries'] as List).any(
            (entry) => (entry as Map)['text'] == 'Open details',
          ),
          isTrue,
        );
        final openDetails = (visibleText['entries'] as List)
            .cast<Map>()
            .singleWhere((entry) => entry['text'] == 'Open details');
        final bounds = (openDetails['bounds'] as List).cast<num>();
        final viewSize =
            tester.view.physicalSize / tester.view.devicePixelRatio;
        final tapCenter = Offset(
          (bounds[0] + bounds[2]) * viewSize.width / 2,
          (bounds[1] + bounds[3]) * viewSize.height / 2,
        );
        final buttonCenter = tester.getRect(find.text('Open details')).center;
        expect(tapCenter.dx, closeTo(buttonCenter.dx, 1));
        expect(tapCenter.dy, closeTo(buttonCenter.dy, 1));
        expect(await send({'command': 'tap_text', 'text': 'Open details'}), {
          'event': 'text_tapped',
          'text': 'Open details',
        });
        await tester.tap(find.text('Open details'));
        await tester.pumpAndSettle();
        expect(find.text('Details screen'), findsOneWidget);

        await events.cancel();
        await connection.close();
        await server.close();
      });
    } finally {
      binding.shouldPropagateDevicePointerEvents = false;
      semanticsHandle.dispose();
    }
  }, semanticsEnabled: false);
}
