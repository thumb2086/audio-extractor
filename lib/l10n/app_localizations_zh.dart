// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => '音軌提取工具';

  @override
  String get stepSource => '來源';

  @override
  String get stepSelect => '選取';

  @override
  String get stepProcess => '處理';

  @override
  String get sourceDir => '來源目錄';

  @override
  String get browse => '選擇';

  @override
  String get scan => '掃描';

  @override
  String get scanning => '掃描中...';

  @override
  String get noFilesFound => '找不到影片檔';

  @override
  String filesFound(Object count) {
    return '$count 個檔案';
  }

  @override
  String filesSelected(Object count) {
    return '已選 $count 個';
  }

  @override
  String get selectAll => '全部';

  @override
  String get selectNone => '取消';

  @override
  String get select1Track => '1 音軌';

  @override
  String get select5Track => '5 音軌';

  @override
  String get filename => '檔名';

  @override
  String get tracks => '音軌';

  @override
  String get size => '大小';

  @override
  String get duration => '長度';

  @override
  String trackDetail(
    Object bitrate,
    Object ch,
    Object codec,
    Object hz,
    Object index,
  ) {
    return '第 $index 軌: $codec ${ch}ch ${hz}kHz $bitrate';
  }

  @override
  String get format => '格式';

  @override
  String get bitrate => '碼率';

  @override
  String get loudnessTarget => '響度目標';

  @override
  String get loudnessDesc => '統一響度至 -14 LUFS（YouTube 標準）';

  @override
  String get outputDir => '輸出目錄';

  @override
  String get start => '開始提取';

  @override
  String get cancel => '取消';

  @override
  String processing(Object done, Object total) {
    return '處理中 $done / $total 音軌';
  }

  @override
  String progressPercent(Object percent) {
    return '$percent%';
  }

  @override
  String get log => '紀錄';

  @override
  String skip(Object name) {
    return '略過 $name（已存在）';
  }

  @override
  String ok(Object name) {
    return '完成 $name';
  }

  @override
  String fail(Object error, Object name) {
    return '失敗 $name: $error';
  }

  @override
  String done(Object count) {
    return '完成 — 已處理 $count 個音軌';
  }

  @override
  String get noFilesSelected => '未選取任何檔案';

  @override
  String get scanFirst => '請先掃描目錄';
}

/// The translations for Chinese, as used in Taiwan (`zh_TW`).
class AppLocalizationsZhTw extends AppLocalizationsZh {
  AppLocalizationsZhTw() : super('zh_TW');

  @override
  String get appTitle => '音軌提取工具';

  @override
  String get stepSource => '來源';

  @override
  String get stepSelect => '選取';

  @override
  String get stepProcess => '處理';

  @override
  String get sourceDir => '來源目錄';

  @override
  String get browse => '選擇';

  @override
  String get scan => '掃描';

  @override
  String get scanning => '掃描中...';

  @override
  String get noFilesFound => '找不到影片檔';

  @override
  String filesFound(Object count) {
    return '$count 個檔案';
  }

  @override
  String filesSelected(Object count) {
    return '已選 $count 個';
  }

  @override
  String get selectAll => '全部';

  @override
  String get selectNone => '取消';

  @override
  String get select1Track => '1 音軌';

  @override
  String get select5Track => '5 音軌';

  @override
  String get filename => '檔名';

  @override
  String get tracks => '音軌';

  @override
  String get size => '大小';

  @override
  String get duration => '長度';

  @override
  String trackDetail(
    Object bitrate,
    Object ch,
    Object codec,
    Object hz,
    Object index,
  ) {
    return '第 $index 軌: $codec ${ch}ch ${hz}kHz $bitrate';
  }

  @override
  String get format => '格式';

  @override
  String get bitrate => '碼率';

  @override
  String get loudnessTarget => '響度目標';

  @override
  String get loudnessDesc => '統一響度至 -14 LUFS（YouTube 標準）';

  @override
  String get outputDir => '輸出目錄';

  @override
  String get start => '開始提取';

  @override
  String get cancel => '取消';

  @override
  String processing(Object done, Object total) {
    return '處理中 $done / $total 音軌';
  }

  @override
  String progressPercent(Object percent) {
    return '$percent%';
  }

  @override
  String get log => '紀錄';

  @override
  String skip(Object name) {
    return '略過 $name（已存在）';
  }

  @override
  String ok(Object name) {
    return '完成 $name';
  }

  @override
  String fail(Object error, Object name) {
    return '失敗 $name: $error';
  }

  @override
  String done(Object count) {
    return '完成 — 已處理 $count 個音軌';
  }

  @override
  String get noFilesSelected => '未選取任何檔案';

  @override
  String get scanFirst => '請先掃描目錄';
}
