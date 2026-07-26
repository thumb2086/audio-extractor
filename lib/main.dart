import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import 'models/video_file.dart';
import 'models/extract_config.dart';
import 'services/ffprobe_service.dart';
import 'services/extract_service.dart';
import 'l10n/app_localizations.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AudioExtractorApp());
}

class AudioExtractorApp extends StatelessWidget {
  const AudioExtractorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Audio Extractor',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,
      home: const HomePage(),
    );
  }
}

// ──────────────────────────── Home Page ────────────────────────────

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _step = 0;
  final _config = ExtractConfig();

  bool _scanning = false;
  List<VideoFile> _files = [];
  final Set<int> _selected = {};

  bool _running = false;
  bool _cancelFlag = false;
  int _progressDone = 0;
  int _progressTotal = 1;
  final List<LogLine> _logLines = [];
  final ScrollController _logCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    final home = Platform.environment['USERPROFILE'] ?? '';
    _config.sourceDir = p.joinAll([home, 'Videos', 'Overwolf', 'Insights Capture']);
    if (!Directory(_config.sourceDir).existsSync()) {
      _config.sourceDir = p.join(home, 'Videos');
    }
    _config.outputDir = p.join(_config.sourceDir, 'extracted_audio');
  }

  Future<void> _pickSource() async {
    final d = await FilePicker.getDirectoryPath();
    if (d != null) {
      _config.sourceDir = d;
      _config.outputDir = p.join(d, 'extracted_audio');
      setState(() {});
    }
  }

  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _files = [];
      _selected.clear();
    });

    final files = await FFprobeService.scanDirectory(_config.sourceDir);
    if (!mounted) return;

    setState(() {
      _files = files;
      _scanning = false;
      for (int i = 0; i < files.length; i++) {
        if (files[i].tracks.any((t) => !t.isSilence)) _selected.add(i);
      }
      if (_files.isNotEmpty) _step = 1;
    });
  }

  void _selectAll() =>
      setState(() => _selected.addAll(List.generate(_files.length, (i) => i)));
  void _selectNone() => setState(() => _selected.clear());
  void _selectByTrackCount(int n) {
    setState(() {
      _selected.clear();
      for (int i = 0; i < _files.length; i++) {
        if (_files[i].trackCount == n) _selected.add(i);
      }
    });
  }

  Future<void> _pickOutput() async {
    final d = await FilePicker.getDirectoryPath();
    if (d != null) setState(() => _config.outputDir = d);
  }

  Future<void> _start() async {
    if (_selected.isEmpty) {
      _snack(AppLocalizations.of(context)!.noFilesSelected);
      return;
    }

    final map = <String, List<int>>{};
    _progressTotal = 0;
    for (final i in _selected) {
      final f = _files[i];
      final indices = f.tracks.where((t) => !t.isSilence).map((t) => t.index).toList();
      if (indices.isNotEmpty) {
        map[f.path] = indices;
        _progressTotal += indices.length;
      }
    }
    if (_progressTotal == 0) _progressTotal = 1;

    setState(() {
      _running = true;
      _cancelFlag = false;
      _progressDone = 0;
      _logLines.clear();
    });

    await ExtractService.extractTracks(
      config: _config,
      fileTracks: map,
      onLog: (line) {
        if (!mounted) return;
        setState(() {
          final isErr = line.startsWith('FAIL');
          _logLines.add(LogLine(line, isErr));
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_logCtrl.hasClients) {
            _logCtrl.jumpTo(_logCtrl.position.maxScrollExtent);
          }
        });
      },
      onProgress: () {
        if (!mounted) return;
        setState(() => _progressDone++);
      },
      isCanceled: () => _cancelFlag,
    );

    if (!mounted) return;
    setState(() => _running = false);
    _snack(AppLocalizations.of(context)!.done(_progressDone));
  }

  void _cancel() => _cancelFlag = true;

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final bottomH = (_running || _progressDone > 0) ? 56.0 : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.appTitle),
        centerTitle: true,
      ),
      body: Stepper(
        currentStep: _step,
        onStepContinue: _step < 2
            ? () {
                if (_step == 1 && _selected.isEmpty) {
                  _snack(loc.noFilesSelected);
                  return;
                }
                setState(() => _step++);
              }
            : null,
        onStepCancel: _step > 0 ? () => setState(() => _step--) : null,
        controlsBuilder: (ctx, details) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              if (details.onStepContinue != null)
                FilledButton(
                  onPressed: details.onStepContinue,
                  child: Text(loc.stepProcess),
                ),
              if (details.onStepCancel != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: details.onStepCancel,
                  child: const Text('Back'),
                ),
              ],
            ],
          ),
        ),
        steps: [
          Step(
            title: Text('${loc.stepSource}  ${_files.isEmpty ? "" : "(${_files.length})"}'),
            isActive: _step >= 0,
            state: _files.isNotEmpty ? StepState.complete : StepState.indexed,
            content: _sourceStep(loc, theme),
          ),
          Step(
            title: Text('${loc.stepSelect} (${_selected.length})'),
            isActive: _step >= 1,
            state: _selected.isNotEmpty ? StepState.complete : StepState.indexed,
            content: _selectStep(loc, theme),
          ),
          Step(
            title: Text(loc.stepProcess),
            isActive: _step >= 2,
            content: _processStep(loc, theme),
          ),
        ],
      ),
      bottomNavigationBar: bottomH > 0 ? _bottomProgress(theme) : null,
    );
  }

  // ── Step 1 ──

  Widget _sourceStep(AppLocalizations loc, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(_config.sourceDir,
                  style: theme.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: _running ? null : _pickSource,
              icon: const Icon(Icons.folder, size: 18),
              label: Text(loc.browse),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: _running ? null : _scan,
              icon: _scanning
                  ? const SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh, size: 18),
              label: Text(_scanning ? loc.scanning : loc.scan),
            ),
          ],
        ),
        if (_files.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(loc.filesFound(_files.length),
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
        ],
      ],
    );
  }

  // ── Step 2 ──

  Widget _selectStep(AppLocalizations loc, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          children: [
            ActionChip(
              label: Text(loc.selectAll),
              onPressed: _running ? null : _selectAll,
              visualDensity: VisualDensity.compact,
            ),
            ActionChip(
              label: Text(loc.selectNone),
              onPressed: _running ? null : _selectNone,
              visualDensity: VisualDensity.compact,
            ),
            ActionChip(
              label: Text(loc.select1Track),
              onPressed: _running ? null : () => _selectByTrackCount(1),
              visualDensity: VisualDensity.compact,
            ),
            ActionChip(
              label: Text(loc.select5Track),
              onPressed: _running ? null : () => _selectByTrackCount(5),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_files.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Text(loc.scanFirst,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
          )
        else
          SizedBox(
            height: 300,
            child: ListView.builder(
              itemCount: _files.length,
              itemBuilder: (_, i) => _fileTile(i, loc, theme),
            ),
          ),
      ],
    );
  }

  Widget _fileTile(int i, AppLocalizations loc, ThemeData theme) {
    final f = _files[i];
    final checked = _selected.contains(i);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 2),
      child: ExpansionTile(
        leading: Checkbox(
          value: checked,
          onChanged: _running
              ? null
              : (v) => setState(() {
                    if (v == true) {
                      _selected.add(i);
                    } else {
                      _selected.remove(i);
                    }
                  }),
        ),
        title: Text(f.name, style: theme.textTheme.bodyMedium, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${f.trackCount} ${loc.tracks} | ${f.sizeLabel} | ${f.durationLabel}',
          style: theme.textTheme.bodySmall,
        ),
        children: f.tracks.map((t) {
          final tag = t.isSilence ? ' ⚠ silence' : '';
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Text(
              '  ${loc.trackDetail(t.index, t.codec, t.channels, (t.sampleRate / 1000).toStringAsFixed(0), t.bitRateLabel)}$tag',
              style: theme.textTheme.labelSmall?.copyWith(
                color: t.isSilence ? Colors.orange : null,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Step 3 ──

  Widget _processStep(AppLocalizations loc, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 130,
              child: DropdownButtonFormField<String>(
                initialValue: _config.format,
                decoration: const InputDecoration(
                    labelText: 'Format',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                items: ['aac', 'wav', 'flac']
                    .map((f) => DropdownMenuItem(value: f, child: Text(f.toUpperCase())))
                    .toList(),
                onChanged: _running ? null : (v) {
                    setState(() {
                      _config.format = v!;
                      _config.bitrate = v == 'aac' ? '384k' : '-';
                    });
                  },
              ),
            ),
            const SizedBox(width: 12),
            if (_config.format == 'aac')
              SizedBox(
                width: 110,
                child: DropdownButtonFormField<String>(
                  initialValue: _config.bitrate,
                  decoration: const InputDecoration(
                      labelText: 'Bitrate',
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                  items: ['128k', '192k', '256k', '320k', '384k', '512k']
                      .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                      .toList(),
                  onChanged: _running ? null : (v) => _config.bitrate = v!,
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_config.format == 'aac')
          Card(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(Icons.volume_up, size: 20,
                      color: theme.colorScheme.onSecondaryContainer),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(loc.loudnessDesc,
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSecondaryContainer)),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(_config.outputDir,
                  style: theme.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: _running ? null : _pickOutput,
              icon: const Icon(Icons.folder, size: 18),
              label: Text(loc.browse),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _running ? null : _start,
            icon: const Icon(Icons.play_arrow),
            label: Text(loc.start),
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
          ),
        ),
        if (_logLines.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('${loc.log} (${_logLines.length})',
              style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.all(8),
            child: ListView.builder(
              controller: _logCtrl,
              itemCount: _logLines.length,
              itemBuilder: (_, i) {
                final l = _logLines[i];
                return Text(l.text,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: l.isError ? theme.colorScheme.error : null,
                    ));
              },
            ),
          ),
        ],
      ],
    );
  }

  // ── Bottom Progress ──

  Widget _bottomProgress(ThemeData theme) {
    final pct = _progressTotal > 0 ? _progressDone / _progressTotal : 0.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(value: pct),
                const SizedBox(height: 4),
                Text(
                  AppLocalizations.of(context)!.processing(_progressDone, _progressTotal),
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          if (_running) ...[
            const SizedBox(width: 12),
            SizedBox(
              height: 30,
              child: OutlinedButton.icon(
                onPressed: _cancel,
                icon: const Icon(Icons.stop, size: 14),
                label: const Text('Cancel', style: TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    padding: const EdgeInsets.symmetric(horizontal: 10)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class LogLine {
  final String text;
  final bool isError;
  const LogLine(this.text, this.isError);
}
