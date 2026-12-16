import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/screens/shared/user_avatar_editor.dart';

void main() {
  test('hasProfilePicture reads the tag of the avatar URL', () {
    expect(hasProfilePicture('https://srv/Users/abc/Images/Primary?tag=f875'), isTrue);
    expect(hasProfilePicture('https://srv/Users/abc/Images/Primary'), isFalse);
    expect(hasProfilePicture('https://srv/Users/abc/Images/Primary?tag='), isFalse);
    expect(hasProfilePicture(''), isFalse);
  });

  test('imageMimeType maps the file extension', () {
    expect(imageMimeType('photo.JPG'), 'image/jpeg');
    expect(imageMimeType('a.b.png'), 'image/png');
    expect(imageMimeType('x.webp'), 'image/webp');
  });
}
