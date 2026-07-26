import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

// ─── models ───

class AudioTrack {
  final int index;
  final String codec;
  final int channels;
  final int sampleRate;
  final int bitRate;
  const AudioTrack({required this.index, required this.codec, required this.channels, required this.sampleRate, required this.bitRate});
  factory AudioTrack.fromJson(Map<String, dynamic> j) => AudioTrack(
    index: j['index'] as int, codec: j['codec_name'] as String? ?? '?',
    channels: int.tryParse(j['channels']?.toString() ?? '') ?? 0,
    sampleRate: int.tryParse(j['sample_rate']?.toString() ?? '') ?? 0,
    bitRate: int.tryParse(j['bit_rate']?.toString() ?? '') ?? 0,
  );
  String get chLabel => '$channels ch';
  String get srLabel => sampleRate == 0 ? '?' : '${(sampleRate/1000).toStringAsFixed(0)}kHz';
  String get brLabel => bitRate == 0 ? '?' : '${(bitRate/1000).toStringAsFixed(0)}k';
  String get detail => 't$index: $codec $chLabel $srLabel ${bitRate > 0 && bitRate < 10000 ? "⚠silence" : brLabel}';
}

class VideoFile {
  final String path;
  final String name;
  final int size;
  final double duration;
  final List<AudioTrack> tracks;
  final DateTime mtime;
  VideoFile({required this.path, required this.name, required this.size, required this.duration, required this.tracks, required this.mtime});
  int get trackCount => tracks.length;
  String get sizeLabel {
    final b = size;
    if (b < 1024) return '${b}B';
    if (b < 1048576) return '${(b/1024).toStringAsFixed(1)}KB';
    if (b < 1073741824) return '${(b/1048576).toStringAsFixed(1)}MB';
    return '${(b/1073741824).toStringAsFixed(1)}GB';
  }
  String get durLabel {
    final t = duration.toInt(); final h = t ~/ 3600; final m = (t%3600) ~/ 60; final s = t % 60;
    return h > 0 ? '${h}h${m.toString().padLeft(2,'0')}m' : '${m}m${s.toString().padLeft(2,'0')}s';
  }
  Map<String, dynamic> toJson() => {
    'path': path, 'name': name, 'size': size, 'duration': duration, 'mtime': mtime.toIso8601String(),
    'tracks': tracks.map((t) => {'index': t.index, 'codec_name': t.codec, 'channels': t.channels, 'sample_rate': t.sampleRate, 'bit_rate': t.bitRate}).toList(),
  };
  factory VideoFile.fromJson(Map<String, dynamic> j) => VideoFile(
    path: j['path'] as String, name: j['name'] as String, size: j['size'] as int,
    duration: (j['duration'] as num).toDouble(),
    tracks: (j['tracks'] as List).map((t) => AudioTrack.fromJson(t as Map<String, dynamic>)).toList(),
    mtime: DateTime.tryParse(j['mtime'] as String? ?? '') ?? DateTime(2000),
  );
}

class Config {
  String sourceDir, outputDir, format, bitrate;
  int lufsTarget, silenceThreshold;
  Config({this.sourceDir = '', this.outputDir = '', this.format = 'aac', this.bitrate = '384k', this.lufsTarget = -14, this.silenceThreshold = 10000});
  Map<String, dynamic> toJson() => {'sourceDir': sourceDir, 'outputDir': outputDir, 'format': format, 'bitrate': bitrate, 'lufsTarget': lufsTarget, 'silenceThreshold': silenceThreshold};
  factory Config.fromJson(Map<String, dynamic> j) => Config(
    sourceDir: j['sourceDir'] as String? ?? '',
    outputDir: j['outputDir'] as String? ?? '',
    format: j['format'] as String? ?? 'aac',
    bitrate: j['bitrate'] as String? ?? '384k',
    lufsTarget: j['lufsTarget'] as int? ?? -14,
    silenceThreshold: j['silenceThreshold'] as int? ?? 10000,
  );
}

// ─── services ───

class AppData {
  static String get _dir => '${Platform.environment['LOCALAPPDATA'] ?? Platform.environment['TEMP'] ?? '.'}\\AudioExtractor';
  static String get configFile => '$_dir\\config.json';
  static String cacheFile(String dir) => '$_dir\\cache_${_safe(dir)}.json';

  static String _safe(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

  static Config loadConfig() {
    try { return Config.fromJson(jsonDecode(File(configFile).readAsStringSync()) as Map<String, dynamic>); }
    catch (_) { return Config(); }
  }
  static void saveConfig(Config c) {
    Directory(_dir).createSync(recursive: true);
    File(configFile).writeAsStringSync(jsonEncode(c.toJson()));
  }

  static List<VideoFile>? loadCache(String dir) {
    try {
      final f = File(cacheFile(dir));
      if (!f.existsSync()) return null;
      final data = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      final cached = (data['files'] as List).map((e) => VideoFile.fromJson(e as Map<String, dynamic>)).toList();
      final mtimes = (data['mtimes'] as List<dynamic>).map((e) => DateTime.tryParse(e as String) ?? DateTime(2000)).toList();
      for (int i = 0; i < cached.length && i < mtimes.length; i++) {
        final cur = File(cached[i].path);
        if (!cur.existsSync() || cur.lastModifiedSync().millisecondsSinceEpoch != mtimes[i].millisecondsSinceEpoch) return null;
      }
      return cached;
    } catch (_) { return null; }
  }
  static void saveCache(String dir, List<VideoFile> files) {
    try {
      Directory(_dir).createSync(recursive: true);
      File(cacheFile(dir)).writeAsStringSync(jsonEncode({
        'files': files.map((f) => f.toJson()).toList(),
        'mtimes': files.map((f) => f.mtime.toIso8601String()).toList(),
      }));
    } catch (_) {}
  }
}

class FFprobe {
  static Future<VideoFile?> probe(String path) async {
    try {
      final r = await Process.run('ffprobe', ['-v','quiet','-print_format','json',
        '-show_entries','stream=index,codec_type,codec_name,channels,sample_rate,bit_rate:format=duration,size', path],
      ).timeout(const Duration(seconds: 30));
      if (r.exitCode != 0) return null;
      final data = jsonDecode(r.stdout as String) as Map<String, dynamic>;
      final fmt = data['format'] as Map<String, dynamic>? ?? {};
      final streams = data['streams'] as List<dynamic>? ?? [];
      return VideoFile(
        path: path, name: p.basename(path),
        size: int.tryParse(fmt['size']?.toString() ?? '') ?? 0,
        duration: double.tryParse(fmt['duration']?.toString() ?? '') ?? 0,
        mtime: File(path).lastModifiedSync(),
        tracks: streams.where((s) => (s as Map<String, dynamic>)['codec_type'] == 'audio')
            .map((s) => AudioTrack.fromJson(s as Map<String, dynamic>)).toList(),
      );
    } catch (_) { return null; }
  }
}

class Extractor {
  static Future<void> run({
    required String src, required List<int> trackIds, required String outDir,
    required String format, required String bitrate, required int lufsTarget,
    required void Function(String) onLog, required VoidCallback onProgress,
    required bool Function() canceled,
  }) async {
    final d = Directory(outDir);
    if (!await d.exists()) await d.create(recursive: true);
    final stem = p.basenameWithoutExtension(src);
    for (final tidx in trackIds) {
      if (canceled()) break;
      final ext = switch (format) { 'wav' => '.wav', 'flac' => '.flac', _ => '.aac' };
      final out = p.join(outDir, '${stem}_track$tidx$ext');
      if (await File(out).exists()) { onLog('SKIP $stem\_track$tidx$ext (exists)'); onProgress(); continue; }
      final args = ['-y','-i',src,'-map','0:$tidx','-vn'];
      if (format == 'aac') {
        args.addAll(['-c:a','aac','-b:a',bitrate]);
        args.addAll(['-af','loudnorm=I=$lufsTarget:LRA=1:TP=-1']);
      } else if (format == 'flac') args.addAll(['-c:a','flac']);
      else args.addAll(['-c:a','pcm_s16le']);
      args.add(out);
      try {
        final r = await Process.run('ffmpeg', args).timeout(const Duration(hours: 1));
        if (r.exitCode == 0) onLog('OK  ${p.basename(out)}');
        else { var e = r.stderr as String; if (e.length > 200) e = e.substring(0,200); onLog('FAIL ${p.basename(out)}: ${e.replaceAll('\n',' ')}'); }
      } catch (e) { onLog('FAIL ${p.basename(out)}: $e'); }
      onProgress();
    }
  }
}

// ─── app ───

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Audio Extractor',
    theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true, brightness: Brightness.light),
    darkTheme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true, brightness: Brightness.dark),
    themeMode: ThemeMode.system,
    home: const HomePage(),
  ));
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _State();
}

class _State extends State<HomePage> {
  final _config = AppData.loadConfig();
  List<VideoFile> _files = [];
  final Set<int> _sel = {};
  bool _scanning = false, _running = false, _cancel = false;
  int _done = 0, _total = 1;
  final List<String> _logs = [];
  final _logCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    if (_config.sourceDir.isNotEmpty && Directory(_config.sourceDir).existsSync()) {
      _tryCache();
    }
  }

  void _tryCache() {
    final cached = AppData.loadCache(_config.sourceDir);
    if (cached != null) {
      _files = cached;
      final thr = _config.silenceThreshold;
      for (int i=0; i<_files.length; i++) {
        if (_files[i].tracks.any((t) => t.bitRate <= 0 || t.bitRate >= thr)) _sel.add(i);
      }
      setState(() {});
    }
  }

  Future<void> _pickSource() async {
    final d = await FilePicker.getDirectoryPath();
    if (d == null) return;
    _config.sourceDir = d; _config.outputDir = p.join(d, 'extracted_audio');
    AppData.saveConfig(_config);
    _tryCache();
  }

  Future<void> _scan() async {
    setState(() { _scanning = true; _files = []; _sel.clear(); });
    final exts = {'.mp4','.mov','.mkv','.avi','.m4v','.ts','.webm'};
    final paths = (await Directory(_config.sourceDir).list().where((e) => e is File && exts.contains(p.extension(e.path).toLowerCase())).map((e) => e.path).toList())
      ..sort();
    final files = <VideoFile>[];
    for (int i=0; i<paths.length; i++) {
      final f = await FFprobe.probe(paths[i]);
      if (f != null) files.add(f);
    }
    AppData.saveCache(_config.sourceDir, files);
    if (!mounted) return;
    setState(() { _files = files; _scanning = false;
      final thr = _config.silenceThreshold;
      for (int i=0; i<files.length; i++) { if (files[i].tracks.any((t) => t.bitRate <= 0 || t.bitRate >= thr)) _sel.add(i); }
    });
  }

  void _selAll() => setState(() => _sel.addAll(List.generate(_files.length, (i) => i)));
  void _selNone() => setState(() => _sel.clear());
  void _selN(int n) { setState(() { _sel.clear(); for (int i=0; i<_files.length; i++) { if (_files[i].trackCount == n) _sel.add(i); } }); }

  Future<void> _pickOut() async {
    final d = await FilePicker.getDirectoryPath();
    if (d != null) { _config.outputDir = d; AppData.saveConfig(_config); setState(() {}); }
  }

  Future<void> _start() async {
    if (_sel.isEmpty) { _snack('No files selected'); return; }
    _done = 0; _total = 0; _logs.clear();
    final thr = _config.silenceThreshold;
    for (final i in _sel) { _total += _files[i].tracks.where((t) => t.bitRate <= 0 || t.bitRate >= thr).length; }
    if (_total == 0) _total = 1;
    setState(() { _running = true; _cancel = false; });
    for (final i in _sel) {
      if (_cancel) break;
      final f = _files[i];
      final ids = f.tracks.where((t) => t.bitRate <= 0 || t.bitRate >= thr).map((t) => t.index).toList();
      if (ids.isEmpty) continue;
      await Extractor.run(
        src: f.path, trackIds: ids, outDir: _config.outputDir,
        format: _config.format, bitrate: _config.bitrate, lufsTarget: _config.lufsTarget,
        onLog: (l) { if (!mounted) return; setState(() => _logs.add(l)); WidgetsBinding.instance.addPostFrameCallback((_) { if (_logCtrl.hasClients) _logCtrl.jumpTo(_logCtrl.position.maxScrollExtent); }); },
        onProgress: () { if (!mounted) return; setState(() => _done++); },
        canceled: () => _cancel,
      );
    }
    if (!mounted) return;
    setState(() => _running = false);
    _snack('Done — $_done tracks');
  }

  void _snack(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  void _showSettings() {
    int lufs = _config.lufsTarget;
    int thr = _config.silenceThreshold;
    showDialog(context: context, builder: (ctx) {
      return StatefulBuilder(builder: (ctx, setDlg) {
        return AlertDialog(
          title: const Text('Settings'),
          content: SizedBox(
            width: 320,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('LUFS Target', style: Theme.of(ctx).textTheme.labelMedium),
              const SizedBox(height: 4),
              Slider(
                value: lufs.toDouble(), min: -30, max: 0, divisions: 30,
                label: '$lufs LUFS',
                onChanged: (v) => setDlg(() => lufs = v.round()),
              ),
              Text('$lufs LUFS ${lufs == -14 ? "(YouTube)" : lufs == -16 ? "(Podcast)" : lufs == -23 ? "(Broadcast)" : ""}',
                  style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 16),
              Text('Silence threshold (bitrate)', style: Theme.of(ctx).textTheme.labelMedium),
              const SizedBox(height: 4),
              DropdownButtonFormField<int>(
                initialValue: thr,
                items: [5000, 10000, 20000, 50000, 100000].map((v) => DropdownMenuItem(value: v, child: Text('$v bps'))).toList(),
                onChanged: (v) { if (v != null) setDlg(() => thr = v); },
                decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8), border: OutlineInputBorder()),
              ),
              Text('Tracks below this bitrate are considered silence and skipped', style: Theme.of(ctx).textTheme.labelSmall?.copyWith(color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(onPressed: () {
              _config.lufsTarget = lufs;
              _config.silenceThreshold = thr;
              AppData.saveConfig(_config);
              setState(() {});
              Navigator.pop(ctx);
            }, child: const Text('Save')),
          ],
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Audio Extractor'), centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: _showSettings,
          ),
          if (_files.isNotEmpty) Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text('${_files.length} files  ${_sel.isNotEmpty ? "| ${_sel.length} selected" : ""}', style: t.textTheme.bodySmall),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Source ──
          _section(Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            color: t.colorScheme.surfaceContainerHighest,
            child: Row(children: [
              Expanded(child: Text(_config.sourceDir.isEmpty ? '(no directory)' : _config.sourceDir,
                  style: t.textTheme.bodySmall, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 4),
              ActionChip(label: const Text('Browse'), onPressed: _running ? null : _pickSource, visualDensity: VisualDensity.compact),
              const SizedBox(width: 4),
              ActionChip(
                label: Text(_scanning ? 'Scanning...' : 'Scan'),
                onPressed: _running ? null : _scan, visualDensity: VisualDensity.compact,
                avatar: _scanning ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)) : null,
              ),
            ]),
          )),

          // ── Filters ──
          if (_files.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: Row(children: [
                Text('Select: ', style: t.textTheme.labelSmall),
                const SizedBox(width: 4),
                _chip('All', _selAll), _chip('None', _selNone), _chip('1-Track', () => _selN(1)), _chip('5-Track', () => _selN(5)),
              ]),
            ),

          // ── File List ──
          Expanded(
            child: _files.isEmpty
              ? Center(child: Text(_scanning ? 'Scanning...' : 'Select a directory and scan', style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)))
              : ListView.builder(
                  itemCount: _files.length,
                  itemBuilder: (_, i) => _fileTile(i, t),
                ),
          ),

          // ── Settings Bar ──
          _section(Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            color: t.colorScheme.surfaceContainerHigh,
            child: Column(children: [
              Row(children: [
                SizedBox(width: 100, child: DropdownButtonFormField<String>(
                  initialValue: _config.format, isDense: true,
                  decoration: const InputDecoration(labelText: 'Format', contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8), border: OutlineInputBorder()),
                  items: ['aac','wav','flac'].map((f) => DropdownMenuItem(value: f, child: Text(f.toUpperCase(), style: const TextStyle(fontSize: 13)))).toList(),
                  onChanged: _running ? null : (v) { _config.format = v!; _config.bitrate = v == 'aac' ? '384k' : '-'; AppData.saveConfig(_config); setState(() {}); },
                )),
                if (_config.format == 'aac') ...[
                  const SizedBox(width: 8),
                  SizedBox(width: 90, child: DropdownButtonFormField<String>(
                    initialValue: _config.bitrate, isDense: true,
                    decoration: const InputDecoration(labelText: 'Bitrate', contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8), border: OutlineInputBorder()),
                    items: ['128k','192k','256k','320k','384k','512k'].map((b) => DropdownMenuItem(value: b, child: Text(b, style: const TextStyle(fontSize: 13)))).toList(),
                    onChanged: _running ? null : (v) { _config.bitrate = v!; AppData.saveConfig(_config); setState(() {}); },
                  )),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _showSettings,
                    child: Text('${_config.lufsTarget} LUFS', style: t.textTheme.labelSmall?.copyWith(decoration: TextDecoration.underline)),
                  ),
                ],
                const Spacer(),
                FilledButton.icon(
                  onPressed: _running ? null : _start,
                  icon: const Icon(Icons.play_arrow, size: 18), label: const Text('Start'),
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
                ),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(child: Text('Output: ${_config.outputDir}', style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant), overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 4),
                TextButton(onPressed: _running ? null : _pickOut, child: const Text('Change', style: TextStyle(fontSize: 11))),
              ]),
            ]),
          )),

          // ── Progress ──
          if (_running || _done > 0) Container(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            decoration: BoxDecoration(color: t.colorScheme.surfaceContainer, border: Border(top: BorderSide(color: t.dividerColor))),
            child: Row(children: [
              Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                LinearProgressIndicator(value: _total > 0 ? _done / _total : 0),
                const SizedBox(height: 4),
                Text('$_done / $_total tracks', style: t.textTheme.labelSmall),
              ])),
              if (_running) ...[
                const SizedBox(width: 8),
                SizedBox(height: 28, child: OutlinedButton.icon(
                  onPressed: () => _cancel = true,
                  icon: const Icon(Icons.stop, size: 14), label: const Text('Cancel', style: TextStyle(fontSize: 11)),
                  style: OutlinedButton.styleFrom(foregroundColor: t.colorScheme.error, padding: const EdgeInsets.symmetric(horizontal: 10)),
                )),
              ],
            ]),
          ),

          // ── Log ──
          if (_logs.isNotEmpty) Container(
            height: 140,
            decoration: BoxDecoration(color: t.colorScheme.surfaceContainerHighest, border: Border(top: BorderSide(color: t.dividerColor))),
            padding: const EdgeInsets.all(6),
            child: ListView.builder(
              controller: _logCtrl,
              itemCount: _logs.length,
              itemBuilder: (_, i) {
                final l = _logs[i];
                return Text(l, style: TextStyle(fontFamily: 'monospace', fontSize: 10, color: l.startsWith('FAIL') ? t.colorScheme.error : null));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(Widget w) => w;
  Widget _chip(String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 4),
    child: ActionChip(label: Text(label, style: const TextStyle(fontSize: 11)), onPressed: _running ? null : onTap, visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 4)),
  );

  Widget _fileTile(int i, ThemeData t) {
    final f = _files[i];
    final checked = _sel.contains(i);
    return InkWell(
      onTap: _running ? null : () => setState(() { if (checked) _sel.remove(i); else _sel.add(i); }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: t.dividerColor))),
        child: Row(children: [
          Checkbox(value: checked, onChanged: _running ? null : (v) => setState(() { if (v == true) _sel.add(i); else _sel.remove(i); }), visualDensity: VisualDensity.compact),
          const SizedBox(width: 4),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.name, style: t.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
            Text('${f.trackCount} tracks | ${f.sizeLabel} | ${f.durLabel}', style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            if (f.trackCount > 0) Text(f.tracks.map((t) => t.detail).join('  |  '), style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant, fontSize: 10), overflow: TextOverflow.ellipsis),
          ])),
        ]),
      ),
    );
  }
}
