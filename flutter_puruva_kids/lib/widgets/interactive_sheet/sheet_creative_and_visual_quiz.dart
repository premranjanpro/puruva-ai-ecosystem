part of '../dynamic_interactive_bottom_sheet.dart';

extension _SheetCreativeAndVisualQuizExt on _DynamicInteractiveBottomSheetState {
  Widget _buildCapturePhotoView() {
    final pData = widget.sheetData['capture_photo'] as Map<String, dynamic>?;
    final relation = pData?['relation']?.toString() ?? 'Family Member';
    final name = pData?['name']?.toString() ?? '';
    final prompt = pData?['prompt']?.toString() ?? 'Smile! Photo click ho rahi hai!';

    return Column(
      children: [
        // Camera Viewfinder Frame with corner brackets
        Container(
          height: 200,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xff090714),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xffec4899).withOpacity(0.6), width: 2),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Reticle icon
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white10,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white24, width: 2),
                    ),
                    child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 40),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    prompt,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  if (name.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '$name ($relation)',
                      style: const TextStyle(color: Color(0xffec4899), fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Shutter Button
        GestureDetector(
          onTap: () {
            HapticFeedback.heavyImpact();
            _triggerSfx('match_chime');
            widget.onOptionSelected?.call('photo_captured_${relation}_$name', 'Photo Clicked!');
          },
          child: Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xffec4899), Color(0xfff43f5e)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xffec4899).withOpacity(0.5),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: const Icon(Icons.camera, color: Colors.white, size: 34),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Tap Shutter to Capture 📸',
          style: TextStyle(color: Colors.white60, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  // 7. Golden Framed Family Photo Memory View
  Widget _buildFamilyPhotoView() {
    final fData = widget.sheetData['family_photo'] as Map<String, dynamic>?;
    final relation = fData?['relation']?.toString() ?? 'Family';
    final name = fData?['name']?.toString() ?? '';
    final imgUrl = fData?['image_url']?.toString() ?? '';
    final quote = fData?['quote']?.toString() ?? 'Pyari memories 💖';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Golden Framed Photo Container
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xffd97706), Color(0xfffbbf24)],
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(color: Color(0x55d97706), blurRadius: 14, offset: Offset(0, 4)),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: imgUrl.isNotEmpty
                ? Image.network(
                    imgUrl,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 180,
                      color: const Color(0xff2a1b40),
                      alignment: Alignment.center,
                      child: const Icon(Icons.family_restroom_rounded, color: Colors.white54, size: 52),
                    ),
                  )
                : Container(
                    height: 180,
                    color: const Color(0xff2a1b40),
                    alignment: Alignment.center,
                    child: const Icon(Icons.family_restroom_rounded, color: Colors.white54, size: 52),
                  ),
          ),
        ),
        const SizedBox(height: 14),

        // Caption & Relationship Tag
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xffec4899).withOpacity(0.25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                relation.toUpperCase(),
                style: const TextStyle(color: Color(0xfff472b6), fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              name,
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Warm Quote
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xff1c1433),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white10),
          ),
          child: Text(
            quote,
            style: const TextStyle(color: Color(0xfffef08a), fontSize: 13, fontWeight: FontWeight.w500, fontStyle: FontStyle.italic),
          ),
        ),
        const SizedBox(height: 14),

        // Sweet Interaction Action
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              _triggerSfx('celebration_fanfare');
              widget.onOptionSelected?.call('family_cherish', 'Pyari Yaad 💖');
            },
            icon: const Text('💖', style: TextStyle(fontSize: 16)),
            label: const Text('I Love My Family! 🌟', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xffec4899),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 🎨 Kids Interactive Painting & Drawing Canvas
  // ===========================================================================
  Widget _buildPaintingCanvasView() {
    final topic = widget.sheetData['topic']?.toString() ?? 'house';
    final outline = widget.sheetData['outline_guide']?.toString() ?? topic;
    final targetText = widget.sheetData['target_text']?.toString() ?? '';

    final availableColors = [
      const Color(0xffef4444), // Red
      const Color(0xff3b82f6), // Blue
      const Color(0xff10b981), // Green
      const Color(0xfff59e0b), // Yellow
      const Color(0xff8b5cf6), // Purple
      const Color(0xffec4899), // Pink
      const Color(0xff111827), // Black
      const Color(0xffffffff), // White / Eraser
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Canvas Toolbar (Clear button only, title is already in parent header)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xffef4444),
              backgroundColor: const Color(0xffef4444).withOpacity(0.12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            ),
            icon: const Icon(Icons.delete_outline, size: 16),
            label: const Text('Clear Canvas / मिटाओ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            onPressed: () {
              HapticFeedback.lightImpact();
              _applyState(() {
                _paintPoints.clear();
                _paintColors.clear();
                _paintWidths.clear();
                _isPaintingSubmitted = false;
              });
            },
          ),
        ),
        const SizedBox(height: 8),

        // Drawing Canvas Surface
        Container(
          height: 260,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xff0d1322),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: _isPaintingSubmitted ? const Color(0xff10b981) : const Color(0x336366f1),
              width: _isPaintingSubmitted ? 2.0 : 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: GestureDetector(
              onPanStart: (details) {
                if (_isPaintingSubmitted) return;
                _applyState(() {
                  _paintPoints.add(details.localPosition);
                  _paintColors.add(_currentPaintColor);
                  _paintWidths.add(_currentStrokeWidth);
                });
              },
              onPanUpdate: (details) {
                if (_isPaintingSubmitted) return;
                _applyState(() {
                  _paintPoints.add(details.localPosition);
                  _paintColors.add(_currentPaintColor);
                  _paintWidths.add(_currentStrokeWidth);
                });
              },
              onPanEnd: (details) {
                if (_isPaintingSubmitted) return;
                _applyState(() {
                  _paintPoints.add(null);
                  _paintColors.add(_currentPaintColor);
                  _paintWidths.add(_currentStrokeWidth);
                });
              },
              child: CustomPaint(
                painter: _KidsDrawingPainter(
                  points: _paintPoints,
                  colors: _paintColors,
                  strokeWidths: _paintWidths,
                  outlineGuide: outline,
                  targetText: targetText,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Palette & Brush Controls
        Row(
          children: [
            // Color Circles
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: availableColors.map((col) {
                    final isSelected = _currentPaintColor == col;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _applyState(() => _currentPaintColor = col);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: col,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected ? Colors.white : Colors.white24,
                            width: isSelected ? 2.5 : 1.0,
                          ),
                          boxShadow: isSelected
                              ? [BoxShadow(color: col.withOpacity(0.6), blurRadius: 8, spreadRadius: 1)]
                              : null,
                        ),
                        child: col == const Color(0xffffffff)
                            ? const Center(child: Text('✏️', style: TextStyle(fontSize: 12)))
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            // Stroke Width Dots
            Row(
              children: [2.0, 4.0, 8.0].map((w) {
                final isSelected = _currentStrokeWidth == w;
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _applyState(() => _currentStrokeWidth = w);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(left: 6),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xff6366f1) : const Color(0xff1f293d),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: w + 2,
                        height: w + 2,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Done & Submit Button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.mediumImpact();
              _triggerSfx('celebration_fanfare');
              _applyState(() => _isPaintingSubmitted = true);
              widget.onOptionSelected?.call(
                'action_drawing_completed',
                'Drawing Ho Gayi! ($topic)',
              );
            },
            icon: Text(_isPaintingSubmitted ? '⭐' : '🌟', style: const TextStyle(fontSize: 18)),
            label: Text(
              _isPaintingSubmitted ? 'Puruva AI Ko Dikhaya! ⭐ (Check Kiya)' : 'Drawing Ho Gayi! (Check Karo) 🎨',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _isPaintingSubmitted ? const Color(0xff10b981) : const Color(0xff6366f1),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(vertical: 13),
              elevation: 4,
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 🔍 Visual Image & Bilingual Vocabulary Quiz
  // ===========================================================================
  Widget _buildVisualImageQuizView() {
    final imgUrl = _resolveSheetImgUrl(widget.sheetData['image_url']?.toString() ?? '');
    final options = (widget.sheetData['options'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final optionImages = (widget.sheetData['option_images'] as List?)?.map((e) => _resolveSheetImgUrl(e.toString())).toList() ?? [];
    final hasOptionImages = optionImages.any((u) => u.trim().isNotEmpty);
    final correctAns = widget.sheetData['correct_answer']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Full Image Card (shown only for single-image quiz; hidden when 4 distinct option images are shown)
        if (imgUrl.isNotEmpty && !hasOptionImages) ...[
          Container(
            height: widget.isEmbedded ? 120 : 135,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff1e1b4b), Color(0xff0f172a)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white12),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.35), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                imgUrl,
                key: ValueKey(imgUrl),
                fit: BoxFit.contain, // Shows entire image cleanly without cropping or cutting off!
                errorBuilder: (ctx, err, stack) => Container(
                  color: const Color(0xff1e1b4b),
                  child: const Center(child: Text('🖼️', style: TextStyle(fontSize: 42))),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Interactive Options Chips (Compact wrap layout so everything fits on screen without scrolling)
        LayoutBuilder(
          builder: (context, constraints) {
            final double itemWidth = options.length <= 4 && constraints.maxWidth > 220
                ? (constraints.maxWidth - 10) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(options.length, (optIdx) {
                final opt = options[optIdx];
                final optImg = (optIdx < optionImages.length) ? optionImages[optIdx].trim() : '';
                final isSelected = _selectedQuizOption == opt;
                final isCorrect = _isQuizAnswered && opt.toLowerCase() == correctAns.toLowerCase();
                final isWrong = _isQuizAnswered && isSelected && !isCorrect;

                Color borderCol = const Color(0x336366f1);
                Color bgCol = const Color(0xff131828);
                if (isCorrect) {
                  borderCol = const Color(0xff10b981);
                  bgCol = const Color(0x3310b981);
                } else if (isWrong) {
                  borderCol = const Color(0xffef4444);
                  bgCol = const Color(0x33ef4444);
                } else if (isSelected) {
                  borderCol = const Color(0xff6366f1);
                  bgCol = const Color(0x226366f1);
                }

                return SizedBox(
                  width: itemWidth,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      if (_isQuizAnswered) return;
                      HapticFeedback.lightImpact();
                      final correct = opt.toLowerCase() == correctAns.toLowerCase() ||
                          correctAns.toLowerCase().contains(opt.toLowerCase()) ||
                          opt.toLowerCase().contains(correctAns.toLowerCase());

                      _applyState(() {
                        _selectedQuizOption = opt;
                        if (correct) {
                          _isQuizAnswered = true;
                          _inactivityTimer?.cancel();
                          _inactivityTimer?.cancel();
                        } else {
                          _isQuizAnswered = false; // Allow child to try another option cleanly without timeout
                          _inactivityTimer?.cancel();
                        }
                      });

                      _triggerSfx(correct ? 'celebration_fanfare' : 'button_click');
                      widget.onOptionSelected?.call(opt, opt);
                    },
                    child: Container(
                      padding: EdgeInsets.all(hasOptionImages ? 6 : 8),
                      decoration: BoxDecoration(
                        color: bgCol,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderCol, width: 1.5),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (hasOptionImages && optImg.isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                optImg,
                                key: ValueKey('vq_${optIdx}_$optImg'),
                                height: 78,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const SizedBox(height: 78, child: Center(child: Text('🖼️'))),
                              ),
                            ),
                            const SizedBox(height: 5),
                          ],
                          Row(
                            children: [
                              Text(
                                isCorrect ? '✅' : (isWrong ? '❌' : '🔘'),
                                style: const TextStyle(fontSize: 13),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  opt,
                                  style: TextStyle(
                                    color: isCorrect ? const Color(0xff34d399) : Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),

        const SizedBox(height: 6),
        // 🔊 Compact Button for younger kids: "Puruva AI se Options Suno"
        Center(
          child: TextButton.icon(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              widget.onOptionSelected?.call('read_options', 'Mujhe options padh kar sunao');
            },
            icon: const Icon(Icons.volume_up_rounded, color: Color(0xffa855f7), size: 18),
            label: const Text(
              '🔊 Puruva AI se Options Suno',
              style: TextStyle(color: Color(0xffc084fc), fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// 🎨 CustomPainter for Child's Finger Drawing Canvas
// =============================================================================
class _KidsDrawingPainter extends CustomPainter {
  final List<Offset?> points;
  final List<Color> colors;
  final List<double> strokeWidths;
  final String outlineGuide;
  final String targetText;

  _KidsDrawingPainter({
    required this.points,
    required this.colors,
    required this.strokeWidths,
    this.outlineGuide = '',
    this.targetText = '',
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Dotted Outline Guides
    if (outlineGuide == 'house') {
      final guidePaint = Paint()
        ..color = Colors.white.withOpacity(0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      final path = Path();
      // Triangle Roof
      path.moveTo(w * 0.2, h * 0.45);
      path.lineTo(w * 0.5, h * 0.15);
      path.lineTo(w * 0.8, h * 0.45);
      // Walls
      path.lineTo(w * 0.8, h * 0.85);
      path.lineTo(w * 0.2, h * 0.85);
      path.close();
      // Door
      path.moveTo(w * 0.42, h * 0.85);
      path.lineTo(w * 0.42, h * 0.60);
      path.lineTo(w * 0.58, h * 0.60);
      path.lineTo(w * 0.58, h * 0.85);
      canvas.drawPath(path, guidePaint);
    } else if (outlineGuide == 'tree') {
      final guidePaint = Paint()
        ..color = Colors.white.withOpacity(0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      // Trunk
      final trunk = Path();
      trunk.moveTo(w * 0.45, h * 0.85);
      trunk.lineTo(w * 0.45, h * 0.50);
      trunk.lineTo(w * 0.55, h * 0.50);
      trunk.lineTo(w * 0.55, h * 0.85);
      trunk.close();
      canvas.drawPath(trunk, guidePaint);
      // Leaves circle
      canvas.drawCircle(Offset(w * 0.5, h * 0.35), w * 0.25, guidePaint);
    }

    // 2. Faint Tracing Text Guide (e.g. 'A', 'क', 'DOG')
    if (targetText.isNotEmpty) {
      final textPainter = TextPainter(
        text: TextSpan(
          text: targetText,
          style: TextStyle(
            fontSize: targetText.length > 2 ? 64 : 110,
            fontWeight: FontWeight.w900,
            color: Colors.white.withOpacity(0.10),
            letterSpacing: 4.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: w);
      textPainter.paint(canvas, Offset((w - textPainter.width) / 2, (h - textPainter.height) / 2));
    }

    // 3. Child's Brush Strokes
    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        final paint = Paint()
          ..color = colors[i]
          ..strokeCap = StrokeCap.round
          ..strokeWidth = strokeWidths[i];
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      } else if (points[i] != null && points[i + 1] == null) {
        final paint = Paint()
          ..color = colors[i]
          ..strokeCap = StrokeCap.round
          ..strokeWidth = strokeWidths[i];
        canvas.drawCircle(points[i]!, strokeWidths[i] / 2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KidsDrawingPainter oldDelegate) => true;
}


