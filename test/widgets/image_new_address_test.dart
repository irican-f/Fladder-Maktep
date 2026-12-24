import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fladder/models/items/images_models.dart';
import 'package:fladder/providers/shared_provider.dart';
import 'package:fladder/util/fladder_image.dart';
import 'package:fladder/util/image_sizing.dart';
import 'package:fladder/widgets/shared/faded_backdrop.dart';

/// Told apart by its key, not by its address, like the images of the app: fails at the old address only.
class _Provider extends ImageProvider<_Provider> {
  const _Provider(this.path, this.asked, this.picture);
  final String path;
  final List<String> asked;
  final ui.Image picture;

  @override
  Future<_Provider> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Provider key, ImageDecoderCallback decode) {
    asked.add(path);
    if (path.startsWith('http://old')) {
      scheduleMicrotask(() => imageCache.evict(key));
    }
    return OneFrameImageStreamCompleter(
      path.startsWith('http://old') ? Future.error('gone') : Future.value(ImageInfo(image: picture.clone())),
    );
  }

  @override
  bool operator ==(Object other) => other is _Provider;
  @override
  int get hashCode => 1;
}

class _Image extends ImageData {
  _Image(String address, this.asked, this.picture) : super(path: '$address/image', key: 'key');
  final List<String> asked;
  final ui.Image picture;

  @override
  ImageProvider sizedImageProvider(ImageRequestSize size, BoxFit fit) => _Provider(path, asked, picture);
}

void main() {
  for (final (name, build) in <(String, Widget Function(ImageData))>[
    ('a poster', (image) => FladderImage(image: image, imageErrorBuilder: (_, _, _) => const Text('broken'))),
    ('a backdrop', (image) => FadedBackdrop(image: image, fades: (left: 0, top: 0, right: 0, bottom: 0.2))),
  ]) {
    testWidgets('$name that failed at the old address is asked for at the new one', (tester) async {
      imageCache.clear();
      imageCache.clearLiveImages();
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final picture = (await tester.runAsync(() => createTestImage(width: 4, height: 4)))!;
      final asked = <String>[];
      Future<void> show(String address) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
            child: MaterialApp(home: build(_Image(address, asked, picture))),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show('http://old');
      tester.takeException();
      await show('http://new');
      expect(asked, ['http://old/image', 'http://new/image']);
      expect(find.text('broken'), findsNothing);
    });
  }
}
