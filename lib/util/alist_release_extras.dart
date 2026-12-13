class AlistReleaseExtras {
  final DateTime? publishedAt;
  final Map<String, String> sha256;
  final String? minSupported;

  /// File size in bytes per download key, when the manifest has it.
  final Map<String, int> size;

  const AlistReleaseExtras({this.publishedAt, this.sha256 = const {}, this.minSupported, this.size = const {}});
}
