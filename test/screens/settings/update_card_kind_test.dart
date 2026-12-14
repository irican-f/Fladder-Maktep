import 'package:flutter_test/flutter_test.dart';

import 'package:fladder/providers/update_downloader_provider.dart';
import 'package:fladder/screens/settings/widgets/update_card_kind.dart';

void main() {
  test('no newer release: up to date, no action, whatever the downloader says', () {
    for (final download in UpdateDownloadStateKind.values) {
      final kind = updateCardKind(hasNewerDownload: false, download: download);
      expect(kind, UpdateCardKind.upToDate);
      expect(kind.hasAction, isFalse);
    }
  });

  test('newer release maps each downloader state to its card', () {
    const expected = {
      UpdateDownloadStateKind.idle: UpdateCardKind.newVersion,
      UpdateDownloadStateKind.done: UpdateCardKind.newVersion,
      UpdateDownloadStateKind.downloading: UpdateCardKind.downloading,
      UpdateDownloadStateKind.verifying: UpdateCardKind.verifying,
      UpdateDownloadStateKind.ready: UpdateCardKind.ready,
      UpdateDownloadStateKind.installing: UpdateCardKind.installing,
      UpdateDownloadStateKind.failed: UpdateCardKind.failed,
    };
    expected.forEach((download, kind) {
      expect(updateCardKind(hasNewerDownload: true, download: download), kind, reason: '$download');
    });
  });

  test('only download, cancel, install and retry carry a button', () {
    expect(UpdateCardKind.values.where((k) => k.hasAction), [
      UpdateCardKind.newVersion,
      UpdateCardKind.downloading,
      UpdateCardKind.ready,
      UpdateCardKind.failed,
    ]);
  });

  group('UpdateCardFocusHandOver', () {
    final row = Object();
    final elsewhere = Object();

    test('Télécharger -> Annuler: the focused old button hands over to the new one', () {
      final handOver = UpdateCardFocusHandOver()..kindChanged(oldButtonHadFocus: true);
      expect(handOver.claim(row), isTrue);
    });

    test('no hand-over when the old button did not have the focus', () {
      final handOver = UpdateCardFocusHandOver()..kindChanged(oldButtonHadFocus: false);
      expect(handOver.claim(row), isFalse);
    });

    test('Annuler -> Vérification -> Installer: carried across the state without a button', () {
      final handOver = UpdateCardFocusHandOver()
        ..kindChanged(oldButtonHadFocus: true)
        ..parked(row)
        ..kindChanged(oldButtonHadFocus: false);
      expect(handOver.claim(row), isTrue);
    });

    test('the user moved away while no button existed: focus is not stolen', () {
      final handOver = UpdateCardFocusHandOver()
        ..kindChanged(oldButtonHadFocus: true)
        ..parked(row)
        ..kindChanged(oldButtonHadFocus: false);
      expect(handOver.claim(elsewhere), isFalse);
    });

    test('a claim is used once', () {
      final handOver = UpdateCardFocusHandOver()..kindChanged(oldButtonHadFocus: true);
      expect(handOver.claim(row), isTrue);
      handOver.kindChanged(oldButtonHadFocus: false);
      expect(handOver.claim(row), isFalse);
    });
  });
}
