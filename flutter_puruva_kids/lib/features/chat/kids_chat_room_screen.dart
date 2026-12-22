import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../../services/kids_profile_service.dart';
import '../../services/signalr_service.dart';
import '../../games/all_games_screen.dart';
import '../../screens/all_drawings_screen.dart';
import '../../widgets/dynamic_interactive_bottom_sheet.dart';
import 'fireworks_overlay.dart';
import 'friend_quiz_widgets.dart';
import 'instrument_video_bubbles.dart';
import 'scratch_mystery_box_bubble.dart';

class KidsChatRoomScreen extends StatefulWidget {
  final String apiBaseUrl;
  final String userId;
  final String title;
  final bool isPuruvaAi;
  final String? initialCategory;
  final int focusItemCount;
  final Map<String, dynamic>? initialStudyCard;

  const KidsChatRoomScreen({
    super.key,
    required this.apiBaseUrl,
    required this.userId,
    required this.title,
    this.isPuruvaAi = true,
    this.initialCategory,
    this.focusItemCount = 0,
    this.initialStudyCard,
  });

  @override
  State<KidsChatRoomScreen> createState() => _KidsChatRoomScreenState();
}

class _KidsChatRoomScreenState extends State<KidsChatRoomScreen> with WidgetsBindingObserver {
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final stt.SpeechToText _stt = stt.SpeechToText();
  bool _isListening = false;
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<List<Map<String, dynamic>>> _messages = ValueNotifier([]);
  final ValueNotifier<int> _stars = ValueNotifier(0);
  final ValueNotifier<int?> _fireworkStars = ValueNotifier(null);
  final List<String> _seenItemIds = [];
  int _turnCount = 0;
  int _completedSinceMystery = 0;
  bool _isSpeaking = false;
  bool _voicePaused = false;
  bool _isThinking = false;
  bool _hasMoreHistory = false;
  bool _isLoadingMore = false;
  bool _isSyncing = false;
  String? _nextCursor;
  String? _latestCursor;
  final Set<String> _loadedIds = {};
  final ValueNotifier<int> _timeTick = ValueNotifier(0);
  List<Map<String, String>> _dynamicQuickChips = [];
  StreamSubscription<Map<String, dynamic>>? _timelineSub;
  Timer? _fallbackSyncTimer;
  Timer? _timeTickTimer;

  String get _peerId =>
      widget.isPuruvaAi ? 'puruva_ai' : widget.title.trim().toLowerCase();

  String? _serverLanguageOverride;
  String? _focusedCategory;
  int _focusRemaining = 0;

  String get _activeLanguage {
    if (_serverLanguageOverride != null && _serverLanguageOverride!.isNotEmpty) {
      return _serverLanguageOverride!;
    }
    final lang = KidsProfileService.instance.language.trim().toLowerCase();
    return lang.isNotEmpty ? lang : 'hinglish';
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null && widget.initialCategory!.isNotEmpty) {
      _focusedCategory = widget.initialCategory;
      _focusRemaining = widget.focusItemCount > 0 ? widget.focusItemCount : 10;
    }
    WidgetsBinding.instance.addObserver(this);
    KidsProfileService.instance.load().catchError((_) {});
    _tts.setLanguage('hi-IN').catchError((_) {});
    _scrollCtrl.addListener(_onScrollNearTop);
    _loadHistoryAndStart();
    if (widget.isPuruvaAi) {
      _timelineSub = SignalRService().kidsTimelineStream.listen(_onLiveTimelineEvent);
      _fallbackSyncTimer = Timer.periodic(const Duration(seconds: 6), (_) {
        if (mounted && !SignalRService().isConnected) {
          _syncLatestMessages();
        }
      });
    }
    _timeTickTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) _timeTick.value++;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.isPuruvaAi) {
      _syncLatestMessages();
    }
  }

  void _onScrollNearTop() {
    if (_scrollCtrl.hasClients &&
        _scrollCtrl.position.pixels <= 100 &&
        _hasMoreHistory &&
        !_isLoadingMore) {
      _loadOlderMessages();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timelineSub?.cancel();
    _fallbackSyncTimer?.cancel();
    _timeTickTimer?.cancel();
    _timeTick.dispose();
    _tts.stop();
    _audioPlayer.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _messages.dispose();
    _stars.dispose();
    _fireworkStars.dispose();
    super.dispose();
  }

  int _speechGen = 0;

  Future<void> _speakNeural(String text) async {
    if (_voicePaused) return;
    final clean = text.trim();
    if (clean.isEmpty) return;
    final myGen = ++_speechGen;
    try {
      await _audioPlayer.stop();
      await _tts.stop();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _isSpeaking = true);
    try {
      final res = await http
          .post(
            Uri.parse('${widget.apiBaseUrl}/api/kids/tts'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'text': clean,
              'voice': 'en-IN-NeerjaNeural',
              'rate': '+0%',
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (!mounted || _voicePaused || myGen != _speechGen) return;
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        await _audioPlayer.stop();
        if (!mounted || _voicePaused || myGen != _speechGen) return;
        await _audioPlayer.play(BytesSource(Uint8List.fromList(res.bodyBytes)));
        if (mounted && myGen == _speechGen) setState(() => _isSpeaking = false);
        return;
      }
    } catch (_) {}

    if (!mounted || _voicePaused || myGen != _speechGen) return;
    try {
      await _tts.stop();
      await _tts.speak(clean);
    } catch (_) {}
    if (mounted && myGen == _speechGen) setState(() => _isSpeaking = false);
  }

  Map<String, dynamic> _mapHistoryRow(dynamic e, {bool isLive = false}) {
    final mapped = _mapHistoryRowInner(e, isLive: isLive);
    final rawTs = (e['createdAt'] ?? e['created_at'] ?? '').toString().trim();
    if (rawTs.isNotEmpty) {
      mapped['createdAt'] = rawTs;
    } else if (isLive) {
      mapped['createdAt'] = DateTime.now().toUtc().toIso8601String();
    }
    return mapped;
  }

  Map<String, dynamic> _mapHistoryRowInner(dynamic e, {bool isLive = false}) {
    final mType = (e['msgType'] ?? e['msg_type'] ?? e['type'] ?? 'text').toString();
    final src = (e['source'] ?? 'chat').toString();
    final rawJson = e['metadataJson'] ?? e['payloadJson'] ?? e['payload_json'];
    final starsDelta = (e['starsDelta'] ?? e['stars_delta'] ?? 0) is int
        ? (e['starsDelta'] ?? e['stars_delta'] ?? 0) as int
        : int.tryParse('${e['starsDelta'] ?? e['stars_delta'] ?? 0}') ?? 0;
    final txt = (e['text'] ?? e['content'] ?? '').toString();
    Map<String, dynamic>? parsed;
    if (rawJson != null && rawJson.toString().trim().isNotEmpty) {
      try {
        final dec = jsonDecode(rawJson.toString());
        if (dec is Map) parsed = Map<String, dynamic>.from(dec);
      } catch (_) {}
    }

    if (mType == 'study_card' && parsed != null) {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': (e['sender'] ?? 'ai').toString(),
        'source': src,
        'type': 'study_card',
        'item': parsed,
        'answered': !isLive,
        'sceneIndex': 0,
        'riddleRevealed': !isLive,
      };
    }

    if (mType == 'image' && parsed != null) {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': 'ai',
        'source': src,
        'type': 'image',
        'payload': parsed,
        'text': txt,
      };
    }

    if (mType == 'greeting') {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': 'ai',
        'source': src,
        'type': 'greeting',
        'payload': parsed ?? <String, dynamic>{},
        'text': txt,
      };
    }

    if (mType == 'reward_stars') {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': 'ai',
        'source': src,
        'type': 'reward_stars',
        'payload': parsed ?? <String, dynamic>{'stars': starsDelta},
        'starsDelta': starsDelta,
        'text': txt,
      };
    }

    if (mType == 'mystery_box' && parsed != null && isLive && src == 'admin') {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': 'ai',
        'source': src,
        'type': 'mystery_box',
        'box': (parsed['box'] is Map) ? Map<String, dynamic>.from(parsed['box'] as Map) : parsed,
        'text': txt,
      };
    }

    if (mType == 'drawing_submission' && parsed != null) {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': (e['sender'] ?? 'kid').toString(),
        'source': src,
        'type': 'drawing_submission',
        'payload': parsed,
        'text': (e['text'] ?? '').toString(),
      };
    }

    if (mType == 'story_card' && parsed != null) {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': 'ai',
        'source': src,
        'type': 'story_card',
        'payload': parsed,
        'text': (e['text'] ?? '').toString(),
        'sceneIndex': 0,
      };
    }

    if ((mType == 'interactive_sheet' || mType == 'bottom_sheet' || mType == 'quiz_question') && parsed != null) {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': 'ai',
        'source': src,
        'type': mType,
        'payload': parsed,
        'text': (e['text'] ?? '').toString(),
        'answered': false,
      };
    }

    if (mType == 'mystery_box' && parsed != null) {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': 'ai',
        'source': src,
        'type': 'mystery_box_history',
        'payload': parsed,
        'text': txt,
        'starsDelta': starsDelta,
      };
    }

    if (mType == 'quiz_answer') {
      return {
        'id': (e['id'] ?? '').toString(),
        'sender': 'kid',
        'source': src,
        'type': 'quiz_answer',
        'payload': parsed ?? <String, dynamic>{},
        'text': txt,
      };
    }

    final sender = (e['sender'] ?? (e['role'] == 'user' ? 'kid' : 'ai')).toString();
    final lowTxt = txt.toLowerCase();
    if (sender == 'ai' && (lowTxt.contains(' ya ') || lowTxt.contains(' or ')) && lowTxt.contains('?')) {
      final opts = <Map<String, dynamic>>[];
      if (lowTxt.contains('kahani') || lowTxt.contains('story')) {
        opts.add({'id': 'story', 'label': 'Kahani Sunein', 'emoji': '📖'});
      }
      if (lowTxt.contains('puzzle')) {
        opts.add({'id': 'puzzle', 'label': 'Puzzle Solve', 'emoji': '🧩'});
      }
      if (lowTxt.contains('game') || lowTxt.contains('khel')) {
        opts.add({'id': 'game', 'label': 'Game Khelein', 'emoji': '🎮'});
      }
      if (lowTxt.contains('quiz')) {
        opts.add({'id': 'quiz', 'label': 'Quiz Khelein', 'emoji': '🎯'});
      }
      if (lowTxt.contains('draw') || lowTxt.contains('drawing')) {
        opts.add({'id': 'drawing', 'label': 'Drawing Karein', 'emoji': '🎨'});
      }
      if (opts.length >= 2) {
        return {
          'id': (e['id'] ?? '').toString(),
          'sender': 'ai',
          'source': src,
          'type': 'interactive_sheet',
          'text': txt,
          'answered': false,
          'payload': {
            'type': 'interactive_sheet',
            'component': 'dynamic_choice',
            'sheet_id': 'voice_choice_${(e['id'] ?? '').toString()}',
            'title': 'Aage kya karein? Chuno!',
            'subtitle': txt,
            'input_mode': 'any',
            'options': opts.take(4).toList(),
          },
        };
      }
    }

    return {
      'id': (e['id'] ?? '').toString(),
      'sender': sender,
      'source': src,
      'type': 'text',
      'text': txt,
    };
  }

  void _onLiveTimelineEvent(Map<String, dynamic> e) {
    if (!mounted || !widget.isPuruvaAi) return;
    final rid = (e['id'] ?? '').toString();
    if (rid.isNotEmpty && _loadedIds.contains(rid)) return;

    final sender = (e['sender'] ?? (e['role'] == 'user' ? 'kid' : 'ai')).toString();
    final content = (e['content'] ?? e['text'] ?? '').toString().trim();
    final currentList = _messages.value;
    // Upgrade optimistic local bubble if SignalR echoes back before HTTP POST id settles
    for (int i = currentList.length - 1; i >= 0 && i >= currentList.length - 6; i--) {
      final m = currentList[i];
      final existingText = (m['text'] ?? '').toString().trim();
      final matchesText = existingText == content ||
          content == 'Answered: $existingText' ||
          existingText == 'Answered: $content';
      if ((m['id'] ?? '').toString().isEmpty &&
          m['sender'] == sender &&
          matchesText) {
        if (rid.isNotEmpty) _loadedIds.add(rid);
        final updated = List<Map<String, dynamic>>.from(currentList);
        updated[i] = {...m, 'id': rid};
        _messages.value = updated;
        return;
      }
    }

    if (rid.isNotEmpty) _loadedIds.add(rid);
    final mapped = _mapHistoryRow(e, isLive: true);
    if (mapped['type'] == 'text' && (mapped['text'] as String).isEmpty) return;

    final createdAt = (e['createdAt'] ?? e['created_at'])?.toString();
    if (createdAt != null && createdAt.isNotEmpty) _latestCursor = createdAt;

    _messages.value = [...currentList, mapped];
    if (mapped['type'] == 'reward_stars') {
      final d = (mapped['starsDelta'] is int) ? mapped['starsDelta'] as int : 0;
      if (d > 0) _triggerFireworks(d);
    }

    if (mapped['source'] == 'admin') {
      final p = mapped['payload'] is Map ? mapped['payload'] as Map : (mapped['item'] is Map ? mapped['item'] as Map : null);
      final shouldSpeak = p == null || p['speakAloud'] != false;
      if (shouldSpeak) {
        final speakText = (p?['voiceText'] ?? p?['speakText'] ?? p?['caption'] ?? content).toString();
        if (speakText.isNotEmpty) _speakNeural(speakText);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 140,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _loadOlderMessages() async {
    if (_isLoadingMore || !_hasMoreHistory || (_nextCursor ?? '').isEmpty) return;
    setState(() => _isLoadingMore = true);
    final prevMaxExtent = _scrollCtrl.hasClients ? _scrollCtrl.position.maxScrollExtent : 0.0;
    try {
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/chat/history?userId=${Uri.encodeComponent(widget.userId)}&peerId=${Uri.encodeComponent(_peerId)}&limit=30&before=${Uri.encodeComponent(_nextCursor!)}',
        ),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final rawList = (data['messages'] as List?) ?? [];
        final older = rawList
            .map(_mapHistoryRow)
            .where((m) => m['type'] != 'text' || (m['text'] as String).isNotEmpty)
            .toList();
        _hasMoreHistory = data['hasMore'] == true;
        _nextCursor = data['nextCursor']?.toString();
        if (older.isNotEmpty) {
          _messages.value = [...older, ..._messages.value];
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollCtrl.hasClients) {
              final newMax = _scrollCtrl.position.maxScrollExtent;
              _scrollCtrl.jumpTo((newMax - prevMaxExtent).clamp(0.0, newMax));
            }
          });
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoadingMore = false);
  }

  Future<void> _loadHistoryAndStart() async {
    try {
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/chat/history?userId=${Uri.encodeComponent(widget.userId)}&peerId=${Uri.encodeComponent(_peerId)}&limit=30',
        ),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final savedStars =
            (data['totalStars'] is int) ? data['totalStars'] as int : 0;
        _stars.value = savedStars;
        _hasMoreHistory = data['hasMore'] == true;
        _nextCursor = data['nextCursor']?.toString();
        _latestCursor = data['latestCursor']?.toString();
        final rawList = (data['messages'] as List?) ?? [];
        if (rawList.isNotEmpty) {
          for (final e in rawList) {
            final rid = (e is Map ? e['id']?.toString() : null) ?? '';
            if (rid.isNotEmpty) _loadedIds.add(rid);
          }
          _messages.value = rawList
              .map(_mapHistoryRow)
              .where((m) => m['type'] != 'text' || (m['text'] as String).isNotEmpty)
              .toList();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollCtrl.hasClients) {
              _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
            }
          });
        }
      }
    } catch (_) {}

    if (!mounted) return;
    if (widget.isPuruvaAi && widget.initialStudyCard != null) {
      final card = Map<String, dynamic>.from(widget.initialStudyCard!);
      _appendBubble({
        'sender': 'ai',
        'type': 'study_card',
        'item': card,
        'text': (card['title'] ?? 'Study Card').toString(),
        'answered': false,
        'sceneIndex': 0,
        'riddleRevealed': false,
      }, persist: false);
      final speakText = (card['voiceText'] ?? card['speakText'] ?? card['title'] ?? '').toString();
      if (speakText.isNotEmpty) _speakNeural(speakText);
    } else if (widget.isPuruvaAi && _focusedCategory != null && _focusRemaining > 0) {
      _speakAndAppend(
        'Chalo champ! Aaj "${widget.title}" ke $_focusRemaining mazedar activities khelte hain! 🎉',
        persist: false,
      );
      await _loadNextItem(category: _focusedCategory);
    } else if (widget.isPuruvaAi && _messages.value.isEmpty) {
      await _loadGreeting();
      await Future.delayed(const Duration(milliseconds: 3500));
      if (mounted) await _loadNextItem();
    } else if (widget.isPuruvaAi && _messages.value.isNotEmpty) {
      final last = _messages.value.last;
      final isUnansweredChoice = last['type'] == 'interactive_sheet' && last['answered'] != true;
      if (!isUnansweredChoice) {
        _appendDynamicChoiceStarter();
      }
    } else if (!widget.isPuruvaAi && _messages.value.isEmpty) {
      _appendBubble({
        'sender': 'ai',
        'type': 'text',
        'text': 'Hi! ${widget.title} is online. Tap 📞 or 📹 above to call!',
      }, persist: false);
    }
  }

  Future<void> _syncLatestMessages() async {
    if (_isSyncing || !widget.isPuruvaAi) return;
    setState(() => _isSyncing = true);
    try {
      final afterParam = (_latestCursor ?? '').isNotEmpty
          ? '&after=${Uri.encodeComponent(_latestCursor!)}'
          : '&limit=30';
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/chat/history?userId=${Uri.encodeComponent(widget.userId)}&peerId=${Uri.encodeComponent(_peerId)}$afterParam',
        ),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        if (data['totalStars'] is int) _stars.value = data['totalStars'] as int;
        if (data['latestCursor'] != null) _latestCursor = data['latestCursor'].toString();
        final rawList = (data['messages'] as List?) ?? [];
        final fresh = <Map<String, dynamic>>[];
        for (final e in rawList) {
          final rid = (e is Map ? e['id']?.toString() : null) ?? '';
          if (rid.isNotEmpty && _loadedIds.contains(rid)) continue;
          if (rid.isNotEmpty) _loadedIds.add(rid);
          final mapped = _mapHistoryRow(e);
          if (mapped['type'] != 'text' || (mapped['text'] as String).isNotEmpty) {
            fresh.add(mapped);
          }
        }
        if (fresh.isNotEmpty) {
          _messages.value = [..._messages.value, ...fresh];
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollCtrl.hasClients) {
              _scrollCtrl.animateTo(
                _scrollCtrl.position.maxScrollExtent + 120,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
              );
            }
          });
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _isSyncing = false);
  }

  Future<void> _loadGreeting() async {
    String greetText = 'Namaste Champ! 🎉 Chalo aaj mazedar puzzles aur study games khelte hain!';
    try {
      await KidsProfileService.instance.load().catchError((_) {});
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/chat/greeting?userId=${Uri.encodeComponent(widget.userId)}&language=${Uri.encodeComponent(_activeLanguage)}',
        ),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final text = (data['text'] ?? '').toString().trim();
        if (text.isNotEmpty) greetText = text;
      }
    } catch (_) {}
    _speakAndAppend(greetText);
    if (widget.isPuruvaAi) {
      _appendDynamicChoiceStarter();
    }
  }

  void _appendDynamicChoiceStarter() {
    final isEn = _activeLanguage == 'english';
    final isHi = _activeLanguage == 'hindi';
    _appendBubble({
      'sender': 'ai',
      'source': 'chat',
      'type': 'interactive_sheet',
      'text': isEn ? 'Choose what to play or learn!' : (isHi ? 'आगे क्या करें? चुनें!' : 'Aaj kya karein? Tap karo ya bolo!'),
      'answered': false,
      'payload': {
        'type': 'interactive_sheet',
        'component': 'dynamic_choice',
        'sheet_id': 'welcome_choice_${DateTime.now().millisecondsSinceEpoch}',
        'title': isEn ? 'What shall we do today?' : (isHi ? 'आज क्या खेलें या सुनें?' : 'Aaj kya karein? Tap karo ya bolo!'),
        'subtitle': isEn ? 'Tap a card or speak your choice!' : 'Card par tap karo ya mic se bolkar batao!',
        'input_mode': 'any',
        'options': [
          {'id': 'story', 'label': isEn ? 'Listen to a Story' : (isHi ? 'कहानी सुनें' : 'Kahani Sunein'), 'emoji': '📖'},
          {'id': 'game', 'label': isEn ? 'Play a Game' : (isHi ? 'गेम खेलें' : 'Game Khelein'), 'emoji': '🎮'},
          {'id': 'quiz', 'label': isEn ? 'Play a Quiz' : (isHi ? 'क्विज़ खेलें' : 'Quiz Khelein'), 'emoji': '🎯'},
          {'id': 'drawing', 'label': isEn ? "Let's Draw" : (isHi ? 'ड्राइंग करें' : 'Drawing Karein'), 'emoji': '🎨'},
        ],
      },
    }, persist: false);
  }

  Future<void> _persistMessage(
    String sender,
    String text, {
    int starsDelta = 0,
    String msgType = 'text',
    String? payloadJson,
  }) async {
    if (text.trim().isEmpty) return;
    try {
      final res = await http.post(
        Uri.parse('${widget.apiBaseUrl}/api/kids/chat/messages'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userId': widget.userId,
          'peerId': _peerId,
          'sender': sender,
          'msgType': msgType,
          'content': text.trim(),
          'payloadJson': payloadJson,
          'starsDelta': starsDelta,
          'source': 'chat',
        }),
      );
      if (res.statusCode == 200) {
        final d = jsonDecode(res.body);
        final savedId = (d is Map ? d['id']?.toString() : null) ?? '';
        if (savedId.isNotEmpty) _loadedIds.add(savedId);
      }
    } catch (_) {}
  }

  void _appendBubble(Map<String, dynamic> msg, {bool persist = true}) {
    final withTs = Map<String, dynamic>.from(msg);
    withTs['createdAt'] ??= DateTime.now().toUtc().toIso8601String();
    final next = List<Map<String, dynamic>>.from(_messages.value)..add(withTs);
    _messages.value = next;
    if (persist && withTs['type'] == 'text') {
      _persistMessage(
        (withTs['sender'] ?? 'ai').toString(),
        (withTs['text'] ?? '').toString(),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _speakAndAppend(String text, {bool persist = true, String? id}) {
    final bubble = <String, dynamic>{'sender': 'ai', 'type': 'text', 'text': text};
    if (id != null && id.isNotEmpty) bubble['id'] = id;
    _appendBubble(bubble, persist: persist);
    _speakNeural(text);
  }

  void _openImageLightbox(String url, String title) {
    if (url.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF0D1117),
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title.isNotEmpty ? title : 'Image Preview',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                  child: Image.network(url, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _triggerFireworks(int starsAdded) {
    _stars.value += starsAdded;
    _fireworkStars.value = starsAdded;
  }

  Future<void> _loadNextItem({String? category}) async {
    _turnCount++;
    const mixCats = [
      'quiz',
      'alphabet',
      'varnamala',
      'story',
      'puzzle',
      'counting',
      'habit',
      'drawing_sketch',
      'rhyme',
      'curiosity',
      'instrument',
      'video',
    ];
    String effectiveCat;
    if (category != null && category.isNotEmpty) {
      effectiveCat = category;
      if (_focusedCategory == category && _focusRemaining > 0) {
        _focusRemaining--;
      }
    } else if (_focusedCategory != null && _focusRemaining > 0) {
      effectiveCat = _focusedCategory!;
      _focusRemaining--;
    } else {
      effectiveCat = mixCats[_turnCount % mixCats.length];
    }
    try {
      final exclude = _seenItemIds.take(40).join(',');
      final uri = Uri.parse(
        '${widget.apiBaseUrl}/api/kids/chat/next-item?userId=${Uri.encodeComponent(widget.userId)}&excludeIds=${Uri.encodeComponent(exclude)}&category=${Uri.encodeComponent(effectiveCat)}&language=${Uri.encodeComponent(_activeLanguage)}',
      );
      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final item = jsonDecode(res.body) as Map<String, dynamic>;
        final id = (item['id'] ?? '').toString();
        if (id.isNotEmpty) _seenItemIds.add(id);

        _appendBubble({
          'sender': 'ai',
          'type': 'study_card',
          'item': item,
          'text': (item['title'] ?? 'Study Card').toString(),
          'answered': false,
          'sceneIndex': 0,
          'riddleRevealed': false,
        }, persist: false);

        // Persist study_card with payloadJson and register saved ID so SignalR never duplicates it
        http.post(
          Uri.parse('${widget.apiBaseUrl}/api/kids/chat/messages'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'userId': widget.userId,
            'peerId': _peerId,
            'sender': 'ai',
            'msgType': 'study_card',
            'content': (item['title'] ?? 'Study Card').toString(),
            'payloadJson': jsonEncode(item),
            'starsDelta': 0,
          }),
        ).then((saveRes) {
          if (saveRes.statusCode == 200) {
            final d = jsonDecode(saveRes.body);
            final savedId = (d is Map ? d['id']?.toString() : null) ?? '';
            if (savedId.isNotEmpty) _loadedIds.add(savedId);
          }
        }).catchError((_) {});

        final speakText =
            (item['voiceText'] ?? item['speakText'] ?? item['question'] ?? item['title'] ?? '')
                .toString();
        if (speakText.isNotEmpty) _speakNeural(speakText);
        final cat = (item['category'] ?? '').toString();
        final inputMode = (item['requiredInputMode'] ?? '').toString();
        if (cat == 'reading_word' || inputMode == 'speak_or_type') {
          Future.delayed(const Duration(milliseconds: 1600), () {
            if (mounted && !_isListening) {
              _toggleMicListening();
            }
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _advanceAfterCompletion() async {
    _completedSinceMystery++;
    if (_completedSinceMystery >= 3) {
      _completedSinceMystery = 0;
      await _loadMysteryBox();
      return;
    }
    await _loadNextItem();
  }

  Future<void> _loadMysteryBox() async {
    try {
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/mystery-boxes/next?userId=${Uri.encodeComponent(widget.userId)}',
        ),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        if (data['available'] == true) {
          final boxPayload = data['box'] is Map
              ? Map<String, dynamic>.from(data['box'] as Map)
              : data;
          _appendBubble({
            'sender': 'ai',
            'type': 'mystery_box',
            'box': boxPayload,
          }, persist: false);
          final boxTitle = (boxPayload['title'] ?? 'Mystery Surprise Box').toString().trim();
          final voiceLine = _activeLanguage == 'english'
              ? 'Yay Champ! A shiny Mystery Box ($boxTitle) has arrived for you! Scratch it now to unlock your surprise reward!'
              : (_activeLanguage == 'hindi'
                  ? 'वाह चैंप! तुम्हारे लिए एक शानदार मिस्ट्री बॉक्स ($boxTitle) आया है! इसे स्क्रैच करके अपना सरप्राइज़ इनाम देखो!'
                  : 'Wah Champ! Dekho tumhare liye ek chamakta hua Mystery Box ($boxTitle) aaya hai! Ise scratch karke apna surprise reward dekho!');
          _speakNeural(voiceLine);
        } else {
          _speakAndAppend(
            '🎁 Wah Champ! Abhi ke saare Mystery Boxes khul chuke hain! Aur seekho toh naye rewards milenge!',
            persist: false,
          );
        }
      }
    } catch (_) {}
  }

  String _extractSpeakKeyword(Map<String, dynamic> item) {
    final explicit = (item['speakKeyword'] ?? item['word'] ?? item['answerText'] ?? '').toString().trim();
    if (explicit.isNotEmpty) return explicit;
    final id = (item['id'] ?? '').toString().trim();
    if (id.startsWith('mb_api_')) {
      return id.substring(7).replaceAll('_', ' ').trim();
    }
    final title = (item['title'] ?? '').toString().replaceAll(RegExp(r'[^\w\s\u0900-\u097F]'), ' ').trim();
    final tokens = title.split(RegExp(r'\s+')).where((t) => t.length >= 3 && !{'the', 'and', 'box', 'mystery', 'jungle', 'card', 'study'}.contains(t.toLowerCase())).toList();
    return tokens.isNotEmpty ? tokens.last : 'yes';
  }

  bool _tryUnlockLatestVoiceCard(String spokenText) {
    final clean = spokenText.trim().toLowerCase();
    if (clean.isEmpty) return false;
    final list = List<Map<String, dynamic>>.from(_messages.value);
    for (int i = list.length - 1; i >= 0 && i >= list.length - 5; i--) {
      final m = list[i];
      if (m['type'] == 'study_card' && m['item'] is Map && m['spokenUnlocked'] != true) {
        final item = Map<String, dynamic>.from(m['item'] as Map);
        final options = (item['options'] as List?) ?? [];
        final rType = (item['bubbleType'] ?? item['renderType'] ?? 'study_flashcard').toString();
        if (options.isEmpty && rType != 'story_scene' && rType != 'yes_no_card' && rType != 'riddle_reveal') {
          final kw = _extractSpeakKeyword(item).toLowerCase();
          final matched = kw.isNotEmpty &&
              (RegExp(r'\b' + RegExp.escape(kw) + r'\b', caseSensitive: false).hasMatch(clean) ||
                  clean == kw);
          if (matched) {
            list[i] = {...m, 'spokenUnlocked': true};
            _messages.value = list;
            return true;
          }
        }
        break;
      }
    }
    return false;
  }

  Future<void> _toggleMicListening() async {
    if (_isListening) {
      await _stt.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    final ok = await _stt.initialize();
    if (!ok || !mounted) return;
    setState(() => _isListening = true);
    await _stt.listen(
      onResult: (res) {
        _inputCtrl.text = res.recognizedWords;
        if (res.finalResult && res.recognizedWords.trim().isNotEmpty) {
          setState(() => _isListening = false);
          _handleUserText(res.recognizedWords, inputModality: 'speak');
        }
      },
    );
  }

  Future<void> _handleUserText(
    String raw, {
    String? selectedOptionId,
    String? sheetId,
    String inputModality = 'text',
  }) async {
    final text = raw.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    _appendBubble({'sender': 'kid', 'type': 'text', 'text': text});

    if (!widget.isPuruvaAi) return;

    if (_tryUnlockLatestVoiceCard(text)) {
      _speakAndAppend('Shabash Champ! Bilkul sahi bola! Ab green Got it button par tap karo!');
      return;
    }

    final lower = text.toLowerCase();
    // Only use instant local shortcuts for pure short commands when NOT responding to a sheet option
    final isShortCmd = lower.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).length <= 2;
    if ((selectedOptionId == null || selectedOptionId.isEmpty) && isShortCmd) {
      if (lower == 'support' || lower == 'help' || lower == 'contact' || lower == 'customer care') {
        _speakAndAppend(
          '📞 Puruva Support:\n• Phone: +91-9999999999\n• Email: support@puruva.ai\n• Timing: 9:00 AM – 8:00 PM IST',
        );
        return;
      }
      if (lower == 'report' || lower == 'progress' || lower == 'my report') {
        _speakAndAppend(
          '📊 My Learning Report:\n• Total Stars: ⭐ ${_stars.value}\n• Activities Today: ${_seenItemIds.length}\n• Status: Super Champ! 🏆',
        );
        return;
      }
      if (lower == 'profile' || lower == 'account' || lower == 'my profile') {
        _speakAndAppend(
          '👤 My Kid Profile:\n• User ID: ${widget.userId}\n• Total Stars: ⭐ ${_stars.value}\n• Status: Active Explorer 🌟',
        );
        return;
      }
      if (lower.contains('mystery') || lower.contains('treasure') || lower.contains('khazana') || lower.contains('surprise box')) {
        await _loadMysteryBox();
        return;
      }
    }

    setState(() => _isThinking = true);
    try {
      final aiRes = await http
          .post(
            Uri.parse('${widget.apiBaseUrl}/api/kids/chat/ai-reply'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userId': widget.userId,
              'message': text,
              'language': _activeLanguage,
              'skipUserPersist': true,
              if (selectedOptionId != null && selectedOptionId.isNotEmpty) 'selectedOptionId': selectedOptionId,
              if (sheetId != null && sheetId.isNotEmpty) 'sheetId': sheetId,
              'inputModality': inputModality,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (aiRes.statusCode == 200) {
        final aiData = jsonDecode(aiRes.body) as Map<String, dynamic>;
        final respLang = (aiData['language'] ?? '').toString().trim().toLowerCase();
        if (respLang.isNotEmpty && respLang != _activeLanguage) {
          _serverLanguageOverride = respLang;
        }
        final mcpAction = aiData['mcpAction'] ?? aiData['mcp_action'];
        final lowerMsg = text.toLowerCase();
        final wantsNonGameCard = lowerMsg.contains('quiz') ||
            lowerMsg.contains('kahani') ||
            lowerMsg.contains('story') ||
            lowerMsg.contains('puzzle');
        if (mcpAction is Map && (mcpAction['tool'] ?? '').toString() == 'open_mystery_box') {
          await _loadMysteryBox();
        } else if (mcpAction is Map &&
            (mcpAction['tool'] ?? '').toString() == 'open_game' &&
            aiData['studyCard'] == null &&
            !wantsNonGameCard) {
          if (mounted) {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AllGamesScreen()));
          }
        }
        final userMsgId = (aiData['userMessageId'] ?? '').toString();
        final aiMsgId = (aiData['aiMessageId'] ?? '').toString();
        final cardMsgId = (aiData['studyCardMessageId'] ?? '').toString();
        final sheetMsgId = (aiData['interactiveSheetMessageId'] ?? '').toString();

        // Check BEFORE adding to _loadedIds so SignalR broadcasts never cause duplicates
        final aiAlreadyShown = aiMsgId.isNotEmpty && _loadedIds.contains(aiMsgId);
        final cardAlreadyShown = cardMsgId.isNotEmpty && _loadedIds.contains(cardMsgId);
        final sheetAlreadyShown = sheetMsgId.isNotEmpty && _loadedIds.contains(sheetMsgId);

        for (final mid in [userMsgId, aiMsgId, cardMsgId, sheetMsgId]) {
          if (mid.isNotEmpty) _loadedIds.add(mid);
        }

        final reply = (aiData['replyText'] ?? '').toString().trim();
        if (reply.isNotEmpty) {
          if (!aiAlreadyShown) {
            _speakAndAppend(reply, persist: false, id: aiMsgId);
          } else {
            _speakNeural(reply);
          }
        }
        if (aiData['studyCard'] is Map<String, dynamic> && !cardAlreadyShown) {
          _appendBubble({
            if (cardMsgId.isNotEmpty) 'id': cardMsgId,
            'sender': 'ai',
            'type': 'study_card',
            'item': aiData['studyCard'],
            'text': ((aiData['studyCard'] as Map)['title'] ?? 'Study Card').toString(),
            'answered': false,
            'sceneIndex': 0,
            'riddleRevealed': false,
          }, persist: false);
        }
        if (aiData['interactiveSheet'] is Map<String, dynamic> && !sheetAlreadyShown) {
          final sheetMap = Map<String, dynamic>.from(aiData['interactiveSheet'] as Map);
          _appendBubble({
            if (sheetMsgId.isNotEmpty) 'id': sheetMsgId,
            'sender': 'ai',
            'source': 'chat',
            'type': 'interactive_sheet',
            'payload': sheetMap,
            'text': (sheetMap['title'] ?? 'Choose an option').toString(),
            'answered': false,
          }, persist: false);
        }
        if (aiData['quickChips'] is List) {
          final parsedChips = <Map<String, String>>[];
          for (final c in (aiData['quickChips'] as List)) {
            if (c is Map) {
              final lbl = (c['label'] ?? c['text'] ?? '').toString().trim();
              final val = (c['value'] ?? c['query'] ?? lbl).toString().trim();
              if (lbl.isNotEmpty) parsedChips.add({'label': lbl, 'value': val});
            } else if (c != null && c.toString().trim().isNotEmpty) {
              parsedChips.add({'label': c.toString().trim(), 'value': c.toString().trim()});
            }
          }
          if (mounted) setState(() => _dynamicQuickChips = parsedChips);
        }
        if (mounted) setState(() => _isThinking = false);
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _isThinking = false);

    _speakAndAppend(
      'Wah! "$text" ke baare mein aur seekhte hain! Chalo agla card dekho:',
    );
    await _loadNextItem();
  }

  void _onQuizOptionTap(
    int msgIndex,
    String chosen,
    String correctAnswer,
  ) {
    final list = List<Map<String, dynamic>>.from(_messages.value);
    final msg = Map<String, dynamic>.from(list[msgIndex]);
    if (msg['answered'] == true) return;
    msg['answered'] = true;
    msg['chosen'] = chosen;
    list[msgIndex] = msg;
    _messages.value = list;

    final item = (msg['item'] is Map)
        ? Map<String, dynamic>.from(msg['item'] as Map)
        : <String, dynamic>{};
    final expected = correctAnswer.trim().isNotEmpty
        ? correctAnswer.trim()
        : ((item['bubbleType'] == 'yes_no_card') ? 'Yes' : '');
    final isRight = expected.isNotEmpty &&
        chosen.trim().toLowerCase() == expected.toLowerCase();

    _appendBubble({'sender': 'kid', 'type': 'text', 'text': chosen}, persist: false);
    _persistMessage(
      'kid',
      'Answered: $chosen',
      msgType: 'quiz_answer',
      starsDelta: isRight ? 2 : 0,
      payloadJson: jsonEncode({
        'item_id': (item['id'] ?? '').toString(),
        'question': (item['question'] ?? item['title'] ?? '').toString(),
        'selected_option_text': chosen,
        'correct_answer': expected,
        'is_correct': isRight,
        'stars_earned': isRight ? 2 : 0,
      }),
    );
    if (isRight) {
      _triggerFireworks(2);
      _speakAndAppend('Shabash Champ! Bilkul sahi jawab! +2 ⭐ mile!');
    } else {
      final exp = (item['explanation'] ?? item['subtitle'] ?? '').toString().trim();
      final cleanExp = exp.replaceFirst(RegExp(r'^Shabash!?\s*', caseSensitive: false), '').trim();
      final explainText = cleanExp.isNotEmpty
          ? 'Koi baat nahi Champ! $cleanExp (Sahi jawab: $expected) Agli baar zaroor sahi hoga!'
          : 'Koi baat nahi Champ! Sahi jawab hai: $expected. Agli baar zaroor sahi hoga!';
      _appendBubble({
        'sender': 'ai',
        'type': 'sad_explain',
        'text': explainText,
      }, persist: false);
      _persistMessage('ai', explainText);
      _speakNeural(explainText);
    }
    Future.delayed(const Duration(milliseconds: 1100), () {
      if (mounted) _advanceAfterCompletion();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161B22),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            Text(widget.isPuruvaAi ? '🤖 ' : '👋 '),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _isSpeaking ? 'Speaking...' : 'Online • Ready to Play',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF80ED99),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (widget.isPuruvaAi)
            IconButton(
              tooltip: 'Sync Voice & Chat',
              icon: _isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF58A6FF)),
                    )
                  : const Icon(Icons.sync_rounded, color: Color(0xFF58A6FF)),
              onPressed: _syncLatestMessages,
            ),
          IconButton(
            tooltip: _voicePaused ? 'Start AI Voice' : 'Pause AI Voice',
            icon: Icon(
              _voicePaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: _voicePaused ? const Color(0xFF80ED99) : const Color(0xFFFFD166),
            ),
            onPressed: () {
              setState(() => _voicePaused = !_voicePaused);
              if (_voicePaused) {
                _audioPlayer.stop();
                _tts.stop();
              }
            },
          ),
          ValueListenableBuilder<int>(
            valueListenable: _stars,
            builder: (_, stars, __) => Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFFB703).withOpacity(0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFFB703)),
              ),
              child: Text(
                '⭐ $stars',
                style: const TextStyle(
                  color: Color(0xFFFFD166),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              if (_isLoadingMore)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              Expanded(
                child: ValueListenableBuilder<List<Map<String, dynamic>>>(
                  valueListenable: _messages,
                  builder: (_, msgs, __) {
                    return ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.all(12),
                      itemCount: msgs.length,
                      itemBuilder: (context, idx) => _withChatTimestamp(msgs[idx], _buildBubble(idx, msgs[idx])),
                    );
                  },
                ),
              ),
              if (_isThinking)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '🤖 Puruva is thinking...',
                      style: TextStyle(color: Color(0xFF80ED99), fontSize: 12),
                    ),
                  ),
                ),
              _buildQuickChips(),
              _buildInputBar(),
            ],
          ),
          ValueListenableBuilder<int?>(
            valueListenable: _fireworkStars,
            builder: (_, stars, __) {
              if (stars == null) return const SizedBox.shrink();
              return Positioned.fill(
                child: FireworksCelebrationOverlay(
                  starsAwarded: stars,
                  onCompleted: () => _fireworkStars.value = null,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatChatTime(dynamic rawCreatedAt) {
    final raw = (rawCreatedAt ?? '').toString().trim();
    if (raw.isEmpty) return '';
    DateTime? parsed = DateTime.tryParse(raw);
    if (parsed == null) return '';
    final local = parsed.toLocal();
    final now = DateTime.now();
    final diff = now.difference(local);

    if (diff.inSeconds < 60) {
      final sec = diff.inSeconds < 1 ? 1 : diff.inSeconds;
      return '${sec}sec ago';
    }
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    }
    if (diff.inHours < 24 && local.day == now.day && local.month == now.month && local.year == now.year) {
      return '${diff.inHours}hrs ago';
    }
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    if (diff.inDays < 7) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final dayName = days[(local.weekday - 1).clamp(0, 6)];
      return '$dayName $hh:$mm';
    }
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final monName = months[(local.month - 1).clamp(0, 11)];
    return '$monName ${local.day} $hh:$mm';
  }

  Widget _withChatTimestamp(Map<String, dynamic> msg, Widget child) {
    final rawTs = msg['createdAt'];
    if (rawTs == null || rawTs.toString().trim().isEmpty) return child;
    final isKid = msg['sender'] == 'kid' || msg['sender'] == 'user';
    return Column(
      crossAxisAlignment: isKid ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        child,
        ValueListenableBuilder<int>(
          valueListenable: _timeTick,
          builder: (_, __, ___) {
            final label = _formatChatTime(rawTs);
            if (label.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(left: 6, right: 6, bottom: 4),
              child: Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF8B949E),
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBubble(int idx, Map<String, dynamic> msg) {
    final type = (msg['type'] ?? 'text').toString();
    if (type == 'sad_explain') {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(14),
          constraints: const BoxConstraints(maxWidth: 310),
          decoration: BoxDecoration(
            color: const Color(0xFF2D1B2E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFF6B6B)),
          ),
          child: Row(
            children: [
              const Text('😢', style: TextStyle(fontSize: 42)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  (msg['text'] ?? '').toString(),
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (type == 'friend_quiz') {
      final quiz = Map<String, dynamic>.from(msg['quiz'] as Map);
      return FriendQuizBubble(
        quiz: quiz,
        onSubmitted: (score, total) {
          _triggerFireworks(score > 0 ? score : 1);
          _persistMessage('kid', 'Answered 5-Question Quiz: $score/$total 🎉');
        },
      );
    }
    if (type == 'mystery_box') {
      final box = Map<String, dynamic>.from(msg['box'] as Map);
      return ScratchMysteryBoxBubble(
        box: box,
        onRevealed: (starsAwarded, revealMsg) {
          _triggerFireworks(starsAwarded);
          if (box['id'] != null) {
            http.post(
              Uri.parse('${widget.apiBaseUrl}/api/kids/mystery-boxes/claim'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'userId': widget.userId,
                'mysteryBoxId': box['id'],
              }),
            ).catchError((_) => http.Response('', 500));
          }
          _persistMessage(
            'ai',
            revealMsg,
            starsDelta: starsAwarded,
            msgType: 'mystery_box',
            payloadJson: jsonEncode(box),
          );
          _speakAndAppend(revealMsg, persist: false);
          Future.delayed(const Duration(milliseconds: 2600), () {
            if (mounted) _advanceAfterCompletion();
          });
        },
      );
    }
    if (type == 'mystery_box_history') {
      final p = (msg['payload'] is Map)
          ? Map<String, dynamic>.from(msg['payload'] as Map)
          : <String, dynamic>{};
      final box = (p['box'] is Map) ? Map<String, dynamic>.from(p['box'] as Map) : p;
      final title = (box['title'] ?? 'Mystery Box').toString();
      final emoji = (box['badgeEmoji'] ?? '🎁').toString();
      final stars = box['rewardStars'] ?? msg['starsDelta'] ?? 5;
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF451A03), Color(0xFF78350F)]),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF59E0B)),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Color(0xFFFDE68A), fontWeight: FontWeight.bold, fontSize: 13.5)),
                  if ((msg['text'] ?? '').toString().isNotEmpty)
                    Text((msg['text'] ?? '').toString(), style: const TextStyle(color: Colors.white, fontSize: 12)),
                ],
              ),
            ),
            Text('+$stars ⭐', style: const TextStyle(color: Color(0xFFFBBF24), fontWeight: FontWeight.w800)),
          ],
        ),
      );
    }
    if (type == 'image') {
      final p = (msg['payload'] is Map)
          ? Map<String, dynamic>.from(msg['payload'] as Map)
          : <String, dynamic>{};
      final rawUrl = (p['imageUrl'] ?? '').toString();
      final imgSrc = rawUrl.startsWith('http')
          ? rawUrl
          : (rawUrl.isNotEmpty ? '${widget.apiBaseUrl}$rawUrl' : '');
      final caption = (p['caption'] ?? msg['text'] ?? '').toString();
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(10),
          constraints: const BoxConstraints(maxWidth: 300),
          decoration: BoxDecoration(
            color: const Color(0xFF161B22),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('👨‍🏫 Puruva Admin', style: TextStyle(color: Color(0xFFF472B6), fontSize: 10.5, fontWeight: FontWeight.w700)),
              if (imgSrc.isNotEmpty) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => _openImageLightbox(imgSrc, caption.isNotEmpty ? caption : '🖼️ Puruva Image'),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(imgSrc, height: 170, width: double.infinity, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  ),
                ),
              ],
              if (caption.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(caption, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
              ],
            ],
          ),
        ),
      );
    }
    if (type == 'greeting') {
      final p = (msg['payload'] is Map)
          ? Map<String, dynamic>.from(msg['payload'] as Map)
          : <String, dynamic>{};
      final gTitle = (p['title'] ?? 'Warm Greeting').toString();
      final gText = (p['text'] ?? msg['text'] ?? '').toString();
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF4C1D95), Color(0xFF831843)]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF472B6).withOpacity(0.6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('👋 $gTitle', style: const TextStyle(color: Color(0xFFFBCFE8), fontWeight: FontWeight.w800, fontSize: 13.5)),
            if (gText.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(gText, style: const TextStyle(color: Colors.white, fontSize: 14)),
            ],
          ],
        ),
      );
    }
    if (type == 'reward_stars') {
      final p = (msg['payload'] is Map)
          ? Map<String, dynamic>.from(msg['payload'] as Map)
          : <String, dynamic>{};
      final badge = (p['badgeTitle'] ?? 'Super Star Reward!').toString();
      final stars = p['stars'] ?? msg['starsDelta'] ?? 5;
      final note = (p['message'] ?? msg['text'] ?? '').toString();
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF78350F), Color(0xFFB45309)]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFBBF24)),
        ),
        child: Row(
          children: [
            const Text('🏆', style: TextStyle(fontSize: 28)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('🏅 $badge', style: const TextStyle(color: Color(0xFFFEF08A), fontWeight: FontWeight.w800, fontSize: 13.5)),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(note, style: const TextStyle(color: Colors.white, fontSize: 13)),
                  ],
                ],
              ),
            ),
            Text('+$stars ⭐', style: const TextStyle(color: Color(0xFFFDE047), fontWeight: FontWeight.w900, fontSize: 16)),
          ],
        ),
      );
    }
    if (type == 'study_card') {
      return _buildStudyCard(idx, msg);
    }
    if (type == 'drawing_submission') {
      final p = (msg['payload'] is Map)
          ? Map<String, dynamic>.from(msg['payload'] as Map)
          : <String, dynamic>{};
      final snap = (p['snapshot_url'] ?? '').toString();
      final imgSrc = snap.startsWith('http') ? snap : (snap.isNotEmpty ? '${widget.apiBaseUrl}$snap' : '');
      final title = (p['sketch_title'] ?? msg['text'] ?? 'Drawing').toString();
      final fb = (p['ai_feedback'] ?? '').toString();
      final stars = p['stars_earned'] ?? 3;
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          constraints: const BoxConstraints(maxWidth: 300),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1B4B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF6366F1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('🎨 $title', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                  if (msg['source'] == 'voice')
                    const Text('🎙️ Voice', style: TextStyle(color: Color(0xFF34D399), fontSize: 10.5, fontWeight: FontWeight.w700)),
                ],
              ),
              if (imgSrc.isNotEmpty) ...[
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => _openImageLightbox(imgSrc, '🎨 $title'),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(imgSrc, height: 140, width: double.infinity, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  ),
                ),
              ],
              if (fb.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(fb, style: const TextStyle(color: Color(0xFFE0E7FF), fontSize: 12)),
              ],
              const SizedBox(height: 4),
              Text('+$stars ⭐ • ${p['mode'] ?? 'drawing'}', style: const TextStyle(color: Color(0xFFFFD166), fontSize: 11.5, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
    }
    if (type == 'story_card') {
      final p = (msg['payload'] is Map)
          ? Map<String, dynamic>.from(msg['payload'] as Map)
          : <String, dynamic>{};
      final storyMap = (p['story'] is Map) ? Map<String, dynamic>.from(p['story'] as Map) : p;
      final sceneObj = (p['story_scene'] is Map) ? Map<String, dynamic>.from(p['story_scene'] as Map) : null;
      final rawScenes = (storyMap['scenes'] as List?) ??
          (storyMap['screens'] as List?) ??
          (sceneObj?['screens'] as List?) ??
          (p['screens'] as List?) ??
          [];
      final scenes = rawScenes.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      final title = (p['title'] ?? storyMap['title'] ?? sceneObj?['title'] ?? msg['text'] ?? 'Moral Story').toString();
      final moral = (storyMap['moral'] ?? sceneObj?['moral'] ?? p['moral'] ?? '').toString();
      final sceneIdx = (msg['sceneIndex'] is int ? msg['sceneIndex'] as int : 0).clamp(0, scenes.isEmpty ? 0 : scenes.length - 1);
      final curScene = scenes.isNotEmpty ? scenes[sceneIdx] : sceneObj;
      final mediaObj = (p['media'] is Map) ? Map<String, dynamic>.from(p['media'] as Map) : null;
      final img = (curScene?['image_url'] ?? curScene?['imageUrl'] ?? mediaObj?['image_url'] ?? p['image_url'] ?? '').toString();
      final imgSrc = img.startsWith('http') ? img : (img.isNotEmpty ? '${widget.apiBaseUrl}$img' : '');
      final narr = (curScene?['text'] ?? curScene?['narrationHi'] ?? curScene?['narration'] ?? p['speech_hint'] ?? p['subtitle'] ?? '').toString();
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF161B22),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF8B5CF6).withOpacity(0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('📖 ', style: TextStyle(fontSize: 18)),
                Expanded(child: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15))),
                if (msg['source'] == 'voice')
                  const Text('🎙️ Voice', style: TextStyle(color: Color(0xFF34D399), fontSize: 10.5, fontWeight: FontWeight.w700)),
              ],
            ),
            if (imgSrc.isNotEmpty) ...[
              const SizedBox(height: 8),
              ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(imgSrc, height: 150, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())),
            ],
            if (narr.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(narr, style: const TextStyle(color: Color(0xFFE6EDF3), fontSize: 13.5)),
            ],
            if (moral.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('✨ Moral: $moral', style: const TextStyle(color: Color(0xFFFFD166), fontSize: 12, fontWeight: FontWeight.w600)),
            ],
            if (scenes.length > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Scene ${sceneIdx + 1}/${scenes.length}', style: const TextStyle(color: Color(0xFF58A6FF), fontSize: 11.5)),
                  Row(
                    children: [
                      TextButton(
                        onPressed: sceneIdx > 0 ? () {
                          final list = List<Map<String, dynamic>>.from(_messages.value);
                          list[idx] = {...msg, 'sceneIndex': sceneIdx - 1};
                          _messages.value = list;
                        } : null,
                        child: const Text('◀ Prev'),
                      ),
                      TextButton(
                        onPressed: sceneIdx + 1 < scenes.length ? () {
                          final list = List<Map<String, dynamic>>.from(_messages.value);
                          list[idx] = {...msg, 'sceneIndex': sceneIdx + 1};
                          _messages.value = list;
                        } : null,
                        child: const Text('Next ▶'),
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
      );
    }
    if (type == 'interactive_sheet' || type == 'bottom_sheet' || type == 'quiz_question') {
      final p = (msg['payload'] is Map)
          ? Map<String, dynamic>.from(msg['payload'] as Map)
          : <String, dynamic>{};
      final comp = (p['component'] ?? type).toString();
      final sheetId = (p['sheet_id'] ?? msg['id'] ?? 'sheet').toString();
      final title = (p['title'] ?? msg['text'] ?? 'Choose an Option').toString();
      final sub = (p['subtitle'] ??
              p['prompt'] ??
              p['question'] ??
              p['dialogue'] ??
              p['speech_hint'] ??
              '')
          .toString();
      final inputMode = (p['input_mode'] ?? 'any').toString();
      final isAnswered = msg['answered'] == true;
      final chosenOpt = (msg['chosen'] ?? '').toString();
      final mediaMap = p['media'] is Map ? p['media'] as Map : null;
      final phonicsMap = p['english_phonics'] is Map ? p['english_phonics'] as Map : null;
      final hindiMap = p['hindi_reading'] is Map ? p['hindi_reading'] as Map : null;
      final learningMap = p['learning_card'] is Map ? p['learning_card'] as Map : null;
      final img = (p['image_url'] ??
              p['imageUrl'] ??
              mediaMap?['image_url'] ??
              phonicsMap?['image_url'] ??
              hindiMap?['image_url'] ??
              learningMap?['image_url'] ??
              '')
          .toString();
      final imgSrc = img.startsWith('http') ? img : (img.isNotEmpty ? '${widget.apiBaseUrl}$img' : '');
      final rawOpts = (p['options'] as List?) ?? [];
      final opts = rawOpts.asMap().entries.map((entry) {
        final o = entry.value;
        if (o is Map) {
          return {
            'id': (o['id'] ?? 'opt_${entry.key}').toString(),
            'label': (o['label'] ?? o['text'] ?? o.toString()).toString(),
            'emoji': (o['emoji'] ?? '✨').toString(),
          };
        }
        return {'id': 'opt_${entry.key}', 'label': o.toString(), 'emoji': '✨'};
      }).toList();

      return Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1A1F36), Color(0xFF13192B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.55), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '✨ $title',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14.5),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    DynamicInteractiveBottomSheet.show(
                      context,
                      sheetData: {
                        ...p,
                        'component': comp == 'interactive_sheet' ? 'dynamic_choice' : comp,
                        'title': title,
                      },
                      onOptionSelected: (optId, optText) {
                        final list = List<Map<String, dynamic>>.from(_messages.value);
                        if (idx >= 0 && idx < list.length) {
                          list[idx] = {...msg, 'answered': true, 'chosen': optId};
                          _messages.value = list;
                        }
                        _handleUserText(
                          optText,
                          selectedOptionId: optId,
                          sheetId: sheetId,
                          inputModality: 'click',
                        );
                      },
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF38BDF8).withOpacity(0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      '⤢ Open Sheet',
                      style: TextStyle(color: Color(0xFF38BDF8), fontSize: 10.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
            if (sub.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(sub, style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 13)),
            ],
            if (inputMode != 'any' && inputMode.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                inputMode == 'speak_only'
                    ? '🎙️ Mic tap karke bolkar jawab do!'
                    : inputMode == 'click_only'
                        ? '👆 Option par tap karo!'
                        : '⌨️ Type karke batao!',
                style: const TextStyle(color: Color(0xFF7DD3FC), fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ],
            if (imgSrc.isNotEmpty) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(imgSrc, height: 130, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            ],
            if (opts.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: opts.take(6).map((o) {
                  final optId = o['id']!;
                  final optLabel = o['label']!;
                  final optEmoji = o['emoji']!;
                  final selected = chosenOpt == optId || chosenOpt == optLabel;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: isAnswered
                        ? null
                        : () {
                            final list = List<Map<String, dynamic>>.from(_messages.value);
                            if (idx >= 0 && idx < list.length) {
                              list[idx] = {...msg, 'answered': true, 'chosen': optId};
                              _messages.value = list;
                            }
                            _handleUserText(
                              optLabel,
                              selectedOptionId: optId,
                              sheetId: sheetId,
                              inputModality: 'click',
                            );
                          },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF6366F1)
                            : const Color(0xFF232B45),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? Colors.white
                              : const Color(0xFF818CF8).withOpacity(0.55),
                        ),
                      ),
                      child: Text(
                        '$optEmoji $optLabel',
                        style: TextStyle(
                          color: selected ? Colors.white : const Color(0xFFE2E8F0),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      );
    }

    final isKid = msg['sender'] == 'kid' || msg['sender'] == 'user';
    final isVoice = msg['source'] == 'voice';
    final isAdmin = msg['source'] == 'admin';
    return Align(
      alignment: isKid ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: isKid ? const Color(0xFF4F46E5) : const Color(0xFF1F2937),
          borderRadius: BorderRadius.circular(16),
          border: isVoice
              ? Border.all(color: const Color(0xFF10B981).withOpacity(0.45))
              : (isAdmin ? Border.all(color: const Color(0xFFF472B6).withOpacity(0.5)) : null),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isVoice || isAdmin)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  isAdmin
                      ? '👨‍🏫 Puruva Admin'
                      : (isKid ? '🎙️ Voice (You)' : '🎙️ Voice (Puruva AI)'),
                  style: TextStyle(
                    color: isAdmin ? const Color(0xFFF9A8D4) : const Color(0xFF6EE7B7),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            Text(
              (msg['text'] ?? '').toString(),
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudyCard(int idx, Map<String, dynamic> msg) {
    final item = Map<String, dynamic>.from(msg['item'] as Map);
    final renderType =
        (item['bubbleType'] ?? item['renderType'] ?? 'study_flashcard').toString();
    final emoji = (item['emoji'] ?? '🌟').toString();
    final title = (item['title'] ?? '').toString();
    final subtitle = (item['subtitle'] ?? '').toString();
    final question = (item['question'] ?? '').toString();
    final imageUrl = (item['imageUrl'] ?? '').toString();
    final hint = (item['hint'] ?? '').toString();
    final explanation = (item['explanation'] ?? '').toString();
    final rewardStars = item['rewardStars'] is int ? item['rewardStars'] as int : 2;
    final correctIdx = item['correctIndex'] is int ? item['correctIndex'] as int : 0;
    final rawOptions = (item['options'] as List?) ?? [];
    final options = rawOptions.map((e) {
      if (e is Map) {
        return {
          'label': (e['label'] ?? '').toString(),
          'imageUrl': (e['imageUrl'] ?? '').toString(),
        };
      }
      return {'label': e.toString(), 'imageUrl': ''};
    }).toList();
    final answer = (item['answer'] ??
            item['answerText'] ??
            (correctIdx >= 0 && correctIdx < options.length
                ? options[correctIdx]['label']
                : ''))
        .toString();
    final answered = msg['answered'] == true;
    final riddleRevealed = msg['riddleRevealed'] == true;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.volume_up_rounded, color: Color(0xFF58A6FF)),
                onPressed: () => _speakNeural(
                  (item['voiceText'] ?? item['speakText'] ?? question ?? title).toString(),
                ),
              ),
            ],
          ),
          if (subtitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                subtitle,
                style: const TextStyle(color: Color(0xFF8B949E), fontSize: 13),
              ),
            ),
          if (imageUrl.isNotEmpty && renderType != 'story_scene')
            Builder(
              builder: (_) {
                final resolvedImgUrl = imageUrl.startsWith('http')
                    ? imageUrl
                    : '${widget.apiBaseUrl}$imageUrl';
                final isSvg = resolvedImgUrl.toLowerCase().split('?').first.endsWith('.svg');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: isSvg
                        ? SvgPicture.network(
                            resolvedImgUrl,
                            height: 150,
                            width: double.infinity,
                            fit: BoxFit.contain,
                            placeholderBuilder: (_) => const SizedBox(
                              height: 150,
                              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                            ),
                          )
                        : Image.network(
                            resolvedImgUrl,
                            height: 150,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                  ),
                );
              },
            ),
          if (question.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                question,
                style: const TextStyle(
                  color: Color(0xFFE6EDF3),
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if ((item['category'] ?? '').toString() == 'puzzle' &&
              ((item['puzzleType'] ?? '').toString().toLowerCase() == 'jigsaw' ||
                  renderType == 'puzzle_jigsaw' ||
                  title.toLowerCase().contains('jigsaw')) &&
              imageUrl.isNotEmpty)
            _JigsawSwapBubble(
              imageUrl: imageUrl.startsWith('http')
                  ? imageUrl
                  : '${widget.apiBaseUrl}$imageUrl',
              onSolved: () {
                _triggerFireworks(3);
                _persistMessage('kid', '🧩 Solved Jigsaw: $title (+3 ⭐)', starsDelta: 3);
                _speakAndAppend('Shabash Champ! Jigsaw solve kar diya! +3 ⭐ mile!');
                Future.delayed(const Duration(milliseconds: 1200), () {
                  if (mounted) _loadNextItem();
                });
              },
            )
          else if ((item['category'] ?? '').toString() == 'instrument') ...[
            InstrumentPadBubble(
              item: item,
              onPlayNote: (note) => _speakNeural(note),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () {
                _triggerFireworks(rewardStars);
                _persistMessage('kid', '🎹 Played Instrument: $title (+$rewardStars ⭐)', starsDelta: rewardStars);
                _loadNextItem();
              },
              child: Text('Done Playing (+$rewardStars ⭐) 👉'),
            ),
          ] else if ((item['category'] ?? '').toString() == 'video' ||
              (item['bubbleType'] ?? '').toString() == 'video_player')
            VideoPlayerBubble(
              videoUrl: () {
                final rawUrl = (item['videoUrl'] ?? '').toString().trim();
                final safeUrl = (rawUrl.isEmpty ||
                        rawUrl.contains('commondatastorage.googleapis.com'))
                    ? '/kids-media/videos/vid_solar_system.mp4'
                    : rawUrl;
                return safeUrl.startsWith('http')
                    ? safeUrl
                    : '${widget.apiBaseUrl}$safeUrl';
              }(),
              onVideoStarted: () {
                _audioPlayer.stop();
                _tts.stop();
              },
              onVideoCompleted: () {
                _triggerFireworks(3);
                _persistMessage('kid', '🎬 Watched Video: $title (+3 ⭐)', starsDelta: 3);
                _speakAndAppend('Wah Champ! Video kaisa laga? +3 ⭐ mile!');
                Future.delayed(const Duration(seconds: 2), () {
                  if (mounted) _loadNextItem();
                });
              },
            )
          else if (renderType == 'puzzle_sequence') ...[
            Builder(
              builder: (_) {
                final slides = (item['slides'] as List?) ?? (item['sequenceSteps'] as List?) ?? const [];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (slides.isNotEmpty)
                      ...slides.asMap().entries.map((entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1F2937),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFF58A6FF)),
                              ),
                              child: Text(
                                '#${entry.key + 1}  ${entry.value is Map ? (entry.value['label'] ?? entry.value['text'] ?? entry.value.toString()) : entry.value.toString()}',
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                              ),
                            ),
                          )),
                    const SizedBox(height: 8),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2EA043),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        _triggerFireworks(rewardStars);
                        _persistMessage('kid', '🧩 Completed Sequence: $title (+$rewardStars ⭐)', starsDelta: rewardStars);
                        _speakAndAppend('Shabash Champ! Sahi order mein laga diya! +$rewardStars ⭐ mile!');
                        _loadNextItem();
                      },
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: Text('Done (+$rewardStars ⭐) 👉'),
                    ),
                  ],
                );
              },
            ),
          ] else if (renderType == 'story_scene')
            _buildStoryScenes(idx, msg, item)
          else if (renderType == 'yes_no_card') ...[
            Builder(
              builder: (_) {
                final yesLabel = (item['yesLabel'] ?? 'YES').toString();
                final noLabel = (item['noLabel'] ?? 'NO').toString();
                final correctIsYes = item['correctIsYes'] != false;
                final expectedLabel = answer.isNotEmpty ? answer : (correctIsYes ? yesLabel : noLabel);
                return Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2EA043),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: answered
                            ? null
                            : () => _onQuizOptionTap(idx, yesLabel, expectedLabel),
                        icon: const Icon(Icons.thumb_up_alt_rounded, size: 18),
                        label: Text(yesLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDA3633),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: answered
                            ? null
                            : () => _onQuizOptionTap(idx, noLabel, expectedLabel),
                        icon: const Icon(Icons.thumb_down_alt_rounded, size: 18),
                        label: Text(noLabel, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                );
              },
            ),
          ]
          else if (renderType == 'drawing_card')
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF3A0CA3), Color(0xFF4361EE)],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (((item['regions'] as List?) ?? []).isNotEmpty && idx % 2 == 0)
                    _TapToFillDrawingBubble(
                      regions: ((item['regions'] as List?) ?? [])
                          .map((e) => (e['partName'] ?? 'Part').toString())
                          .toList(),
                      rewardStars: rewardStars,
                      onDone: (snapB64) => _submitChatDrawing(
                        item: item,
                        title: title,
                        mode: 'tap_fill',
                        starsEarned: rewardStars,
                        snapshotBase64: snapB64,
                      ),
                    )
                  else ...[
                    _MiniDrawingCanvas(
                      onDone: (snapB64) => _submitChatDrawing(
                        item: item,
                        title: title,
                        mode: 'blank_free_draw',
                        starsEarned: rewardStars,
                        snapshotBase64: snapB64,
                      ),
                      rewardStars: rewardStars,
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AllDrawingsScreen(
                                userId: widget.userId,
                                apiBaseUrl: widget.apiBaseUrl,
                                onSelectDrawing: (card) {
                                  _appendBubble({
                                    'sender': 'ai',
                                    'type': 'study_card',
                                    'item': card,
                                    'text': (card['title'] ?? 'Drawing Sketch').toString(),
                                    'answered': false,
                                    'sceneIndex': 0,
                                    'riddleRevealed': false,
                                  }, persist: false);
                                  final v = (card['voiceText'] ?? '').toString();
                                  if (v.isNotEmpty) _speakNeural(v);
                                },
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.palette_rounded, size: 15, color: Color(0xFFF472B6)),
                        label: const Text(
                          '🎨 All Sketches',
                          style: TextStyle(color: Color(0xFFF472B6), fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            )
          else if (renderType == 'quote_or_rhyme')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E293B), Color(0xFF334155)],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF38BDF8)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '✨ $subtitle',
                    style: const TextStyle(
                      color: Colors.white,
                      fontStyle: FontStyle.italic,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () {
                      _triggerFireworks(rewardStars);
                      _persistMessage('kid', '🎶 Completed: $title (+$rewardStars ⭐)', starsDelta: rewardStars);
                      _loadNextItem();
                    },
                    child: Text('Next (+$rewardStars ⭐) 👉'),
                  ),
                ],
              ),
            )
          else if (renderType == 'riddle_reveal') ...[
            if (!riddleRevealed)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7209B7),
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final list = List<Map<String, dynamic>>.from(_messages.value);
                  list[idx] = {...msg, 'riddleRevealed': true};
                  _messages.value = list;
                  _triggerFireworks(rewardStars);
                  _persistMessage('kid', '💡 Revealed Riddle: $title (+$rewardStars ⭐)', starsDelta: rewardStars);
                  final speakText = explanation.isNotEmpty ? explanation : answer;
                  if (speakText.isNotEmpty) _speakNeural(speakText);
                },
                icon: const Icon(Icons.lightbulb_outline, size: 18),
                label: const Text('Tap to Reveal Answer!'),
              )
            else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2937),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF80ED99)),
                ),
                child: Text(
                  '💡 $answer${explanation.isNotEmpty ? '\n$explanation' : ''}',
                  style: const TextStyle(color: Color(0xFF80ED99), fontSize: 13.5),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => _loadNextItem(),
                child: const Text('Next 👉'),
              ),
            ],
          ] else if (options.isNotEmpty) ...[
            if (hint.isNotEmpty && !answered)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '💡 Hint: $hint',
                  style: const TextStyle(color: Color(0xFFFFD166), fontSize: 12),
                ),
              ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.3,
              children: options.asMap().entries.map((entry) {
                final optIdx = entry.key;
                final opt = entry.value;
                final label = opt['label'] ?? '';
                final isChosen = msg['chosen'] == label;
                final isCorrectOpt = answer.isNotEmpty && label.trim().toLowerCase() == answer.trim().toLowerCase();
                const optionGradients = [
                  [Color(0xFF1D4ED8), Color(0xFF3B82F6)],
                  [Color(0xFF6D28D9), Color(0xFF8B5CF6)],
                  [Color(0xFFC2410C), Color(0xFFF97316)],
                  [Color(0xFF0F766E), Color(0xFF14B8A6)],
                ];
                const optionBorders = [
                  Color(0xFF60A5FA),
                  Color(0xFFA78BFA),
                  Color(0xFFFDBA74),
                  Color(0xFF5EEAD4),
                ];
                const optionLetters = ['A', 'B', 'C', 'D'];
                final grad = optionGradients[optIdx % optionGradients.length];
                final defaultBorder = optionBorders[optIdx % optionBorders.length];

                final List<Color> activeGrad;
                final Color borderColor;
                if (answered) {
                  if (isChosen) {
                    activeGrad = isCorrectOpt
                        ? const [Color(0xFF15803D), Color(0xFF2EA043)]
                        : const [Color(0xFFB91C1C), Color(0xFFDA3633)];
                    borderColor = isCorrectOpt ? const Color(0xFF4ADE80) : const Color(0xFFF87171);
                  } else if (isCorrectOpt) {
                    activeGrad = const [Color(0xFF166534), Color(0xFF22C55E)];
                    borderColor = const Color(0xFF4ADE80);
                  } else {
                    activeGrad = const [Color(0xFF1E293B), Color(0xFF1E293B)];
                    borderColor = const Color(0xFF334155);
                  }
                } else {
                  activeGrad = grad;
                  borderColor = defaultBorder;
                }

                final badge = optIdx < optionLetters.length ? optionLetters[optIdx] : '${optIdx + 1}';
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: answered ? null : () => _onQuizOptionTap(idx, label, answer),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: activeGrad,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor, width: 1.5),
                        boxShadow: answered
                            ? null
                            : [
                                BoxShadow(
                                  color: activeGrad.first.withOpacity(0.55),
                                  offset: const Offset(0, 3),
                                  blurRadius: 0,
                                ),
                              ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.25),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              answered && isCorrectOpt
                                  ? '✓'
                                  : (answered && isChosen && !isCorrectOpt ? '✕' : badge),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ] else if ((item['category'] ?? '').toString() == 'calendar' ||
              (item['category'] ?? '').toString() == 'clock_lesson' ||
              (item['category'] ?? '').toString() == 'reading_word') ...[
            Builder(
              builder: (_) {
                final cat = (item['category'] ?? '').toString();
                final accent = cat == 'clock_lesson'
                    ? const Color(0xFFFFD166)
                    : (cat == 'calendar' ? const Color(0xFF58A6FF) : const Color(0xFF80ED99));
                final icon = cat == 'clock_lesson' ? '🕒' : (cat == 'calendar' ? '📅' : '🔤');
                final label = cat == 'clock_lesson'
                    ? 'Time Lesson'
                    : (cat == 'calendar' ? 'Calendar Explorer' : 'Phonics Word');
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F2937),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accent),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$icon $label', style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                          if ((item['subtitle'] ?? '').toString().trim().isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text((item['subtitle'] ?? '').toString(), style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                          ],
                          if ((item['phoneticTip'] ?? '').toString().trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('💡 ${(item['phoneticTip'] ?? '').toString()}', style: const TextStyle(color: Color(0xFFFFD166), fontSize: 12, fontWeight: FontWeight.w600)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        if (cat == 'reading_word') ...[
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isListening ? const Color(0xFFFF4D6D) : const Color(0xFF2563EB),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _toggleMicListening,
                            icon: Icon(_isListening ? Icons.mic : Icons.mic_none_rounded, size: 16),
                            label: Text(_isListening ? '🎙️ Sun rahi hoon — bolo!' : '🎙️ Auto-Mic Ready'),
                          ),
                          const SizedBox(width: 8),
                        ],
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2EA043), foregroundColor: Colors.white),
                          onPressed: () {
                            _triggerFireworks(rewardStars);
                            _persistMessage('kid', '$icon Learned $label: $title (+$rewardStars ⭐)', starsDelta: rewardStars);
                            _advanceAfterCompletion();
                          },
                          icon: const Icon(Icons.check_circle_outline, size: 16),
                          label: Text('Got it! (+$rewardStars ⭐)'),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ] else ...[
            Builder(
              builder: (_) {
                final unlocked = msg['spokenUnlocked'] == true;
                final kw = _extractSpeakKeyword(item);
                if (!unlocked) {
                  return Row(
                    children: [
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isListening ? const Color(0xFFFF4D6D) : const Color(0xFF4F46E5),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _toggleMicListening,
                        icon: Icon(_isListening ? Icons.mic : Icons.mic_none_rounded, size: 18),
                        label: Text(_isListening ? '🎙️ Sun rahi hoon — Bolo "$kw"' : '🎙️ Auto-Mic Ready ("$kw")'),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Bolo — main sun rahi hoon!',
                        style: TextStyle(color: Color(0xFF8B949E), fontSize: 11.5),
                      ),
                    ],
                  );
                }
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF238636),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        _triggerFireworks(rewardStars);
                        _persistMessage('kid', '✅ Completed Card: $title (+$rewardStars ⭐)', starsDelta: rewardStars);
                        _advanceAfterCompletion();
                      },
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: Text('Got it! (+$rewardStars ⭐)'),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Color(0xFF38BDF8)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _loadNextItem(),
                      child: const Text('Next 👉'),
                    ),
                  ],
                );
              },
            ),
          ],
          if ((item['id'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF21262D),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '📚 Source: ${(item['category'] ?? 'study')} • ${item['id']}',
                  style: const TextStyle(color: Color(0xFF8B949E), fontSize: 11),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _submitChatDrawing({
    required Map<String, dynamic> item,
    required String title,
    required String mode,
    required int starsEarned,
    String? snapshotBase64,
  }) async {
    _triggerFireworks(starsEarned);
    String snapUrl = '';
    try {
      final res = await http.post(
        Uri.parse('${widget.apiBaseUrl}/api/kids/drawing/submit'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userId': widget.userId,
          'sketchItemId': (item['id'] ?? '').toString(),
          'sketchTitle': title,
          'mode': mode,
          'source': 'chat',
          'stepsCompleted': 1,
          'totalSteps': ((item['regions'] as List?) ?? []).length.clamp(1, 20),
          'starsEarned': starsEarned,
          'snapshotBase64': snapshotBase64,
          'aiFeedback': 'Wah Artist Champ! Bahut sundar drawing aur colors! ⭐⭐',
        }),
      );
      if (res.statusCode == 200) {
        final d = jsonDecode(res.body) as Map<String, dynamic>;
        snapUrl = (d['snapshot_url'] ?? '').toString();
      }
    } catch (_) {}

    _appendBubble({
      'sender': 'kid',
      'source': 'chat',
      'type': 'drawing_submission',
      'text': '🎨 Drawing Completed: $title (+$starsEarned ⭐)',
      'payload': {
        'sketch_item_id': (item['id'] ?? '').toString(),
        'sketch_title': title,
        'mode': mode,
        'stars_earned': starsEarned,
        'snapshot_url': snapUrl,
        'ai_feedback': 'Wah Artist Champ! Bahut sundar drawing aur colors! ⭐⭐',
      },
    }, persist: false);
    _loadNextItem();
  }

  Widget _buildStoryScenes(
    int idx,
    Map<String, dynamic> msg,
    Map<String, dynamic> item,
  ) {
    final scenes = ((item['scenes'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final stage = (msg['storyStage'] ?? (scenes.isEmpty ? 'moral' : 'intro')).toString();
    final coverImg = (item['imageUrl'] ?? (scenes.isNotEmpty ? (scenes[0]['imageUrl'] ?? '') : '')).toString();
    final title = (item['title'] ?? 'Story').toString();
    final summary = (item['summary'] ?? item['subtitle'] ?? '').toString().trim();
    final moral = (item['moral'] ?? 'Hamesha sach bolo aur sabki madad karo!').toString().trim();
    final rewardStars = item['rewardStars'] is int ? item['rewardStars'] as int : 3;

    // Stage 1: Main Cover + Story Intro + Start Story button (1 image only)
    if (stage == 'intro') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (coverImg.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  coverImg.startsWith('http') ? coverImg : '${widget.apiBaseUrl}$coverImg',
                  height: 155,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          Text(
            summary.isNotEmpty ? summary : 'Chalo "$title" ki ek mazedar kahani sunte hain!',
            style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 13.5, height: 1.4),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              final list = List<Map<String, dynamic>>.from(_messages.value);
              list[idx] = {...msg, 'storyStage': scenes.isNotEmpty ? 'scenes' : 'moral', 'sceneIndex': 0};
              _messages.value = list;
              if (scenes.isNotEmpty) {
                final firstNar = (scenes[0]['narrationHi'] ?? scenes[0]['narrationEn'] ?? scenes[0]['narration'] ?? '').toString();
                if (firstNar.isNotEmpty) _speakNeural(firstNar);
              }
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('📖 Start Story ▶'),
          ),
        ],
      );
    }

    // Stage 3: Moral Card after Scene 3 / last scene
    if (stage == 'moral' || scenes.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF3B2F0B), Color(0xFF1E1B4B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFBBF24), width: 1.3),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '🌟 Moral of the Story (Seekh)',
                  style: TextStyle(color: Color(0xFFFDE047), fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
                const SizedBox(height: 6),
                Text(
                  moral,
                  style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF238636),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                _triggerFireworks(rewardStars);
                _persistMessage(
                  'kid',
                  '📖 Completed Story: $title (+$rewardStars ⭐)',
                  starsDelta: rewardStars,
                  msgType: 'story_card',
                  payloadJson: jsonEncode({'title': title, 'moral': moral, 'scenes': scenes, 'completed': true}),
                );
                _advanceAfterCompletion();
              },
              icon: const Icon(Icons.star_rounded, size: 18),
              label: Text('Next 👉 (+$rewardStars ⭐)'),
            ),
          ),
        ],
      );
    }

    // Stage 2: Scene 1 .. N (only current scene image, no cover duplicate)
    final sceneIdx = (msg['sceneIndex'] is int ? msg['sceneIndex'] as int : 0)
        .clamp(0, scenes.length - 1);
    final scene = scenes[sceneIdx];
    final sceneImg = (scene['imageUrl'] ?? '').toString();
    final sceneTitle = (scene['sceneTitle'] ?? '').toString().trim();
    final narration = (scene['narrationHi'] ??
            scene['narrationEn'] ??
            scene['narration'] ??
            scene['textHi'] ??
            scene['textEn'] ??
            scene['text'] ??
            '')
        .toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sceneImg.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                sceneImg.startsWith('http')
                    ? sceneImg
                    : '${widget.apiBaseUrl}$sceneImg',
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        Text(
          'Scene ${sceneIdx + 1} / ${scenes.length}${sceneTitle.isNotEmpty ? ' • $sceneTitle' : ''}',
          style: const TextStyle(color: Color(0xFF58A6FF), fontSize: 12, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          narration,
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () {
                final list = List<Map<String, dynamic>>.from(_messages.value);
                if (sceneIdx > 0) {
                  list[idx] = {...msg, 'sceneIndex': sceneIdx - 1};
                } else {
                  list[idx] = {...msg, 'storyStage': 'intro'};
                }
                _messages.value = list;
              },
              child: Text(sceneIdx > 0 ? '◀ Prev' : '◀ Cover'),
            ),
            ElevatedButton(
              onPressed: () {
                final list = List<Map<String, dynamic>>.from(_messages.value);
                if (sceneIdx + 1 < scenes.length) {
                  list[idx] = {...msg, 'sceneIndex': sceneIdx + 1};
                  _messages.value = list;
                  final nextNarration = (scenes[sceneIdx + 1]['narrationHi'] ??
                          scenes[sceneIdx + 1]['narrationEn'] ??
                          scenes[sceneIdx + 1]['narration'] ??
                          '')
                      .toString();
                  if (nextNarration.isNotEmpty) _speakNeural(nextNarration);
                } else {
                  list[idx] = {...msg, 'storyStage': 'moral'};
                  _messages.value = list;
                  _speakNeural('Moral of the story: $moral');
                }
              },
              child: Text(
                sceneIdx + 1 < scenes.length ? 'Next ▶' : '🌟 Moral Dekhein ▶',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickChips() {
    if (!widget.isPuruvaAi) {
      const gifts = [
        ('🌸 Flower', '🌸 Sent you a Flower!'),
        ('🎉 Greetings', '🎉 Warm Greetings!'),
        ('⭐ Star', '⭐ Sent you a Gold Star!'),
        ('🍫 Chocolate', '🍫 Yummy Chocolate for you!'),
        ('🎈 Balloon', '🎈 Happy Balloon!'),
        ('❓ 5-Q Quiz', '__quiz__'),
      ];
      return SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          itemCount: gifts.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final (label, payload) = gifts[i];
            return ActionChip(
              backgroundColor: const Color(0xFF21262D),
              label: Text(label, style: const TextStyle(color: Colors.white)),
              onPressed: () {
                if (payload == '__quiz__') {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => FriendQuizBuilderSheet(
                      apiBaseUrl: widget.apiBaseUrl,
                      userId: widget.userId,
                      onSendQuiz: (quizSet) {
                        _appendBubble({
                          'sender': 'kid',
                          'type': 'friend_quiz',
                          'quiz': quizSet,
                        }, persist: false);
                        _persistMessage('kid', '❓ Sent 5-Question Friendship Quiz!');
                      },
                    ),
                  );
                } else {
                  _appendBubble({'sender': 'kid', 'type': 'text', 'text': payload});
                }
              },
            );
          },
        ),
      );
    }

    final rawChips = _dynamicQuickChips.isNotEmpty
        ? _dynamicQuickChips.map((c) => (c['label'] ?? '', c['value'] ?? '')).toList()
        : const [
            ('🎯 Quiz', 'Quiz khelein'),
            ('📖 Story', 'Kahani sunao'),
            ('🧩 Puzzle', 'Puzzle khelein'),
            ('🎁 Mystery', 'mystery'),
          ];
    final chips = rawChips.take(4).toList();
    return SizedBox(
      height: 42,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: List.generate(chips.length, (i) {
            final (label, query) = chips[i];
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < chips.length - 1 ? 6 : 0),
                child: GestureDetector(
                  onTap: () {
                    final ql = query.toLowerCase();
                    if (ql == 'next') {
                      _loadNextItem();
                    } else if (ql == 'mystery') {
                      _loadMysteryBox();
                    } else if (ql == 'quiz khelein' || ql == 'quiz') {
                      _loadNextItem(category: 'quiz');
                    } else if (ql == 'kahani sunao' || ql == 'story') {
                      _loadNextItem(category: 'story');
                    } else if (ql == 'puzzle khelein' || ql == 'puzzle') {
                      _loadNextItem(category: 'puzzle');
                    } else {
                      _handleUserText(query);
                    }
                  },
                  child: Container(
                    height: 34,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF21262D),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF30363D)),
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        color: const Color(0xFF161B22),
        child: Row(
          children: [
            IconButton(
              icon: Icon(
                _isListening ? Icons.mic : Icons.mic_none_rounded,
                color: _isListening ? const Color(0xFFFF4D6D) : const Color(0xFF8B949E),
              ),
              onPressed: _toggleMicListening,
            ),
            Expanded(
              child: TextField(
                controller: _inputCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Type lion, apple, puzzle...',
                  hintStyle: const TextStyle(color: Color(0xFF8B949E)),
                  filled: true,
                  fillColor: const Color(0xFF0D1117),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: _handleUserText,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.send_rounded, color: Color(0xFF58A6FF)),
              onPressed: () => _handleUserText(_inputCtrl.text),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniDrawingCanvas extends StatefulWidget {
  final Future<void> Function(String? snapshotBase64) onDone;
  final int rewardStars;

  const _MiniDrawingCanvas({required this.onDone, required this.rewardStars});

  @override
  State<_MiniDrawingCanvas> createState() => _MiniDrawingCanvasState();
}

class _MiniDrawingCanvasState extends State<_MiniDrawingCanvas> {
  final List<(Offset?, Color)> _strokes = [];
  final GlobalKey _boundaryKey = GlobalKey();
  Color _selectedColor = const Color(0xFFFFD166);
  bool _saving = false;

  static const _palette = [
    Color(0xFFFF4D6D),
    Color(0xFFFFD166),
    Color(0xFF4CC9F0),
    Color(0xFF06D6A0),
    Color(0xFF9D4EDD),
    Color(0xFFFFFFFF),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: _palette.map((c) {
            final isSel = _selectedColor == c;
            return GestureDetector(
              onTap: () => setState(() => _selectedColor = c),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSel ? Colors.white : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        RepaintBoundary(
          key: _boundaryKey,
          child: Container(
            height: 190,
            width: double.infinity,
            decoration: BoxDecoration(
              color: const Color(0xFF0D1117),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF58A6FF)),
            ),
            child: GestureDetector(
              onPanUpdate: (d) =>
                  setState(() => _strokes.add((d.localPosition, _selectedColor))),
              onPanEnd: (_) => setState(() => _strokes.add((null, _selectedColor))),
              child: CustomPaint(
                painter: _CanvasPainter(_strokes),
                child: _strokes.isEmpty
                    ? const Center(
                        child: Text(
                          '✏️ Ungli se yahan draw karo!',
                          style: TextStyle(color: Color(0xFF8B949E), fontSize: 12),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF06D6A0),
                  foregroundColor: Colors.black,
                ),
                onPressed: _saving
                    ? null
                    : () async {
                        setState(() => _saving = true);
                        String? b64;
                        try {
                          final boundary = _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
                          if (boundary != null) {
                            final img = await boundary.toImage(pixelRatio: 1.5);
                            final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
                            if (bytes != null) b64 = base64Encode(bytes.buffer.asUint8List());
                          }
                        } catch (_) {}
                        await widget.onDone(b64);
                        if (mounted) setState(() => _saving = false);
                      },
                icon: const Icon(Icons.brush_rounded, size: 18),
                label: Text(_saving ? 'Saving...' : 'Done Drawing! (+${widget.rewardStars} ⭐)'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white54),
              ),
              onPressed: () => setState(() => _strokes.clear()),
              child: const Text('Clear'),
            ),
          ],
        ),
      ],
    );
  }
}

class _CanvasPainter extends CustomPainter {
  final List<(Offset?, Color)> points;
  _CanvasPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < points.length - 1; i++) {
      final (p1, c1) = points[i];
      final (p2, _) = points[i + 1];
      if (p1 != null && p2 != null) {
        final p = Paint()
          ..color = c1
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(p1, p2, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasPainter oldDelegate) => true;
}

class _TapToFillDrawingBubble extends StatefulWidget {
  final List<String> regions;
  final int rewardStars;
  final Future<void> Function(String? snapshotBase64) onDone;

  const _TapToFillDrawingBubble({
    required this.regions,
    required this.rewardStars,
    required this.onDone,
  });

  @override
  State<_TapToFillDrawingBubble> createState() => _TapToFillDrawingBubbleState();
}

class _TapToFillDrawingBubbleState extends State<_TapToFillDrawingBubble> {
  final GlobalKey _boundaryKey = GlobalKey();
  Color _selectedColor = const Color(0xFFFFD166);
  final Map<int, Color> _filled = {};
  bool _saving = false;

  static const _palette = [
    Color(0xFFFF4D6D),
    Color(0xFFFFD166),
    Color(0xFF4CC9F0),
    Color(0xFF06D6A0),
    Color(0xFF9D4EDD),
    Color(0xFFFFFFFF),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '🎨 Color select karke parts par tap karo!',
          style: TextStyle(color: Color(0xFFFFD166), fontWeight: FontWeight.w700, fontSize: 12.5),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: _palette.map((c) {
            final isSel = _selectedColor == c;
            return GestureDetector(
              onTap: () => setState(() => _selectedColor = c),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: isSel ? Colors.white : Colors.transparent, width: 2.5),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        RepaintBoundary(
          key: _boundaryKey,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF0D1117),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(widget.regions.length, (i) {
                final fill = _filled[i];
                return GestureDetector(
                  onTap: () => setState(() => _filled[i] = _selectedColor),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: fill ?? const Color(0xFF161B22),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: fill != null ? Colors.white : const Color(0xFF58A6FF)),
                    ),
                    child: Text(
                      widget.regions[i],
                      style: TextStyle(
                        color: fill != null ? Colors.black : Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF06D6A0),
              foregroundColor: Colors.black,
            ),
            onPressed: _saving
                ? null
                : () async {
                    setState(() => _saving = true);
                    String? b64;
                    try {
                      final boundary = _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
                      if (boundary != null) {
                        final img = await boundary.toImage(pixelRatio: 1.5);
                        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
                        if (bytes != null) b64 = base64Encode(bytes.buffer.asUint8List());
                      }
                    } catch (_) {}
                    await widget.onDone(b64);
                    if (mounted) setState(() => _saving = false);
                  },
            icon: const Icon(Icons.check_circle_outline, size: 18),
            label: Text(_saving ? 'Saving...' : 'Done Coloring! (+${widget.rewardStars} ⭐)'),
          ),
        ),
      ],
    );
  }
}

class _JigsawSwapBubble extends StatefulWidget {
  final String imageUrl;
  final VoidCallback onSolved;

  const _JigsawSwapBubble({required this.imageUrl, required this.onSolved});

  @override
  State<_JigsawSwapBubble> createState() => _JigsawSwapBubbleState();
}

class _JigsawSwapBubbleState extends State<_JigsawSwapBubble> {
  List<int> _order = [1, 3, 0, 2];
  int? _selectedIdx;
  bool _solved = false;

  void _onTileTap(int idx) {
    if (_solved) return;
    if (_selectedIdx == null) {
      setState(() => _selectedIdx = idx);
      return;
    }
    if (_selectedIdx == idx) {
      setState(() => _selectedIdx = null);
      return;
    }
    setState(() {
      final tmp = _order[_selectedIdx!];
      _order[_selectedIdx!] = _order[idx];
      _order[idx] = tmp;
      _selectedIdx = null;
      if (_order[0] == 0 && _order[1] == 1 && _order[2] == 2 && _order[3] == 3) {
        _solved = true;
        widget.onSolved();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _solved ? '🎉 Jigsaw Solved!' : '👆 Kisi bhi 2 tukdon par tap karke swap karo:',
          style: TextStyle(
            color: _solved ? const Color(0xFF80ED99) : const Color(0xFFFFD166),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 1.35,
          ),
          itemBuilder: (_, idx) {
            final piece = _order[idx];
            final row = piece ~/ 2;
            final col = piece % 2;
            final isSel = _selectedIdx == idx;
            return GestureDetector(
              onTap: () => _onTileTap(idx),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: isSel ? const Color(0xFFFFD166) : const Color(0xFF30363D),
                    width: isSel ? 2.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: ClipRect(
                      child: Align(
                        alignment: Alignment(col == 0 ? -1.0 : 1.0, row == 0 ? -1.0 : 1.0),
                        widthFactor: 0.5,
                        heightFactor: 0.5,
                        child: Image.network(widget.imageUrl),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
