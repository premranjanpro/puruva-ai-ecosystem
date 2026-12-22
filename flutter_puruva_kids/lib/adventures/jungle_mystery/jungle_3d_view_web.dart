// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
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
  static int _viewCounter = 0;
  late final String _viewType;
  html.IFrameElement? _iframe;
  StreamSubscription<html.MessageEvent>? _msgSub;
  StreamSubscription<Map<String, dynamic>>? _actionSub;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _viewType = 'puruva-jungle-3d-${++_viewCounter}';

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..src = 'jungle_3d/index.html?world=${Uri.encodeComponent(widget.adventureId)}'
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allow = 'autoplay';
      iframe.onLoad.listen((_) {
        if (mounted) setState(() => _loaded = true);
      });
      _iframe = iframe;
      return iframe;
    });

    _msgSub = html.window.onMessage.listen((html.MessageEvent event) {
      final data = event.data;
      if (data is Map && data['source'] == 'puruva_3d') {
        final payload = data['payload'];
        if (payload is Map) {
          widget.onEvent(Map<String, dynamic>.from(payload));
        }
      }
    });

    _actionSub = GodotBridgeService.instance.incomingActions.listen((action) {
      _iframe?.contentWindow?.postMessage(
        {'source': 'flutter_to_3d', 'action': action},
        '*',
      );
    });
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _actionSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        HtmlElementView(viewType: _viewType),
        if (!_loaded)
          const Center(
            child: CircularProgressIndicator(color: Color(0xFF4ADE80)),
          ),
      ],
    );
  }
}
