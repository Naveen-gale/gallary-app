import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import '../../core/theme/app_colors.dart';
import '../../models/photo_model.dart';

class PhotoEditorScreen extends StatefulWidget {
  final Uint8List imageBytes;
  final PhotoModel photo;

  const PhotoEditorScreen({
    super.key,
    required this.imageBytes,
    required this.photo,
  });

  @override
  State<PhotoEditorScreen> createState() => _PhotoEditorScreenState();
}

class _PhotoEditorScreenState extends State<PhotoEditorScreen> {
  late img.Image _originalImage;
  late img.Image _currentImage;
  Uint8List? _displayBytes;
  bool _isProcessing = false;

  // Adjustments
  double _brightness = 0;
  double _contrast = 0;
  double _saturation = 0;
  int _rotation = 0;
  bool _flipH = false;
  bool _flipV = false;
  int _selectedFilter = 0;
  String _activeTab = 'adjust';

  // Undo/redo
  final List<_EditorState> _undoStack = [];
  final List<_EditorState> _redoStack = [];

  // Draw
  // ignore: unused_field
  final List<_DrawStroke> _drawStrokes = [];
  Color _drawColor = Colors.red;
  double _drawWidth = 3.0;

  // Text overlays
  // ignore: unused_field
  final List<_TextOverlay> _textOverlays = [];

  @override
  void initState() {
    super.initState();
    _decodeImage();
  }

  void _decodeImage() {
    final decoded = img.decodeImage(widget.imageBytes);
    if (decoded != null) {
      _originalImage = decoded;
      _currentImage = img.Image.from(decoded);
      _displayBytes = widget.imageBytes;
    }
  }

  void _saveState() {
    _undoStack.add(_EditorState(
      brightness: _brightness,
      contrast: _contrast,
      saturation: _saturation,
      rotation: _rotation,
      flipH: _flipH,
      flipV: _flipV,
      selectedFilter: _selectedFilter,
    ));
    _redoStack.clear();
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    _redoStack.add(_EditorState(
      brightness: _brightness,
      contrast: _contrast,
      saturation: _saturation,
      rotation: _rotation,
      flipH: _flipH,
      flipV: _flipV,
      selectedFilter: _selectedFilter,
    ));
    final state = _undoStack.removeLast();
    setState(() {
      _brightness = state.brightness;
      _contrast = state.contrast;
      _saturation = state.saturation;
      _rotation = state.rotation;
      _flipH = state.flipH;
      _flipV = state.flipV;
      _selectedFilter = state.selectedFilter;
    });
    _applyAll();
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_EditorState(
      brightness: _brightness,
      contrast: _contrast,
      saturation: _saturation,
      rotation: _rotation,
      flipH: _flipH,
      flipV: _flipV,
      selectedFilter: _selectedFilter,
    ));
    final state = _redoStack.removeLast();
    setState(() {
      _brightness = state.brightness;
      _contrast = state.contrast;
      _saturation = state.saturation;
      _rotation = state.rotation;
      _flipH = state.flipH;
      _flipV = state.flipV;
      _selectedFilter = state.selectedFilter;
    });
    _applyAll();
  }

  Future<void> _applyAll() async {
    setState(() => _isProcessing = true);

    await Future.delayed(Duration.zero); // Yield to UI

    var result = img.Image.from(_originalImage);

    // Rotation
    if (_rotation == 90) result = img.copyRotate(result, angle: 90);
    if (_rotation == 180) result = img.copyRotate(result, angle: 180);
    if (_rotation == 270) result = img.copyRotate(result, angle: 270);

    // Flip
    if (_flipH) result = img.flipHorizontal(result);
    if (_flipV) result = img.flipVertical(result);

    // Brightness
    if (_brightness != 0) {
      result = img.adjustColor(result, brightness: 1 + _brightness);
    }

    // Contrast
    if (_contrast != 0) {
      result = img.contrast(result, contrast: 100 + (_contrast * 100));
    }

    // Saturation
    if (_saturation != 0) {
      result = img.adjustColor(result, saturation: 1 + _saturation);
    }

    // Filters
    if (_selectedFilter == 1) result = img.grayscale(result);
    if (_selectedFilter == 2) result = img.sepia(result);
    if (_selectedFilter == 3) result = img.invert(result);
    if (_selectedFilter == 4) {
      result = img.adjustColor(result, brightness: 1.1, saturation: 1.3);
    }
    if (_selectedFilter == 5) {
      result = img.adjustColor(result, brightness: 0.9, contrast: 1.2);
    }

    _currentImage = result;
    _displayBytes = Uint8List.fromList(img.encodeJpg(result, quality: 90));

    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _save() async {
    setState(() => _isProcessing = true);
    try {
      await _applyAll();
      final bytes = Uint8List.fromList(img.encodeJpg(_currentImage, quality: 95));
      if (mounted) Navigator.pop(context, bytes);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save edited photo')),
        );
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Edit Photo'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo_rounded),
            onPressed: _undoStack.isNotEmpty ? _undo : null,
          ),
          IconButton(
            icon: const Icon(Icons.redo_rounded),
            onPressed: _redoStack.isNotEmpty ? _redo : null,
          ),
          TextButton(
            onPressed: _isProcessing ? null : _save,
            child: const Text('Save', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
      body: Column(
        children: [
          // Image preview
          Expanded(
            child: Center(
              child: _isProcessing && _displayBytes == null
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Stack(
                      children: [
                        if (_displayBytes != null)
                          Image.memory(
                            _displayBytes!,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                          ),
                        if (_isProcessing)
                          const Positioned.fill(
                            child: Center(
                              child: CircularProgressIndicator(color: Colors.white),
                            ),
                          ),
                      ],
                    ),
            ),
          ),

          // Tool tabs
          Container(
            color: const Color(0xFF1A1A24),
            child: Column(
              children: [
                // Tab selector
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildTab('adjust', Icons.tune_rounded, 'Adjust'),
                      _buildTab('filters', Icons.filter_vintage_rounded, 'Filters'),
                      _buildTab('transform', Icons.crop_rotate_rounded, 'Transform'),
                      _buildTab('draw', Icons.brush_rounded, 'Draw'),
                      _buildTab('text', Icons.text_fields_rounded, 'Text'),
                    ],
                  ),
                ),

                // Tool panel
                Container(
                  height: 120,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildToolPanel(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(String id, IconData icon, String label) {
    final selected = _activeTab == id;
    return InkWell(
      onTap: () => setState(() => _activeTab = id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? AppColors.primary : Colors.white54, size: 20),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(
              color: selected ? AppColors.primary : Colors.white54,
              fontSize: 11,
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildToolPanel() {
    switch (_activeTab) {
      case 'adjust':
        return _buildAdjustPanel();
      case 'filters':
        return _buildFiltersPanel();
      case 'transform':
        return _buildTransformPanel();
      case 'draw':
        return _buildDrawPanel();
      case 'text':
        return _buildTextPanel();
      default:
        return const SizedBox();
    }
  }

  Widget _buildAdjustPanel() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildSlider('Brightness', _brightness, -0.5, 0.5, (v) {
          _saveState();
          _brightness = v;
          _applyAll();
        }),
        _buildSlider('Contrast', _contrast, -0.5, 0.5, (v) {
          _saveState();
          _contrast = v;
          _applyAll();
        }),
        _buildSlider('Saturation', _saturation, -1, 1, (v) {
          _saveState();
          _saturation = v;
          _applyAll();
        }),
      ],
    );
  }

  Widget _buildSlider(String label, double value, double min, double max, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(width: 70, child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12))),
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              activeTrackColor: AppColors.primary,
              inactiveTrackColor: Colors.white24,
              thumbColor: AppColors.primary,
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(value: value, min: min, max: max, onChanged: onChanged),
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            '${(value * 100).round()}',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  Widget _buildFiltersPanel() {
    final filters = [
      ('None', Icons.filter_none_rounded),
      ('B&W', Icons.filter_b_and_w_rounded),
      ('Sepia', Icons.filter_vintage_rounded),
      ('Invert', Icons.invert_colors_rounded),
      ('Vivid', Icons.wb_sunny_rounded),
      ('Moody', Icons.nights_stay_rounded),
    ];

    return ListView.builder(
      scrollDirection: Axis.horizontal,
      itemCount: filters.length,
      itemBuilder: (context, index) {
        final (name, icon) = filters[index];
        final selected = _selectedFilter == index;
        return GestureDetector(
          onTap: () {
            _saveState();
            setState(() => _selectedFilter = index);
            _applyAll();
          },
          child: Container(
            width: 70,
            margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? AppColors.primary : Colors.white24,
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: selected ? AppColors.primary : Colors.white54, size: 24),
                const SizedBox(height: 4),
                Text(name, style: TextStyle(
                  color: selected ? AppColors.primary : Colors.white54,
                  fontSize: 11,
                )),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTransformPanel() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildTransformButton(Icons.rotate_left_rounded, 'Rotate L', () {
          _saveState();
          _rotation = (_rotation - 90) % 360;
          if (_rotation < 0) _rotation += 360;
          _applyAll();
        }),
        _buildTransformButton(Icons.rotate_right_rounded, 'Rotate R', () {
          _saveState();
          _rotation = (_rotation + 90) % 360;
          _applyAll();
        }),
        _buildTransformButton(Icons.flip_rounded, 'Flip H', () {
          _saveState();
          _flipH = !_flipH;
          _applyAll();
        }),
        _buildTransformButton(Icons.flip_rounded, 'Flip V', () {
          _saveState();
          _flipV = !_flipV;
          _applyAll();
        }),
      ],
    );
  }

  Widget _buildTransformButton(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white70, size: 28),
            const SizedBox(height: 4),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawPanel() {
    return Row(
      children: [
        const Text('Color: ', style: TextStyle(color: Colors.white70, fontSize: 12)),
        for (final c in [Colors.red, Colors.blue, Colors.green, Colors.yellow, Colors.white, Colors.black])
          GestureDetector(
            onTap: () => setState(() => _drawColor = c),
            child: Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _drawColor == c ? AppColors.primary : Colors.white24,
                  width: _drawColor == c ? 3 : 1,
                ),
              ),
            ),
          ),
        const SizedBox(width: 16),
        const Text('Size: ', style: TextStyle(color: Colors.white70, fontSize: 12)),
        Expanded(
          child: Slider(
            value: _drawWidth,
            min: 1,
            max: 20,
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => _drawWidth = v),
          ),
        ),
      ],
    );
  }

  Widget _buildTextPanel() {
    return Center(
      child: ElevatedButton.icon(
        onPressed: _addTextOverlay,
        icon: const Icon(Icons.text_fields_rounded),
        label: const Text('Add Text'),
      ),
    );
  }

  void _addTextOverlay() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Text'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Enter text'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                setState(() {
                  _textOverlays.add(_TextOverlay(
                    text: controller.text,
                    position: const Offset(50, 50),
                    color: Colors.white,
                    fontSize: 24,
                  ));
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }
}

class _EditorState {
  final double brightness;
  final double contrast;
  final double saturation;
  final int rotation;
  final bool flipH;
  final bool flipV;
  final int selectedFilter;

  _EditorState({
    required this.brightness,
    required this.contrast,
    required this.saturation,
    required this.rotation,
    required this.flipH,
    required this.flipV,
    required this.selectedFilter,
  });
}

class _DrawStroke {
  final List<Offset> points;
  final Color color;
  final double width;

  _DrawStroke({required this.points, required this.color, required this.width});
}

class _TextOverlay {
  final String text;
  final Offset position;
  final Color color;
  final double fontSize;

  _TextOverlay({
    required this.text,
    required this.position,
    required this.color,
    required this.fontSize,
  });
}
