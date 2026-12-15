part of '../dynamic_interactive_bottom_sheet.dart';

extension _SheetClockAndCalendarExt on _DynamicInteractiveBottomSheetState {
  Widget _buildWeekdaysCardView() {
    final days = (widget.sheetData['weekdays'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        [
          {'order': 1, 'english': 'Sunday', 'hindi': 'रविवार', 'roman': 'Ravivaar', 'emoji': '☀️', 'spelling': 'S-U-N-D-A-Y', 'tip': 'Hafte ka pehla din — Holiday!'},
          {'order': 2, 'english': 'Monday', 'hindi': 'सोमवार', 'roman': 'Somvaar', 'emoji': '📚', 'spelling': 'M-O-N-D-A-Y', 'tip': 'School week ka pehla working day!'},
          {'order': 3, 'english': 'Tuesday', 'hindi': 'मंगलवार', 'roman': 'Mangalvaar', 'emoji': '🎨', 'spelling': 'T-U-E-S-D-A-Y', 'tip': 'Monday ke baad Tuesday!'},
          {'order': 4, 'english': 'Wednesday', 'hindi': 'बुधवार', 'roman': 'Budhvaar', 'emoji': '🧩', 'spelling': 'W-E-D-N-E-S-D-A-Y', 'tip': 'Week ke bilkul beech wala day!'},
          {'order': 5, 'english': 'Thursday', 'hindi': 'गुरुवार', 'roman': 'Guruvaar', 'emoji': '🌟', 'spelling': 'T-H-U-R-S-D-A-Y', 'tip': 'Friday se ek din pehle!'},
          {'order': 6, 'english': 'Friday', 'hindi': 'शुक्रवार', 'roman': 'Shukravaar', 'emoji': '🎵', 'spelling': 'F-R-I-D-A-Y', 'tip': 'Fri-Yay! Kal se weekend!'},
          {'order': 7, 'english': 'Saturday', 'hindi': 'शनिवार', 'roman': 'Shanivaar', 'emoji': '⚽', 'spelling': 'S-A-T-U-R-D-A-Y', 'tip': '7th day — Khel-kood ka din!'},
        ];
    final idx = ((widget.sheetData['active_index'] as num?)?.toInt() ?? 0).clamp(0, days.length - 1);
    final active = Map<String, dynamic>.from((widget.sheetData['active_item'] as Map?) ?? days[idx]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Grouped 7-Day Strip
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: List.generate(days.length, (i) {
            final d = days[i];
            final selected = i == idx;
            final shortEn = (d['english'] ?? '').toString().padRight(3).substring(0, 3);
            return InkWell(
              onTap: () => widget.onOptionSelected?.call('next_weekday', d['english']?.toString() ?? ''),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xff0284c7) : const Color(0xff1e293b),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: selected ? const Color(0xff38bdf8) : Colors.white12),
                ),
                child: Text(
                  '${d['order']}. $shortEn',
                  style: TextStyle(
                    color: selected ? Colors.white : const Color(0xff94a3b8),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 14),
        // Active Bilingual Day Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff0c4a6e), Color(0xff1e1b4b)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x6638bdf8)),
          ),
          child: Column(
            children: [
              Text(active['emoji']?.toString() ?? '📅', style: const TextStyle(fontSize: 42)),
              const SizedBox(height: 6),
              Text(
                active['english']?.toString() ?? 'Sunday',
                style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0x33fbbf24),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x88fbbf24)),
                ),
                child: Text(
                  '${active['hindi'] ?? ''} (${active['roman'] ?? ''})',
                  style: const TextStyle(color: Color(0xfffde68a), fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              if ((active['spelling'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  active['spelling'].toString(),
                  style: const TextStyle(color: Color(0xff7dd3fc), fontSize: 13, letterSpacing: 1.5, fontWeight: FontWeight.w700),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                active['tip']?.toString() ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xffe2e8f0), fontSize: 13, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonthsCardView() {
    final months = (widget.sheetData['months'] as List?)
            ?.whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList() ??
        [
          {'order': 1, 'english': 'January', 'hindi': 'जनवरी', 'days': '31', 'season': 'Winter ❄️', 'emoji': '❄️', 'tip': 'Saal ka 1st Month!'},
        ];
    final idx = ((widget.sheetData['active_index'] as num?)?.toInt() ?? 0).clamp(0, months.length - 1);
    final active = Map<String, dynamic>.from((widget.sheetData['active_item'] as Map?) ?? months[idx]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Grouped 12 Months Pills
        Wrap(
          spacing: 5,
          runSpacing: 5,
          alignment: WrapAlignment.center,
          children: List.generate(months.length, (i) {
            final m = months[i];
            final selected = i == idx;
            final shortEn = (m['english'] ?? '').toString().padRight(3).substring(0, 3);
            return InkWell(
              onTap: () => widget.onOptionSelected?.call('next_month', m['english']?.toString() ?? ''),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xff059669) : const Color(0xff1e293b),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: selected ? const Color(0xff34d399) : Colors.white12),
                ),
                child: Text(
                  '${m['order']}. $shortEn',
                  style: TextStyle(
                    color: selected ? Colors.white : const Color(0xff94a3b8),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff064e3b), Color(0xff1e1b4b)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x6634d399)),
          ),
          child: Column(
            children: [
              Text(active['emoji']?.toString() ?? '🗓️', style: const TextStyle(fontSize: 40)),
              const SizedBox(height: 6),
              Text(
                '${active['order']}. ${active['english'] ?? 'January'}',
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0x3334d399),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x8834d399)),
                ),
                child: Text(
                  'Hindi: ${active['hindi'] ?? ''}',
                  style: const TextStyle(color: Color(0xffa7f3d0), fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _clockBadge('📆 ${active['days'] ?? '31'} Days', const Color(0xff0284c7)),
                  const SizedBox(width: 8),
                  _clockBadge('${active['season'] ?? 'Season'}', const Color(0xffd97706)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                active['tip']?.toString() ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xffe2e8f0), fontSize: 13, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClockLearningView() {
    final hour = (widget.sheetData['hour'] as num?)?.toInt() ?? 3;
    final minute = (widget.sheetData['minute'] as num?)?.toInt() ?? 0;
    final showSeconds = widget.sheetData['show_seconds'] == true;
    final rule = widget.sheetData['rule']?.toString() ?? 'Chhoti Red suii = Hour, Badi Blue suii = Minute (number × 5)!';
    final stageIdx = (widget.sheetData['stage_index'] as num?)?.toInt() ?? 0;
    final totalStages = (widget.sheetData['total_stages'] as num?)?.toInt() ?? 5;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Stage progression pills (Concept -> Basic -> Medium -> Quarter -> High)
        Wrap(
          spacing: 6,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: List.generate(totalStages, (i) {
            const labels = ['1. Concept', '2. Basic :00', '3. Half :30', '4. Sawa/Paune', '5. High/AM-PM'];
            final active = i == stageIdx;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: active ? const Color(0xff7c3aed) : const Color(0xff1e293b),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: active ? const Color(0xffa78bfa) : Colors.white12),
              ),
              child: Text(
                i < labels.length ? labels[i] : 'Stage ${i + 1}',
                style: TextStyle(color: active ? Colors.white : const Color(0xff94a3b8), fontSize: 10.5, fontWeight: FontWeight.w700),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        InteractiveClockWidget(
          key: ValueKey('learn_${hour}_${minute}_$stageIdx'),
          initialHour: hour,
          initialMinute: minute,
          showSeconds: showSeconds,
          interactive: false,
        ),
        const SizedBox(height: 10),
        // Legend + Rule Box
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xff1e173e),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x55a78bfa)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _clockBadge('🔴 Short = Hour', const Color(0xffdc2626)),
                  _clockBadge('🔵 Long = Min (×5)', const Color(0xff2563eb)),
                  if (showSeconds) _clockBadge('🟠 Thin = Sec', const Color(0xffea580c)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                rule,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xfffef08a), fontSize: 13, fontWeight: FontWeight.w600, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildClockPuzzleView() {
    final initHour = (widget.sheetData['hour'] as num?)?.toInt() ?? 12;
    final initMinute = (widget.sheetData['minute'] as num?)?.toInt() ?? 0;
    final targetLabel = widget.sheetData['target_label']?.toString() ?? '3:00';
    final hint = widget.sheetData['hint']?.toString() ?? 'Hour aur Minute buttons dabakar ghadi set karo!';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xff311042),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x88f472b6)),
          ),
          child: Text(
            '🎯 Target Time: $targetLabel',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
          ),
        ),
        const SizedBox(height: 12),
        InteractiveClockWidget(
          key: ValueKey('puzzle_${targetLabel}_${initHour}_$initMinute'),
          initialHour: initHour,
          initialMinute: initMinute,
          showSeconds: false,
          interactive: true,
          onSubmitTime: (h, m) {
            final label = '$h:${m.toString().padLeft(2, '0')}';
            widget.onOptionSelected?.call('clock_set_${h}_$m', label);
          },
        ),
        const SizedBox(height: 8),
        Text(
          '💡 $hint',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xffcbd5e1), fontSize: 12),
        ),
      ],
    );
  }

  Widget _clockBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

class InteractiveClockWidget extends StatefulWidget {
  final int initialHour;
  final int initialMinute;
  final bool showSeconds;
  final bool interactive;
  final void Function(int hour, int minute)? onSubmitTime;

  const InteractiveClockWidget({
    super.key,
    required this.initialHour,
    required this.initialMinute,
    this.showSeconds = false,
    this.interactive = false,
    this.onSubmitTime,
  });

  @override
  State<InteractiveClockWidget> createState() => _InteractiveClockWidgetState();
}

class _InteractiveClockWidgetState extends State<InteractiveClockWidget> {
  late int _hour;
  late int _minute;
  int _second = 0;
  Timer? _secTimer;

  @override
  void initState() {
    super.initState();
    _hour = (widget.initialHour % 12) == 0 ? 12 : (widget.initialHour % 12);
    _minute = widget.initialMinute.clamp(0, 59);
    if (widget.showSeconds) {
      _secTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _second = (_second + 1) % 60);
        }
      });
    }
  }

  @override
  void dispose() {
    _secTimer?.cancel();
    super.dispose();
  }

  void _stepHour(int delta) {
    setState(() {
      _hour = ((_hour - 1 + delta) % 12 + 12) % 12 + 1;
    });
  }

  void _stepMinute(int delta) {
    setState(() {
      final next = _minute + delta;
      _minute = ((next % 60) + 60) % 60;
    });
  }

  @override
  Widget build(BuildContext context) {
    final digital = '$_hour:${_minute.toString().padLeft(2, '0')}';
    return Column(
      children: [
        Center(
          child: SizedBox(
            width: 196,
            height: 196,
            child: CustomPaint(
              painter: _KidsAnalogClockPainter(
                hour: _hour,
                minute: _minute,
                second: _second,
                showSeconds: widget.showSeconds,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xff0f172a),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x6638bdf8)),
          ),
          child: Text(
            'Digital: $digital',
            style: const TextStyle(color: Color(0xff38bdf8), fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.2),
          ),
        ),
        if (widget.interactive) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _ctrlBtn('-1 Hr', const Color(0xffdc2626), () => _stepHour(-1)),
              _ctrlBtn('+1 Hr', const Color(0xffdc2626), () => _stepHour(1)),
              _ctrlBtn('-5 Min', const Color(0xff2563eb), () => _stepMinute(-5)),
              _ctrlBtn('+5 Min', const Color(0xff2563eb), () => _stepMinute(5)),
              _ctrlBtn('+15 Min', const Color(0xff7c3aed), () => _stepMinute(15)),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => widget.onSubmitTime?.call(_hour, _minute),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff10b981),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: Text('Check Time ($digital) ✅', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            ),
          ),
        ],
      ],
    );
  }

  Widget _ctrlBtn(String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color),
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _KidsAnalogClockPainter extends CustomPainter {
  final int hour;
  final int minute;
  final int second;
  final bool showSeconds;

  _KidsAnalogClockPainter({
    required this.hour,
    required this.minute,
    required this.second,
    required this.showSeconds,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;

    // Dial Face
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xff0f172a));
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xff38bdf8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );

    // 60 minute ticks
    for (int i = 0; i < 60; i++) {
      final isHourMark = i % 5 == 0;
      final angle = (i * 6 - 90) * math.pi / 180;
      final outer = center + Offset(math.cos(angle) * (radius - 6), math.sin(angle) * (radius - 6));
      final inner = center + Offset(math.cos(angle) * (radius - (isHourMark ? 15 : 10)), math.sin(angle) * (radius - (isHourMark ? 15 : 10)));
      canvas.drawLine(
        inner,
        outer,
        Paint()
          ..color = isHourMark ? const Color(0xfffbbf24) : Colors.white24
          ..strokeWidth = isHourMark ? 2.5 : 1.2,
      );
    }

    // 1..12 numbers
    for (int n = 1; n <= 12; n++) {
      final angle = (n * 30 - 90) * math.pi / 180;
      final numOffset = center + Offset(math.cos(angle) * (radius - 26), math.sin(angle) * (radius - 26));
      final tp = TextPainter(
        text: TextSpan(
          text: '$n',
          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, numOffset - Offset(tp.width / 2, tp.height / 2));
    }

    // Hour Hand (Red, short)
    final hourAngle = (((hour % 12) + minute / 60.0) * 30 - 90) * math.pi / 180;
    canvas.drawLine(
      center,
      center + Offset(math.cos(hourAngle) * (radius * 0.48), math.sin(hourAngle) * (radius * 0.48)),
      Paint()
        ..color = const Color(0xffef4444)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round,
    );

    // Minute Hand (Blue, long)
    final minAngle = (minute * 6 - 90) * math.pi / 180;
    canvas.drawLine(
      center,
      center + Offset(math.cos(minAngle) * (radius * 0.72), math.sin(minAngle) * (radius * 0.72)),
      Paint()
        ..color = const Color(0xff38bdf8)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    // Second Hand (Orange, thin)
    if (showSeconds) {
      final secAngle = (second * 6 - 90) * math.pi / 180;
      canvas.drawLine(
        center,
        center + Offset(math.cos(secAngle) * (radius * 0.78), math.sin(secAngle) * (radius * 0.78)),
        Paint()
          ..color = const Color(0xfffb923c)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }

    canvas.drawCircle(center, 6, Paint()..color = const Color(0xfffbbf24));
  }

  @override
  bool shouldRepaint(covariant _KidsAnalogClockPainter oldDelegate) {
    return oldDelegate.hour != hour ||
        oldDelegate.minute != minute ||
        oldDelegate.second != second ||
        oldDelegate.showSeconds != showSeconds;
  }
}
