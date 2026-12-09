import 'dart:async';
import 'package:flutter/material.dart';
import '../services/kids_app_control_service.dart';

class KidsOfflineScreen extends StatefulWidget {
  const KidsOfflineScreen({super.key});

  @override
  State<KidsOfflineScreen> createState() => _KidsOfflineScreenState();
}

class _KidsOfflineScreenState extends State<KidsOfflineScreen> {
  Timer? _timer;
  Duration _remaining = Duration.zero;
  bool _autoChecking = false;

  @override
  void initState() {
    super.initState();
    KidsAppControlService.instance.addListener(_onConfigChanged);
    _updateRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _onConfigChanged() {
    if (!mounted) return;
    _updateRemaining();
    setState(() {});
  }

  void _updateRemaining() {
    final until = KidsAppControlService.instance.offlineUntil;
    if (until != null) {
      final diff = until.difference(DateTime.now());
      _remaining = diff.isNegative ? Duration.zero : diff;
    } else {
      _remaining = Duration.zero;
    }
  }

  Future<void> _tick() async {
    final until = KidsAppControlService.instance.offlineUntil;
    if (until == null) return;
    final diff = until.difference(DateTime.now());
    if (diff <= Duration.zero) {
      if (!_autoChecking) {
        _autoChecking = true;
        await KidsAppControlService.instance.fetchAndApply();
        _autoChecking = false;
      }
    } else if (mounted) {
      setState(() => _remaining = diff);
    }
  }

  String _formatCountdown(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  void dispose() {
    _timer?.cancel();
    KidsAppControlService.instance.removeListener(_onConfigChanged);
    KidsAppControlService.instance.markOfflineScreenClosed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = KidsAppControlService.instance;
    final hasTimer = svc.offlineUntil != null && _remaining > Duration.zero;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: const Color(0xff070614),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('🌙', style: TextStyle(fontSize: 72)),
                  const SizedBox(height: 18),
                  Text(
                    svc.offlineTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    svc.offlineMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.5),
                  ),
                  if (hasTimer) ...[
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                      decoration: BoxDecoration(
                        color: const Color(0x2238bdf8),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0x6638bdf8)),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'App will open automatically in',
                            style: TextStyle(color: Color(0xff7dd3fc), fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _formatCountdown(_remaining),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 30),
                  ElevatedButton.icon(
                    onPressed: () => KidsAppControlService.instance.fetchAndApply(),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Check Again'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff7c3aed),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
