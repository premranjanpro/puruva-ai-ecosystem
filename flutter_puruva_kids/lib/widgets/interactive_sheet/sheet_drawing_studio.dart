part of '../dynamic_interactive_bottom_sheet.dart';

extension _SheetDrawingStudioExt on _DynamicInteractiveBottomSheetState {
  Widget _buildDrawingStudioView() {
    final sketchId = widget.sheetData['sketch_id']?.toString() ?? 'draw_house';
    final initialMode = widget.sheetData['mode']?.toString() ?? 'tap_fill';
    final regions = (widget.sheetData['regions'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        [];
    final rawUid = widget.sheetData['user_id']?.toString() ?? '';
    final userId = rawUid.isNotEmpty
        ? rawUid
        : (ApiClient.user?['id']?.toString() ?? 'guest_kid');
    final callId = widget.sheetData['call_id']?.toString() ?? '';
    final topic = widget.sheetData['topic']?.toString() ?? 'house';
    final sketchTitle = widget.sheetData['title']?.toString() ?? topic;

    return DrawingStudioWidget(
      key: ValueKey('draw_studio_${sketchId}_$initialMode'),
      sketchId: sketchId,
      sketchTitle: sketchTitle,
      topic: topic,
      initialMode: initialMode,
      regions: regions,
      userId: userId,
      callId: callId,
      onStepAction: (mode, regionId, colorHex, completedAll, statusMsg) {
        _triggerSfx(completedAll ? 'celebration_fanfare' : 'match_chime');
        widget.onOptionSelected?.call(
          'draw_act|$mode|$sketchId|$regionId|$colorHex|$completedAll',
          statusMsg,
        );
      },
      onModeSwitchRequest: (modeAction) {
        widget.onOptionSelected?.call(modeAction, modeAction);
      },
    );
  }
}

class DrawingStudioWidget extends StatefulWidget {
  final String sketchId;
  final String sketchTitle;
  final String topic;
  final String initialMode;
  final List<Map<String, dynamic>> regions;
  final String userId;
  final String callId;
  final void Function(String mode, String regionId, String colorHex, bool completedAll, String msg)? onStepAction;
  final void Function(String actionId)? onModeSwitchRequest;

  const DrawingStudioWidget({
    super.key,
    required this.sketchId,
    this.sketchTitle = '',
    required this.topic,
    required this.initialMode,
    required this.regions,
    required this.userId,
    this.callId = '',
    this.onStepAction,
    this.onModeSwitchRequest,
  });

  @override
  State<DrawingStudioWidget> createState() => _DrawingStudioWidgetState();
}

class _DrawingStudioWidgetState extends State<DrawingStudioWidget> {
  late String _mode;
  final Map<String, Color> _filledRegions = {};
  final List<_BrushPoint?> _brushStrokes = [];
  int _activeStepIdx = 0;
  Color _selectedColor = const Color(0xffef4444);
  double _brushWidth = 8.0;
  bool _darkPaper = false;
  int _earnedStars = 0;
  String _feedbackBanner = '';
  bool _submitted = false;
  final Map<String, int> _regionBrushHits = {};
  final GlobalKey _canvasBoundaryKey = GlobalKey();

  static const List<Color> _palette = [
    Color(0xffef4444), // Red
    Color(0xff3b82f6), // Blue
    Color(0xff10b981), // Green
    Color(0xfff59e0b), // Yellow
    Color(0xff8b5cf6), // Purple
    Color(0xffec4899), // Pink
    Color(0xff92400e), // Brown
    Color(0xff38bdf8), // Sky Blue
    Color(0xff111827), // Black
    Color(0xffffffff), // Eraser/White
  ];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    if (widget.regions.isNotEmpty) {
      final firstHex = widget.regions[0]['target_color']?.toString() ?? '#EF4444';
      _selectedColor = _parseHex(firstHex);
      _feedbackBanner = widget.regions[0]['ai_prompt']?.toString() ?? 'Chalo rang bharo!';
    } else {
      _mode = 'blank_free_draw';
      _feedbackBanner = 'Apni pasand ka sundar chitra banao!';
    }
  }

  Color _parseHex(String raw) {
    final clean = raw.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final v = int.tryParse('FF$clean', radix: 16);
      if (v != null) return Color(v);
    }
    return const Color(0xffef4444);
  }

  String _toHex(Color c) {
    final argb = c.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Path _buildRegionPath(Map<String, dynamic> reg, Size canvasSize) {
    final scaleX = canvasSize.width / 300.0;
    final scaleY = canvasSize.height / 300.0;
    final shape = (reg['shape_type'] ?? 'rect').toString();
    dynamic geom = reg['geometry'] ?? reg['geometry_json'];
    if (geom is String) {
      try {
        geom = jsonDecode(geom);
      } catch (_) {
        geom = {};
      }
    }
    final g = geom is Map ? Map<String, dynamic>.from(geom) : <String, dynamic>{};
    final path = Path();

    if (shape == 'rect') {
      final x = ((g['x'] as num?)?.toDouble() ?? 60) * scaleX;
      final y = ((g['y'] as num?)?.toDouble() ?? 60) * scaleY;
      final w = ((g['w'] as num?)?.toDouble() ?? 100) * scaleX;
      final h = ((g['h'] as num?)?.toDouble() ?? 80) * scaleY;
      path.addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(8)));
    } else if (shape == 'circle') {
      final cx = ((g['cx'] as num?)?.toDouble() ?? 150) * scaleX;
      final cy = ((g['cy'] as num?)?.toDouble() ?? 150) * scaleY;
      final r = ((g['r'] as num?)?.toDouble() ?? 45) * math.min(scaleX, scaleY);
      path.addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
    } else if (shape == 'ellipse') {
      final cx = ((g['cx'] as num?)?.toDouble() ?? 150) * scaleX;
      final cy = ((g['cy'] as num?)?.toDouble() ?? 150) * scaleY;
      final rx = ((g['rx'] as num?)?.toDouble() ?? 45) * scaleX;
      final ry = ((g['ry'] as num?)?.toDouble() ?? 28) * scaleY;
      path.addOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2));
    } else if (shape == 'polygon' && g['points'] is List) {
      final pts = (g['points'] as List)
          .whereType<List>()
          .where((p) => p.length >= 2)
          .map((p) => Offset(((p[0] as num).toDouble()) * scaleX, ((p[1] as num).toDouble()) * scaleY))
          .toList();
      if (pts.isNotEmpty) {
        path.moveTo(pts.first.dx, pts.first.dy);
        for (int i = 1; i < pts.length; i++) {
          path.lineTo(pts[i].dx, pts[i].dy);
        }
        path.close();
      }
    }
    return path;
  }

  void _handleCanvasTap(Offset pos, Size canvasSize) {
    if (_mode != 'tap_fill' && _mode != 'step_by_step_mixed') return;
    // Hit test in reverse z-order so inner details (window/door) match before walls
    for (int i = widget.regions.length - 1; i >= 0; i--) {
      final reg = widget.regions[i];
      final path = _buildRegionPath(reg, canvasSize);
      if (path.contains(pos)) {
        final regId = reg['region_id']?.toString() ?? 'part';
        final labelEn = reg['label_en']?.toString() ?? regId;
        final colorHex = _toHex(_selectedColor);
        HapticFeedback.mediumImpact();

        final activeReg = _activeStepIdx < widget.regions.length ? widget.regions[_activeStepIdx] : null;
        final isTargetPart = activeReg == null || activeReg['region_id']?.toString() == regId;

        setState(() {
          _filledRegions[regId] = _selectedColor;
          if (isTargetPart) {
            _earnedStars += 1;
            if (_activeStepIdx + 1 < widget.regions.length) {
              _activeStepIdx += 1;
              final nxt = widget.regions[_activeStepIdx];
              _feedbackBanner = '⭐ Shabash! $labelEn fill ho gaya! ${nxt['ai_prompt'] ?? ''}';
            } else {
              _feedbackBanner = '🎉 Wah Artist! Saare parts complete ho gaye! (+$_earnedStars ⭐)';
              _submitDirectReward(completedAll: true);
            }
          } else {
            _feedbackBanner = '🎨 Badhiya! $labelEn rang diya! Ab "${activeReg['label_en']}" try karo!';
          }
        });

        final doneAll = _filledRegions.length >= widget.regions.length;
        widget.onStepAction?.call(_mode, regId, colorHex, doneAll, 'Filled $labelEn with $colorHex');
        return;
      }
    }
  }

  void _handleBrushMove(Offset pos, Size canvasSize) {
    setState(() {
      _brushStrokes.add(_BrushPoint(pos, _selectedColor, _brushWidth));
    });

    if ((_mode == 'brush_trace' || _mode == 'step_by_step_mixed') && _activeStepIdx < widget.regions.length) {
      final targetReg = widget.regions[_activeStepIdx];
      final regId = targetReg['region_id']?.toString() ?? '';
      final path = _buildRegionPath(targetReg, canvasSize);
      if (path.contains(pos)) {
        final count = (_regionBrushHits[regId] ?? 0) + 1;
        _regionBrushHits[regId] = count;
        if (count == 18 && !_filledRegions.containsKey(regId)) {
          HapticFeedback.heavyImpact();
          setState(() {
            _filledRegions[regId] = _selectedColor.withValues(alpha: 0.72);
            _earnedStars += 1;
            if (_activeStepIdx + 1 < widget.regions.length) {
              _activeStepIdx += 1;
              final nxt = widget.regions[_activeStepIdx];
              _feedbackBanner = '🖌️ Wah! ${targetReg['label_en']} neatly paint kiya! ${nxt['ai_prompt'] ?? ''}';
            } else {
              _feedbackBanner = '🏆 Super Brush Master! Poore sketch mein jaan daal di!';
              _submitDirectReward(completedAll: true);
            }
          });
          widget.onStepAction?.call(
            _mode,
            regId,
            _toHex(_selectedColor),
            _filledRegions.length >= widget.regions.length,
            'Brushed ${targetReg['label_en']}',
          );
        }
      }
    }
  }

  Future<String?> _captureSnapshotBase64() async {
    try {
      final ctx = _canvasBoundaryKey.currentContext;
      final boundary = ctx?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return null;
      return base64Encode(byteData.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  Future<void> _submitDirectReward({bool completedAll = false}) async {
    if (_submitted) return;
    _submitted = true;
    try {
      final snapshotB64 = await _captureSnapshotBase64();
      final uri = Uri.parse('${ApiClient.baseUrl}/api/kids/drawing/submit');
      await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userId': widget.userId,
          'callId': widget.callId,
          'sketchItemId': widget.modeIsBlank ? null : widget.sketchId,
          'sketchTitle': widget.sketchTitle.isNotEmpty ? widget.sketchTitle : widget.topic,
          'mode': _mode,
          'source': widget.callId.isNotEmpty ? 'voice' : 'chat',
          'stepsCompleted': math.max(1, _filledRegions.length),
          'totalSteps': math.max(1, widget.regions.length),
          'starsEarned': math.max(2, _earnedStars + (completedAll ? 2 : 1)),
          'snapshotBase64': snapshotB64,
          'aiFeedback': _feedbackBanner,
        }),
      );
    } catch (_) {}
  }

  bool get _hasTarget => widget.regions.isNotEmpty && _activeStepIdx < widget.regions.length && _mode != 'blank_free_draw';

  @override
  Widget build(BuildContext context) {
    final targetReg = _hasTarget ? widget.regions[_activeStepIdx] : null;
    final targetColor = targetReg != null ? _parseHex(targetReg['target_color']?.toString() ?? '#EF4444') : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 4-Mode Switcher Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _modeChip('tap_fill', '🪣 Color Fill'),
              const SizedBox(width: 6),
              _modeChip('brush_trace', '🖌️ Brush Paint'),
              const SizedBox(width: 6),
              _modeChip('step_by_step_mixed', '✨ AI Mix'),
              const SizedBox(width: 6),
              _modeChip('blank_free_draw', '📝 Blank Draw'),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // AI Mission Instruction Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xff1e1b4b), Color(0xff312e81)]),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0x66818cf8)),
          ),
          child: Row(
            children: [
              if (targetColor != null) ...[
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(color: targetColor, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  _feedbackBanner,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: const Color(0x33fbbf24), borderRadius: BorderRadius.circular(99)),
                child: Text('⭐ $_earnedStars', style: const TextStyle(color: Color(0xfffde68a), fontSize: 11.5, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Interactive Sketch / Canvas Board
        LayoutBuilder(
          builder: (ctx, box) {
            final side = math.min(box.maxWidth, 270.0);
            final canvasSize = Size(box.maxWidth, side);
            return Container(
              height: side,
              decoration: BoxDecoration(
                color: _darkPaper ? const Color(0xff0b1120) : const Color(0xfffffdf7),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0x558b5cf6), width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: RepaintBoundary(
                  key: _canvasBoundaryKey,
                  child: GestureDetector(
                    onTapUp: (d) => _handleCanvasTap(d.localPosition, canvasSize),
                    onPanUpdate: (d) {
                      if (_mode != 'tap_fill') {
                        _handleBrushMove(d.localPosition, canvasSize);
                      }
                    },
                    onPanEnd: (_) {
                      if (_mode != 'tap_fill') {
                        setState(() => _brushStrokes.add(null));
                      }
                    },
                    child: CustomPaint(
                      size: canvasSize,
                      painter: _DrawingStudioPainter(
                        mode: _mode,
                        regions: widget.regions,
                        filledRegions: _filledRegions,
                        highlightRegionId: targetReg?['region_id']?.toString(),
                        strokes: _brushStrokes,
                        darkPaper: _darkPaper,
                        buildPathFn: _buildRegionPath,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),

        // Color Palette Row
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _palette.map((c) {
              final sel = _selectedColor.toARGB32() == c.toARGB32();
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedColor = c);
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(color: sel ? const Color(0xfffbbf24) : Colors.white24, width: sel ? 3 : 1.2),
                    boxShadow: sel ? [BoxShadow(color: c.withValues(alpha: 0.65), blurRadius: 8)] : null,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),

        // Bottom Studio Controls (Paper toggle, Clear, Save/Check Rewards)
        Row(
          children: [
            TextButton.icon(
              onPressed: () => setState(() => _darkPaper = !_darkPaper),
              icon: Icon(_darkPaper ? Icons.light_mode : Icons.dark_mode, size: 15, color: Colors.white70),
              label: Text(_darkPaper ? 'Light' : 'Night', style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _filledRegions.clear();
                  _brushStrokes.clear();
                  _regionBrushHits.clear();
                  _activeStepIdx = 0;
                  _submitted = false;
                });
              },
              icon: const Icon(Icons.refresh, size: 15, color: Color(0xfff87171)),
              label: const Text('Clear', style: TextStyle(color: Color(0xfff87171), fontSize: 12)),
            ),
            const Spacer(),
            ElevatedButton.icon(
              onPressed: () async {
                await _submitDirectReward(completedAll: true);
                widget.onStepAction?.call(_mode, 'all_done', _toHex(_selectedColor), true, 'Drawing Completed!');
                if (mounted) {
                  setState(() => _feedbackBanner = '🏆 Saved to My Art Gallery! +${math.max(2, _earnedStars)} Stars ⭐');
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff10b981),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              ),
              icon: const Icon(Icons.check_circle_outline, size: 16),
              label: const Text('Done & Rewards ⭐', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _modeChip(String modeId, String label) {
    final active = _mode == modeId;
    return InkWell(
      onTap: () {
        setState(() {
          _mode = modeId;
          _submitted = false;
          if (modeId == 'blank_free_draw') {
            _feedbackBanner = 'Blank Canvas! Brushes aur Colors se kuch bhi draw karo!';
          } else if (widget.regions.isNotEmpty) {
            final idx = _activeStepIdx.clamp(0, widget.regions.length - 1);
            _feedbackBanner = widget.regions[idx]['ai_prompt']?.toString() ?? 'Select color aur part fill/paint karo!';
          }
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xffec4899) : const Color(0xff1e293b),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? const Color(0xfff472b6) : Colors.white12),
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

extension on DrawingStudioWidget {
  bool get modeIsBlank => initialMode == 'blank_free_draw' && regions.isEmpty;
}

class _BrushPoint {
  final Offset offset;
  final Color color;
  final double width;
  _BrushPoint(this.offset, this.color, this.width);
}

class _DrawingStudioPainter extends CustomPainter {
  final String mode;
  final List<Map<String, dynamic>> regions;
  final Map<String, Color> filledRegions;
  final String? highlightRegionId;
  final List<_BrushPoint?> strokes;
  final bool darkPaper;
  final Path Function(Map<String, dynamic>, Size) buildPathFn;

  _DrawingStudioPainter({
    required this.mode,
    required this.regions,
    required this.filledRegions,
    required this.highlightRegionId,
    required this.strokes,
    required this.darkPaper,
    required this.buildPathFn,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (mode != 'blank_free_draw') {
      for (final reg in regions) {
        final regId = reg['region_id']?.toString() ?? '';
        final path = buildPathFn(reg, size);
        final fillCol = filledRegions[regId];
        if (fillCol != null) {
          canvas.drawPath(path, Paint()..color = fillCol..style = PaintingStyle.fill);
        } else if (highlightRegionId == regId) {
          canvas.drawPath(
            path,
            Paint()
              ..color = const Color(0x288b5cf6)
              ..style = PaintingStyle.fill,
          );
        }

        final isTarget = highlightRegionId == regId && fillCol == null;
        canvas.drawPath(
          path,
          Paint()
            ..color = isTarget ? const Color(0xff7c3aed) : (darkPaper ? Colors.white70 : const Color(0xff0f172a))
            ..style = PaintingStyle.stroke
            ..strokeWidth = isTarget ? 3.5 : 2.2,
        );
      }
    }

    // Child's Finger Brush Strokes
    for (int i = 0; i < strokes.length - 1; i++) {
      final p1 = strokes[i];
      final p2 = strokes[i + 1];
      if (p1 != null && p2 != null) {
        canvas.drawLine(
          p1.offset,
          p2.offset,
          Paint()
            ..color = p1.color
            ..strokeWidth = p1.width
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DrawingStudioPainter oldDelegate) => true;
}
