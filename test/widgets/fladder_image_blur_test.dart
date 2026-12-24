import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/util/fladder_image.dart';

void main() {
  testWidgets('the blurred background fills the page, not 16 pixels of it', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          // As NestedScaffold lays it out: nothing gives it a size.
          home: Stack(
            children: [
              FladderImage(
                image: ImageData(path: 'http://localhost/a', hash: 'LEHV6nWB2yk8pyo0adR*.7kCMdnj', key: 'a'),
                blurOnly: true,
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(Image)), const Size(800, 600));
  });
}
