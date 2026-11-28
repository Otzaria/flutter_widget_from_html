import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fwfh_chewie/fwfh_chewie.dart';
import 'package:fwfh_webview/fwfh_webview.dart';
import 'package:measurer/measurer.dart';
import 'package:patrol/patrol.dart';

void main() {
  patrolTest('VideoPlayer', ($) async {
    var videoUrl =
        'https://flutter-widget-from-html.github.io/pages/flower.mp4';
    if (const bool.fromEnvironment('FWFH_LOCAL_VIDEO_FIXTURE')) {
      // iOS simulators use a bundled video; Android and signed iOS device
      // runs continue to exercise the network source. Both use the real
      // native player through the unchanged fwfh VideoPlayer widget.
      // https://docs.flutter.dev/cookbook/plugins/play-video#ios
      final file = await $.tester.runAsync(() async {
        final directory = await Directory.systemTemp.createTemp('fwfh-video-');
        addTearDown(() => directory.delete(recursive: true));
        final data = await rootBundle.load(
          'patrol_test/fixtures/aspect_ratio_16_9.mp4',
        );
        return File('${directory.path}/aspect_ratio_16_9.mp4').writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
      });
      expect(file, isNotNull);
      videoUrl = file!.uri.toString();
    }

    const loadingKey = ValueKey('video-loading');
    Object? videoError;
    final test = _AspectRatioTest(
      child: VideoPlayer(
        videoUrl,
        aspectRatio: 1,
        errorBuilder: (_, _, error) {
          videoError = error;
          return const SizedBox.shrink();
        },
        loadingBuilder: (_, _, _) => const Center(
          child: CircularProgressIndicator(key: loadingKey),
        ),
      ),
    );

    await $.pumpWidget(test);
    final stopwatch = Stopwatch()..start();
    while (find.byKey(loadingKey).evaluate().isNotEmpty &&
        stopwatch.elapsed < const Duration(seconds: 30)) {
      await $.pump(const Duration(milliseconds: 100));
    }
    expect(
      videoError,
      isNull,
      reason: 'Native video initialization: $videoUrl',
    );
    expect(
      find.byKey(loadingKey),
      findsNothing,
      reason: 'Native video initialization timed out: $videoUrl',
    );
    await $.pumpAndSettle();

    test.expectValueEquals(16 / 9);
    await $.pumpWidget(const SizedBox.shrink());
  });

  final webViewTestCases = ValueVariant(const {
    WebViewTestCase(input: 0.5, issue375: false),
    WebViewTestCase(input: 1.0, issue375: false),
    WebViewTestCase(input: 2.0, issue375: false),
    WebViewTestCase(input: 1.0, issue375: true),
  });

  patrolTest(
    'WebView',
    ($) async {
      final testCase = webViewTestCases.currentValue!;
      final test = await testCase.run($);

      for (var i = 0; ; i++) {
        await $.pump();
        await $.tester.runAsync(
          () => Future.delayed(const Duration(seconds: 3)),
        );
        await $.pump();

        try {
          test.expectValueEquals(testCase.input);
          break;
        } catch (e) {
          if (i >= 5) {
            // too many failures
            rethrow;
          }
        }
      }

      await $.pump();
      await $.pumpWidget(const SizedBox.shrink());
    },
    variant: webViewTestCases,
  );
}

class WebViewTestCase {
  final double input;
  final bool issue375;

  const WebViewTestCase({
    required this.input,
    required this.issue375,
  });

  Future<_AspectRatioTest> run(PatrolIntegrationTester $) async {
    final html =
        '''
<!doctype html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
</head>

<body style="background: gray; margin: 0">
  <div id="block" style="background: black; color: white;">&nbsp;</div>
  <script>
    let attempts = 0;
    const block = document.getElementById('block');

    function resize() {
      attempts++;

      const width = window.innerWidth;
      if (width === 0) {
        return setTimeout(resize, 10);
      }

      const height = width / $input;
      block.style.height = height + 'px';
      block.innerHTML = 'input={input}, attempts=' + attempts;
      return setTimeout(resize, 100);
    }

    resize();
  </script>
</body>
''';

    final webView = WebView(
      Uri.dataFromString(html, mimeType: 'text/html').toString(),
      aspectRatio: 16 / 9,
      autoResize: true,
      debuggingEnabled: true,
    );
    final test = _AspectRatioTest(child: webView);

    await $.pumpWidget(test);

    return test;
  }

  @override
  String toString() {
    return 'input=$input issue375=$issue375';
  }
}

class _AspectRatioTest extends StatelessWidget {
  static final _value = Expando<double>();

  final Widget child;

  const _AspectRatioTest({required this.child});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Measurer(
            onMeasure: (size, _) {
              debugPrint('onMeasure: size=${size.width}x${size.height}');
              _value[this] = size.width / size.height;
            },
            child: child,
          ),
        ),
      ),
    );
  }

  void expectValueEquals(double expected0) {
    const fractionDigits = 2;
    final powerOfTen = pow(10, fractionDigits);
    final actual0 = _value[this] ?? .0;
    final actual = (actual0 * powerOfTen).floorToDouble() / powerOfTen;
    final expected = (expected0 * powerOfTen).floorToDouble() / powerOfTen;
    final delta = (actual - expected).abs();
    expect(
      delta,
      lessThanOrEqualTo(0.02),
      reason: 'actual $actual0 != expected $expected0',
    );
  }
}
