import 'package:fladder/providers/update_downloader_provider.dart';

/// What the update card shows, from the newest available release and the downloader state.
enum UpdateCardKind {
  newVersion,
  downloading,
  verifying,
  ready,
  installing,
  failed,
  upToDate;

  /// The card's single action: Télécharger, Annuler, Installer or Réessayer.
  bool get hasAction => switch (this) {
    newVersion || downloading || ready || failed => true,
    verifying || installing || upToDate => false,
  };
}

/// [hasNewerDownload]: a release newer than the installed one has a file for this platform.
/// Without one there is nothing to download, so any leftover downloader state reads as up to date.
UpdateCardKind updateCardKind({required bool hasNewerDownload, required UpdateDownloadStateKind download}) {
  if (!hasNewerDownload) {
    return UpdateCardKind.upToDate;
  }
  return switch (download) {
    UpdateDownloadStateKind.idle || UpdateDownloadStateKind.done => UpdateCardKind.newVersion,
    UpdateDownloadStateKind.downloading => UpdateCardKind.downloading,
    UpdateDownloadStateKind.verifying => UpdateCardKind.verifying,
    UpdateDownloadStateKind.ready => UpdateCardKind.ready,
    UpdateDownloadStateKind.installing => UpdateCardKind.installing,
    UpdateDownloadStateKind.failed => UpdateCardKind.failed,
  };
}

/// Hands the focus from the card's old action button to the new one when its kind changes.
///
/// When the focused button is removed, its FocusScope sends the focus back to the previous node (the row above), so
/// `autofocus` on the new button never fires. The card tells this helper what happened and asks whether to claim it.
/// Nodes are plain objects so the logic stays testable without a FocusManager.
class UpdateCardFocusHandOver {
  bool _pending = false;
  Object? _parkedOn;

  /// The card's kind changed. [oldButtonHadFocus]: the outgoing button held the primary focus.
  void kindChanged({required bool oldButtonHadFocus}) {
    if (oldButtonHadFocus) {
      _pending = true;
      _parkedOn = null;
    }
  }

  /// After the frame, the card has no button (Vérification, Installation): the focus is parked on [focused].
  void parked(Object? focused) {
    if (_pending) {
      _parkedOn ??= focused;
    }
  }

  /// After the frame, the card shows a new button and the focus is on [focused]. True: the new button takes it.
  /// False when nothing was handed over, or the user moved the focus away from where it was parked.
  bool claim(Object? focused) {
    final take = _pending && (_parkedOn == null || identical(_parkedOn, focused));
    _pending = false;
    _parkedOn = null;
    return take;
  }
}
