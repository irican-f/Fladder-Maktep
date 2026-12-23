/// Position in an EPUB, stored in Jellyfin's playback ticks: hundred-thousandths of the whole book, times 10 000. Page
/// readers store `page * 10000` in the same field, so only read it for an EPUB.
class EpubPosition {
  static const _steps = 100000;
  static const _ticksPerStep = 10000;

  static int toTicks(double fraction) => (fraction.clamp(0.0, 1.0) * _steps).round() * _ticksPerStep;

  static double fromTicks(int ticks) => (ticks / _ticksPerStep / _steps).clamp(0.0, 1.0);
}
