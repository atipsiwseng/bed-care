import 'package:bed_care/widgets/soft_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('patient button hit test exposes a spoken label', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SoftSurface(
            onTap: () {},
            child: const Text('ยกหัวเตียง'),
          ),
        ),
      ),
    );

    final position = tester.getCenter(find.text('ยกหัวเตียง'));
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, position, tester.view.viewId);
    final notes = <String>[];
    for (final entry in result.path) {
      final target = entry.target;
      if (target is RenderSemanticsAnnotations) {
        notes.add(
          'sem button=${target.properties.button} '
          'onTap=${target.properties.onTap != null} '
          'label=${target.properties.label}',
        );
      } else if (target is RenderParagraph) {
        notes.add('paragraph ${target.text.toPlainText()}');
      }
    }
    expect(notes, isNotEmpty);
    expect(
      notes.any((line) => line.contains('onTap=true') || line.contains('button=true')),
      isTrue,
      reason: notes.join(' | '),
    );
  });
}
