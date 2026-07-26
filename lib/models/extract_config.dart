class ExtractConfig {
  String format;
  String bitrate;
  int lufsTarget;
  String sourceDir;
  String outputDir;
  List<String> selectedPaths;

  ExtractConfig({
    this.format = 'aac',
    this.bitrate = '384k',
    this.lufsTarget = -14,
    this.sourceDir = '',
    this.outputDir = '',
    this.selectedPaths = const [],
  });

  bool get useLoudnorm => format == 'aac';
  String get lufsFilter => 'loudnorm=I=${lufsTarget}:LRA=1:TP=-1';
}
