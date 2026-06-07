import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

void main() => runApp(const MouseGestureApp());

class GestureAction {
  final String type; // open_url, run_command, keyboard_shortcut
  final String value;
  GestureAction({required this.type, required this.value});

  Map<String, dynamic> toJson() => {'type': type, 'value': value};
  factory GestureAction.fromJson(Map<String, dynamic> json) =>
      GestureAction(type: json['type'] ?? '', value: json['value'] ?? '');
}

class GestureDefinition {
  final String id;
  String name;
  String directions;
  GestureAction action;
  bool enabled;

  GestureDefinition({
    required this.id,
    required this.name,
    required this.directions,
    required this.action,
    this.enabled = true,
  });

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'directions': directions,
    'action': action.toJson(), 'enabled': enabled,
  };

  factory GestureDefinition.fromJson(Map<String, dynamic> json) =>
      GestureDefinition(
        id: json['id'] ?? '',
        name: json['name'] ?? '',
        directions: json['directions'] ?? '',
        action: GestureAction.fromJson(json['action'] ?? {}),
        enabled: json['enabled'] ?? true,
      );
}

class MouseGestureApp extends StatelessWidget {
  const MouseGestureApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MouseGesture',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF795548)), useMaterial3: true),
      home: const GestureHomePage(),
    );
  }
}

class GestureHomePage extends StatefulWidget {
  const GestureHomePage({super.key});
  @override
  State<GestureHomePage> createState() => _GestureHomePageState();
}

class _GestureHomePageState extends State<GestureHomePage> {
  List<GestureDefinition> _gestures = [];
  String _configPath = '';
  bool _isLoading = true;
  List<Offset> _testPoints = [];
  String _detectedGesture = '';
  String _lastOutput = '';
  int _testOutputTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _initConfig();
  }

  Future<void> _initConfig() async {
    final home = Platform.environment['HOME'] ?? '/tmp';
    _configPath = '$home/Library/Application Support/MouseGesture/gestures.json';
    await _loadGestures();
  }

  Future<void> _loadGestures() async {
    setState(() => _isLoading = true);
    try {
      final file = File(_configPath);
      if (await file.exists()) {
        final content = await file.readAsString();
        final List<dynamic> jsonList = jsonDecode(content);
        setState(() {
          _gestures = jsonList.map((j) => GestureDefinition.fromJson(j)).toList();
          _isLoading = false;
        });
      } else {
        _gestures = [
          GestureDefinition(id: '1', name: 'Open Google', directions: 'DR',
            action: GestureAction(type: 'open_url', value: 'https://www.google.com')),
          GestureDefinition(id: '2', name: 'List Desktop', directions: 'UL',
            action: GestureAction(type: 'run_command', value: 'ls -la ~/Desktop')),
          GestureDefinition(id: '3', name: 'Open Finder', directions: 'RU',
            action: GestureAction(type: 'run_command', value: 'open .')),
        ];
        await _saveGestures();
        setState(() => _isLoading = false);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      _showMessage('Load failed: $e');
    }
  }

  Future<void> _saveGestures() async {
    try {
      final file = File(_configPath);
      await file.parent.create(recursive: true);
      final jsonList = _gestures.map((g) => g.toJson()).toList();
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(jsonList));
    } catch (e) {
      _showMessage('Save failed: $e');
    }
  }

  Future<void> _exportGestures() async {
    try {
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Gestures',
        fileName: 'mouse_gestures.json',
        type: FileType.any,
      );
      if (outputPath == null) return;
      final file = File(outputPath);
      final jsonList = _gestures.map((g) => g.toJson()).toList();
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(jsonList));
      _showMessage('Exported to: $outputPath');
    } catch (e) {
      _showMessage('Export failed: $e');
    }
  }

  Future<void> _importGestures() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result == null || result.files.isEmpty) return;
      final path = result.files.first.path;
      if (path == null) return;

      final file = File(path);
      if (await file.exists()) {
        final content = await file.readAsString();
        final List<dynamic> jsonList = jsonDecode(content);
        setState(() {
          _gestures = jsonList.map((j) => GestureDefinition.fromJson(j)).toList();
        });
        await _saveGestures();
        _showMessage('Imported ${_gestures.length} gestures');
      }
    } catch (e) {
      _showMessage('Import failed: $e');
    }
  }

  Future<void> _executeAction(GestureDefinition gesture) async {
    final action = gesture.action;
    String output = '';
    try {
      if (action.type == 'open_url') {
        final proc = await Process.run('open', [action.value]);
        output = proc.exitCode == 0 ? 'Opened: ${action.value}' : 'Error: ${proc.stderr}';
      } else if (action.type == 'run_command') {
        final proc = await Process.run('sh', ['-c', action.value]);
        output = proc.stdout.toString();
        if (proc.stderr.toString().isNotEmpty) {
          output += '\n[stderr] ${proc.stderr}';
        }
        output += '\nExit code: ${proc.exitCode}';
      } else {
        output = 'Keyboard shortcut action: ${action.value}';
      }
    } catch (e) {
      output = 'Execution error: $e';
    }
    setState(() => _lastOutput = output);
  }

  void _addOrEditGesture({GestureDefinition? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final directionsController = TextEditingController(text: existing?.directions ?? '');
    final actionValueController = TextEditingController(text: existing?.action.value ?? '');
    String actionType = existing?.action.type ?? 'open_url';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(existing != null ? 'Edit Gesture' : 'Add Gesture'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(labelText: 'Gesture Name', hintText: 'e.g. Open Browser'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: directionsController,
                      decoration: const InputDecoration(
                        labelText: 'Direction Pattern',
                        hintText: 'U=Up, D=Down, L=Left, R=Right',
                        helperText: 'e.g. DR = Down+Right',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: actionType,
                      decoration: const InputDecoration(labelText: 'Action Type'),
                      items: const [
                        DropdownMenuItem(value: 'open_url', child: Text('Open URL')),
                        DropdownMenuItem(value: 'run_command', child: Text('Run Command')),
                        DropdownMenuItem(value: 'keyboard_shortcut', child: Text('Keyboard Shortcut')),
                      ],
                      onChanged: (v) => setDialogState(() => actionType = v ?? 'open_url'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: actionValueController,
                      decoration: InputDecoration(
                        labelText: 'Action Value',
                        hintText: actionType == 'open_url'
                            ? 'https://example.com'
                            : actionType == 'run_command'
                                ? 'open -a Safari'
                                : 'Cmd+C',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () {
                    final gesture = GestureDefinition(
                      id: existing?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
                      name: nameController.text,
                      directions: directionsController.text.toUpperCase(),
                      action: GestureAction(type: actionType, value: actionValueController.text),
                      enabled: existing?.enabled ?? true,
                    );
                    setState(() {
                      if (existing != null) {
                        final idx = _gestures.indexWhere((g) => g.id == existing.id);
                        if (idx >= 0) _gestures[idx] = gesture;
                      } else {
                        _gestures.add(gesture);
                      }
                    });
                    _saveGestures();
                    Navigator.pop(context);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _deleteGesture(GestureDefinition gesture) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: Text('Delete gesture "${gesture.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              setState(() => _gestures.removeWhere((g) => g.id == gesture.id));
              _saveGestures();
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _toggleGesture(GestureDefinition gesture) {
    setState(() => gesture.enabled = !gesture.enabled);
    _saveGestures();
  }

  String _directionToSymbol(String dir) {
    return dir.replaceAll('U', '↑').replaceAll('D', '↓').replaceAll('L', '←').replaceAll('R', '→');
  }

  String _actionTypeLabel(String type) {
    switch (type) {
      case 'open_url': return 'URL';
      case 'run_command': return 'CMD';
      case 'keyboard_shortcut': return 'KEY';
      default: return type;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
  }

  void _onTestPanStart(DragStartDetails details) {
    setState(() {
      _testPoints = [details.localPosition];
      _detectedGesture = '';
    });
  }

  void _onTestPanUpdate(DragUpdateDetails details) {
    setState(() => _testPoints.add(details.localPosition));
  }

  void _onTestPanEnd(DragEndDetails details) {
    if (_testPoints.length < 2) return;

    String pattern = '';
    for (int i = 1; i < _testPoints.length; i += 5) {
      if (i >= _testPoints.length) break;
      final dx = _testPoints[i].dx - _testPoints[i - 1].dx;
      final dy = _testPoints[i].dy - _testPoints[i - 1].dy;
      if (dx.abs() > dy.abs()) {
        pattern += dx > 0 ? 'R' : 'L';
      } else {
        pattern += dy > 0 ? 'D' : 'U';
      }
    }

    String simplified = '';
    for (int i = 0; i < pattern.length; i++) {
      if (i == 0 || pattern[i] != pattern[i - 1]) simplified += pattern[i];
    }

    GestureDefinition? matched;
    for (final gesture in _gestures) {
      if (gesture.enabled && (simplified.contains(gesture.directions) || gesture.directions.contains(simplified))) {
        matched = gesture;
        break;
      }
    }

    setState(() {
      if (matched != null) {
        _detectedGesture = 'Detected: $simplified → ${matched.name} (executing...)';
        _executeAction(matched);
      } else {
        _detectedGesture = 'Detected: $simplified → No match';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('MouseGesture - Gesture Manager'),
          backgroundColor: const Color(0xFF795548),
          foregroundColor: Colors.white,
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.gesture), text: 'Gestures'),
              Tab(icon: Icon(Icons.touch_app), text: 'Test Area'),
            ],
            indicatorColor: Colors.white, labelColor: Colors.white, unselectedLabelColor: Colors.white70,
          ),
          actions: [
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                if (value == 'export') _exportGestures();
                if (value == 'import') _importGestures();
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'export', child: Text('Export JSON')),
                const PopupMenuItem(value: 'import', child: Text('Import JSON')),
              ],
            ),
          ],
        ),
        body: TabBarView(
          children: [
            _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _gestures.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.gesture, size: 64, color: Colors.grey),
                            const SizedBox(height: 16),
                            const Text('No gestures defined', style: TextStyle(color: Colors.grey)),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => _addOrEditGesture(),
                              icon: const Icon(Icons.add),
                              label: const Text('Add Gesture'),
                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF795548), foregroundColor: Colors.white),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(8),
                        itemCount: _gestures.length,
                        itemBuilder: (context, index) {
                          final gesture = _gestures[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                            child: ListTile(
                              leading: Container(
                                width: 48, height: 48,
                                decoration: BoxDecoration(
                                  color: gesture.enabled
                                      ? const Color(0xFF795548).withAlpha(25)
                                      : Colors.grey.withAlpha(25),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Center(
                                  child: Text(
                                    _directionToSymbol(gesture.directions),
                                    style: TextStyle(
                                      fontSize: 18, fontWeight: FontWeight.bold,
                                      color: gesture.enabled ? const Color(0xFF795548) : Colors.grey,
                                    ),
                                  ),
                                ),
                              ),
                              title: Row(
                                children: [
                                  Expanded(child: Text(gesture.name, style: TextStyle(
                                    color: gesture.enabled ? null : Colors.grey,
                                  ))),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _actionTypeLabel(gesture.action.type) == 'CMD'
                                          ? Colors.blue.withAlpha(25)
                                          : _actionTypeLabel(gesture.action.type) == 'URL'
                                              ? Colors.green.withAlpha(25)
                                              : Colors.orange.withAlpha(25),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(_actionTypeLabel(gesture.action.type),
                                      style: TextStyle(fontSize: 10,
                                        color: _actionTypeLabel(gesture.action.type) == 'CMD'
                                            ? Colors.blue
                                            : _actionTypeLabel(gesture.action.type) == 'URL'
                                                ? Colors.green : Colors.orange)),
                                  ),
                                ],
                              ),
                              subtitle: Text(gesture.action.value, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: gesture.enabled ? null : Colors.grey)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(gesture.enabled ? Icons.toggle_on : Icons.toggle_off,
                                      size: 28, color: gesture.enabled ? const Color(0xFF4CAF50) : Colors.grey),
                                    onPressed: () => _toggleGesture(gesture),
                                    tooltip: gesture.enabled ? 'Disable' : 'Enable',
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.play_arrow, size: 20, color: Color(0xFF2196F3)),
                                    onPressed: () {
                                      _executeAction(gesture);
                                      setState(() => _lastOutput = 'Executing: ${gesture.name}...');
                                    },
                                    tooltip: 'Test Run',
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit, size: 20),
                                    onPressed: () => _addOrEditGesture(existing: gesture),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete, size: 20, color: Colors.red),
                                    onPressed: () => _deleteGesture(gesture),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
            Column(
              children: [
                Expanded(
                  child: GestureDetector(
                    onPanStart: _onTestPanStart,
                    onPanUpdate: _onTestPanUpdate,
                    onPanEnd: _onTestPanEnd,
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFF795548)),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: CustomPaint(
                        painter: GesturePainter(_testPoints),
                        child: Center(
                          child: _testPoints.isEmpty
                              ? const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.touch_app, size: 48, color: Colors.grey),
                                    SizedBox(height: 8),
                                    Text('Draw a gesture here to test', style: TextStyle(color: Colors.grey)),
                                  ],
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_detectedGesture.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    width: double.infinity,
                    color: const Color(0xFF795548).withAlpha(25),
                    child: Text(_detectedGesture,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF795548)),
                      textAlign: TextAlign.center),
                  ),
                if (_lastOutput.isNotEmpty)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[900],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SingleChildScrollView(
                        child: Text(_lastOutput,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Color(0xFF4CAF50))),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _addOrEditGesture(),
          backgroundColor: const Color(0xFF795548),
          child: const Icon(Icons.add, color: Colors.white),
        ),
      ),
    );
  }
}

class GesturePainter extends CustomPainter {
  final List<Offset> points;
  GesturePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = const Color(0xFF795548)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path();
    path.moveTo(points[0].dx, points[0].dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant GesturePainter oldDelegate) => oldDelegate.points != points;
}
