import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../services/godot_bridge_service.dart';

class Jungle3dView extends StatefulWidget {
  final String adventureId;
  final void Function(Map<String, dynamic> event) onEvent;

  const Jungle3dView({
    super.key,
    this.adventureId = 'jungle_mystery_01',
    required this.onEvent,
  });

  @override
  State<Jungle3dView> createState() => _Jungle3dViewState();
}

class _Jungle3dViewState extends State<Jungle3dView> {
  late final WebViewController _controller;
  StreamSubscription<Map<String, dynamic>>? _actionSub;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0A1F14))
      ..addJavaScriptChannel(
        'Puruva3DBridge',
        onMessageReceived: (JavaScriptMessage msg) {
          try {
            final decoded = jsonDecode(msg.message);
            if (decoded is Map<String, dynamic>) {
              widget.onEvent(decoded);
            } else if (decoded is Map) {
              widget.onEvent(Map<String, dynamic>.from(decoded));
            }
          } catch (e) {
            debugPrint('[Jungle3dView] Mobile bridge parse error: $e');
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loaded = true);
            _controller.runJavaScript(
              'window.handleFlutterAction && window.handleFlutterAction(${jsonEncode({'type': 'set_world', 'adventure_id': widget.adventureId})});',
            );
          },
        ),
      )
      ..loadFlutterAsset('assets/jungle_3d/index.html');

    _actionSub = GodotBridgeService.instance.incomingActions.listen((action) {
      if (!_loaded) return;
      final payload = jsonEncode(action);
      _controller.runJavaScript(
        'window.handleFlutterAction && window.handleFlutterAction($payload);',
      );
    });
  }

  @override
  void dispose() {
    _actionSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        WebViewWidget(controller: _controller),
        if (!_loaded)
          const Center(
            child: CircularProgressIndicator(color: Color(0xFF4ADE80)),
          ),
      ],
    );
  }
}
