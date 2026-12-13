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
