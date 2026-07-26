// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Audio Extractor';

  @override
  String get stepSource => 'Source';

  @override
  String get stepSelect => 'Select';

  @override
  String get stepProcess => 'Process';

  @override
  String get sourceDir => 'Source Directory';

  @override
  String get browse => 'Browse';

  @override
  String get scan => 'Scan';

  @override
  String get scanning => 'Scanning...';

  @override
  String get noFilesFound => 'No video files found';

  @override
  String filesFound(Object count) {
    return '$count files';
  }

  @override
  String filesSelected(Object count) {
    return '$count selected';
  }

  @override
  String get selectAll => 'All';

  @override
  String get selectNone => 'None';

  @override
  String get select1Track => '1-Track';

  @override
  String get select5Track => '5-Track';

  @override
  String get filename => 'Filename';

  @override
  String get tracks => 'Tracks';

  @override
  String get size => 'Size';

  @override
  String get duration => 'Duration';

  @override
  String trackDetail(
    Object bitrate,
    Object ch,
    Object codec,
    Object hz,
    Object index,
  ) {
    return 'Track $index: $codec ${ch}ch ${hz}kHz $bitrate';
  }

  @override
  String get format => 'Format';

  @override
  String get bitrate => 'Bitrate';

  @override
  String get loudnessTarget => 'LUFS Target';

  @override
  String get loudnessDesc =>
      'Normalize loudness to -14 LUFS (YouTube standard)';

  @override
  String get outputDir => 'Output Directory';

  @override
  String get start => 'Start Extraction';

  @override
  String get cancel => 'Cancel';

  @override
  String processing(Object done, Object total) {
    return 'Processing $done / $total tracks';
  }

  @override
  String progressPercent(Object percent) {
    return '$percent%';
  }

  @override
  String get log => 'Log';

  @override
  String skip(Object name) {
    return 'SKIP $name (exists)';
  }

  @override
  String ok(Object name) {
    return 'OK  $name';
  }

  @override
  String fail(Object error, Object name) {
    return 'FAIL $name: $error';
  }

  @override
  String done(Object count) {
    return 'Done — $count tracks processed';
  }

  @override
  String get noFilesSelected => 'No files selected';

  @override
  String get scanFirst => 'Scan a directory first';
}
