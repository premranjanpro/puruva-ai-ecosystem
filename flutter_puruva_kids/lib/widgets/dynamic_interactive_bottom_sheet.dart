import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';
import '../services/api_client.dart';
import '../services/kids_sheet_coordinator.dart';

String _resolveSheetImgUrl(String raw) {
  final t = raw.trim();
  if (t.startsWith('/')) return '${ApiClient.baseUrl}$t';
  return t;
}


/// Server-driven dynamic multimodal bottom sheet.
/// Renders media cards (monuments), categorized quizzes, games, news, and flashcards
/// based on declarative JSON payloads sent over LiveKit WebRTC DataChannel.
class DynamicInteractiveBottomSheet extends StatefulWidget {
  final Map<String, dynamic> sheetData;
  final Function(String optionId, String optionText)? onOptionSelected;
  final VoidCallback? onDismissed;
  final Stream<Map<String, dynamic>>? updateStream;
  final bool isEmbedded;

  const DynamicInteractiveBottomSheet({
    super.key,
    required this.sheetData,
    this.onOptionSelected,
    this.onDismissed,
    this.updateStream,
    this.isEmbedded = false,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> sheetData,
    Function(String optionId, String optionText)? onOptionSelected,
    VoidCallback? onDismissed,
    Stream<Map<String, dynamic>>? updateStream,
  }) {
    final sheetId = sheetData['sheet_id']?.toString() ?? 'dynamic_interactive';
    return KidsSheetCoordinator.instance.show(
      context: context,
      sheetId: sheetId,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (ctx) => DynamicInteractiveBottomSheet(
        sheetData: sheetData,
        onOptionSelected: onOptionSelected,
        onDismissed: onDismissed,
        updateStream: updateStream,
      ),
    );
  }

  @override
  State<DynamicInteractiveBottomSheet> createState() => _DynamicInteractiveBottomSheetState();
}

class _DynamicInteractiveBottomSheetState extends State<DynamicInteractiveBottomSheet>
    with SingleTickerProviderStateMixin {
  late AnimationController _progressController;
  int _remainingSeconds = 0;
  int _totalSeconds = 0;
  Timer? _countdownTimer;
  Timer? _autoDismissTimer;
  Timer? _inactivityTimer;

  String? _selectedOptionId;
  bool _hasAnswered = false;
  Map<String, dynamic>? _resultUpdate;
  StreamSubscription? _updateSubscription;
  final AudioPlayer _sfxPlayer = AudioPlayer();
  bool _isMuted = false;

  // Real-time story karaoke highlight state
  int _karaokeWordIndex = 0;
  Timer? _karaokeTimer;
  bool _isKaraokePlaying = true;
  List<String> _storyWords = [];

  // Interactive Video Player State
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _isVideoPlaying = false;
  bool _isVideoError = false;

  // India Places Explorer Carousel State
  int _activePlacePhotoIndex = 0;
  final PageController _placePageController = PageController();

  // Painting & Drawing State
  final List<Offset?> _paintPoints = [];
  final List<Color> _paintColors = [];
  final List<double> _paintWidths = [];
  Color _currentPaintColor = const Color(0xff3b82f6);
  double _currentStrokeWidth = 4.0;
  bool _isPaintingSubmitted = false;

  // Visual Image Quiz State
  String? _selectedQuizOption;
  bool _isQuizAnswered = false;

  // Jigsaw Puzzle State
  int? _selectedPuzzleTileIndex;
  bool _isPuzzleSolved = false;

  @override
  void didUpdateWidget(DynamicInteractiveBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldData = oldWidget.sheetData;
    final newData = widget.sheetData;
    if (oldData['sheet_id'] != newData['sheet_id'] ||
        oldData['image_url'] != newData['image_url'] ||
        oldData['question'] != newData['question'] ||
        oldData['title'] != newData['title'] ||
        oldData['correct_answer'] != newData['correct_answer']) {
      setState(() {
        _selectedOptionId = null;
        _hasAnswered = false;
        _resultUpdate = null;
        _selectedQuizOption = null;
        _isQuizAnswered = false;
        _selectedPuzzleTileIndex = null;
        _isPuzzleSolved = false;
        _activeStoryScreenIndex = 0;
        _karaokeWordIndex = 0;
        _isPaintingSubmitted = false;
        _paintPoints.clear();
        _paintColors.clear();
        _paintWidths.clear();
      });
      _karaokeTimer?.cancel();
      _storyAutoPlayTimer?.cancel();
      _inactivityTimer?.cancel();
    }
  }

  @override
  void initState() {
    super.initState();

    // Configure AudioPlayer to never steal Android audio focus from WebRTC call audio!
    try {
      AudioPlayer.global.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.assistanceSonification,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.ambient,
          options: const {AVAudioSessionOptions.mixWithOthers},
        ),
      ));
    } catch (_) {}

    final comp = widget.sheetData['component']?.toString() ?? '';
    final isGame = comp == 'tic_tac_toe' ||
        comp == 'memory_match' ||
        comp == 'photo_memory_game' ||
        comp == 'jigsaw_puzzle' ||
        comp == 'topic_preference';

    // Keep interactive bottom sheets persistently open while Puruva speaks & the child learns
    // (no unexpected timer dismissal while reading/answering!)
    _inactivityTimer?.cancel();

    // Initialize Video Player if component is video_player or media_player
    if (comp == 'video_player' || comp == 'media_player') {
      _initVideoPlayer();
    }

    // Initialize story, habit, or story_scene karaoke
    if (comp == 'story' || comp == 'good_bad_habit' || comp == 'story_scene') {
      final karaokeData = (widget.sheetData['karaoke'] as Map<String, dynamic>?) ??
          (widget.sheetData['story'] as Map<String, dynamic>?) ??
          (widget.sheetData['story_scene'] as Map<String, dynamic>?);
      final rawWords = karaokeData?['words'] as List?;
      if (rawWords != null && rawWords.isNotEmpty) {
        _storyWords = rawWords.map((e) => e.toString()).toList();
      } else {
        final paragraphs = (karaokeData?['paragraphs'] as List?)?.cast<dynamic>() ?? [];
        final fullText = paragraphs.isNotEmpty
            ? paragraphs.map((e) => e.toString()).join(' ')
            : (karaokeData?['text']?.toString() ?? karaokeData?['lyrics']?.toString() ?? '');
        _storyWords = fullText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      }

      if (_storyWords.isNotEmpty) {
        _startKaraokeTimer();
      }
    }


    // Check countdown or auto-dismiss
    final countdown = widget.sheetData['countdown'] as Map<String, dynamic>?;
    final autoDismissSec = widget.sheetData['auto_dismiss_seconds'] as int? ?? 0;

    if (countdown != null) {
      _totalSeconds = countdown['total_seconds'] as int? ?? 10;
      _remainingSeconds = _totalSeconds;
    } else if (autoDismissSec > 0 && !isGame) {
      _totalSeconds = autoDismissSec;
      _remainingSeconds = _totalSeconds;
    }

    if (_totalSeconds > 0) {
      _progressController = AnimationController(
        vsync: this,
        duration: Duration(seconds: _totalSeconds),
      )..forward();

      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        if (_remainingSeconds > 1) {
          setState(() => _remainingSeconds--);
        } else {
          setState(() => _remainingSeconds = 0);
          t.cancel();
        }
      });
    } else {
      _progressController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1),
      );
    }

    // Auto-dismiss after designated seconds only for quick banners or quiz evaluations
    final isPersistentActivity = isGame ||
        comp == 'story' ||
        comp == 'story_scene' ||
        comp == 'video_player' ||
        comp == 'media_player' ||
        comp == 'flashcard' ||
        comp == 'places_gallery' ||
        comp == 'places_tour' ||
        comp == 'family_photo' ||
        comp == 'capture_photo' ||
        comp == 'hindi_varnamala' ||
        comp == 'maths_table' ||
        comp == 'learning_card_interactive' ||
        comp == 'painting_canvas' ||
        comp == 'letter_tracing' ||
        comp == 'visual_image_quiz' ||
        comp == 'good_bad_habit';

    if (autoDismissSec > 0 && !isPersistentActivity) {
      _autoDismissTimer = Timer(Duration(seconds: autoDismissSec), () {
        if (mounted && Navigator.canPop(context)) {
          Navigator.pop(context);
          widget.onDismissed?.call();
        }
      });
    }

    // Initial SFX
    final gam = widget.sheetData['gamification'] as Map<String, dynamic>?;
    final initSfx = gam?['sfx']?.toString();
    if (initSfx != null && initSfx.isNotEmpty) {
      _triggerSfx(initSfx);
    }

    // Listen to real-time updates from AI agent
    if (widget.updateStream != null) {
      _updateSubscription = widget.updateStream!.listen((update) {
        if (!mounted) return;
        final action = update['action']?.toString() ?? update['type']?.toString() ?? '';
        if (action == 'auto_select_option' || action == 'interactive_sheet_update') {
          final selOpt = update['selected_option']?.toString() ?? update['selected_answer']?.toString() ?? '';
          final selIdx = update['option_index'] as int?;
          if (selOpt.isNotEmpty || selIdx != null) {
            _handleAutoSelectVoiceOption(selOpt, selIdx);
          }
        }
        final currentComp = widget.sheetData['component']?.toString() ?? '';
        final isCurrGame = currentComp == 'tic_tac_toe' ||
            currentComp == 'memory_match' ||
            currentComp == 'photo_memory_game' ||
            currentComp == 'jigsaw_puzzle' ||
            currentComp == 'topic_preference';
        final newGam = update['gamification'] as Map<String, dynamic>?;
        if (newGam?['sfx'] != null) {
          _triggerSfx(newGam!['sfx'].toString());
        }
        setState(() {
          _resultUpdate = update;
          if (newGam != null) {
            widget.sheetData['gamification'] = newGam;
          }
          if (update['place'] != null) {
            widget.sheetData['place'] = update['place'];
            _activePlacePhotoIndex = 0;
            if (_placePageController.hasClients) {
              _placePageController.jumpToPage(0);
            }
          }
          if (update['story_scene'] != null) {
            final sc = update['story_scene'] as Map<String, dynamic>;
            final activeStoryTitle = (widget.sheetData['story'] is Map ? widget.sheetData['story']['title'] : widget.sheetData['title'])?.toString().toLowerCase() ?? '';
            final incomingTitle = (sc['story_title'] ?? sc['title'])?.toString().toLowerCase() ?? '';
            // Guard: ignore stale scene updates from a different story
            if (incomingTitle.isEmpty || activeStoryTitle.isEmpty || incomingTitle == activeStoryTitle) {
              widget.sheetData['story_scene'] = sc;
              final scNum = (sc['scene_num'] as num?)?.toInt();
              if (scNum != null && scNum > 0) {
                _activeStoryScreenIndex = scNum - 1;
              }
              final text = sc['text']?.toString() ?? sc['speech']?.toString() ?? '';
              if (text.isNotEmpty) {
                _storyWords = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
                _karaokeWordIndex = 0;
                _startKaraokeTimer();
              }
            }
          }
          if (update['story'] != null) {
            widget.sheetData['story'] = update['story'];
            _activeStoryScreenIndex = 0;
            _karaokeWordIndex = 0;
            _karaokeTimer?.cancel();
          }
          if (update['media'] != null) {
            widget.sheetData['media'] = update['media'];
          }
          if (update['alphabet_card'] != null) {
            widget.sheetData['alphabet_card'] = update['alphabet_card'];
          }
          if (update['puzzle'] != null) {
            final prevPuzzle = (widget.sheetData['puzzle'] as Map<String, dynamic>?) ?? {};
            final nextPuzzle = Map<String, dynamic>.from(update['puzzle'] as Map);
            widget.sheetData['puzzle'] = {...prevPuzzle, ...nextPuzzle};
            if (nextPuzzle['is_solved'] == true) {
              _isPuzzleSolved = true;
            }
          }
          if (update['current_topic'] != null) {
            widget.sheetData['current_topic'] = update['current_topic'];
          }
          if (update['suggested_topic'] != null) {
            widget.sheetData['suggested_topic'] = update['suggested_topic'];
          }
          if (isCurrGame) {
            _hasAnswered = false; // Allow next moves!
            if (update['game_data'] != null) {
              final prevGame = (widget.sheetData['game_data'] as Map<String, dynamic>?) ?? {};
              final nextGame = Map<String, dynamic>.from(update['game_data'] as Map);
              widget.sheetData['game_data'] = {...prevGame, ...nextGame};
            }
          } else {
            _hasAnswered = true;
          }
        });

        // Close after 3 seconds of showing evaluation ONLY for quiz evaluation
        if (currentComp == 'quiz' && update['is_correct'] != null) {
          Future.delayed(const Duration(milliseconds: 3200), () {
            if (mounted && Navigator.canPop(context)) {
              Navigator.pop(context);
              widget.onDismissed?.call();
            }
          });
        }
      });
    }
  }

  void _triggerSfx(String sfx) {
    try {
      if (sfx == 'celebration_fanfare' || sfx == 'level_up' || sfx == 'match_chime' || sfx == 'note_chime') {
        HapticFeedback.heavyImpact();
        if (!_isMuted) {
          _sfxPlayer.stop().then((_) {
            _sfxPlayer.play(AssetSource('sounds/call_connect.mp3'));
          });
        }
      } else if (sfx == 'game_pop') {
        HapticFeedback.lightImpact();
      }
    } catch (_) {}
  }

  void _startKaraokeTimer() {
    _karaokeTimer?.cancel();
    _karaokeTimer = Timer.periodic(const Duration(milliseconds: 270), (timer) {
      if (!mounted) return;
      if (_karaokeWordIndex < _storyWords.length - 1) {
        setState(() {
          _karaokeWordIndex++;
        });
      } else {
        timer.cancel();
      }
    });
  }

  void _toggleKaraoke() {
    setState(() {
      _isKaraokePlaying = !_isKaraokePlaying;
      if (_isKaraokePlaying) {
        _startKaraokeTimer();
      } else {
        _karaokeTimer?.cancel();
      }
    });
  }

  void _restartKaraoke() {
    setState(() {
      _karaokeWordIndex = 0;
      _isKaraokePlaying = true;
      _startKaraokeTimer();
    });
  }

  void _initVideoPlayer() {
    final videoData = (widget.sheetData['video'] as Map<String, dynamic>?) ??
        (widget.sheetData['media'] as Map<String, dynamic>?);
    final videoUrl = videoData?['video_url']?.toString() ??
        widget.sheetData['video_url']?.toString() ?? '';

    if (videoUrl.isNotEmpty) {
      try {
        _videoController = VideoPlayerController.networkUrl(Uri.parse(videoUrl))
          ..initialize().then((_) {
            if (!mounted) return;
            setState(() {
              _isVideoInitialized = true;
              _isVideoPlaying = true;
            });
            _videoController?.play();
            _videoController?.setLooping(true);
          }).catchError((error) {
            debugPrint("Error initializing video: $error");
            if (!mounted) return;
            setState(() {
              _isVideoError = true;
            });
          });

        _videoController?.addListener(() {
          if (!mounted || _videoController == null) return;
          final isPlaying = _videoController!.value.isPlaying;
          if (isPlaying != _isVideoPlaying) {
            setState(() => _isVideoPlaying = isPlaying);
          }
        });
      } catch (e) {
        debugPrint("VideoPlayer setup exception: $e");
        setState(() => _isVideoError = true);
      }
    }
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    _placePageController.dispose();
    _videoController?.dispose();
    _progressController.dispose();
    _countdownTimer?.cancel();
    _autoDismissTimer?.cancel();
    _karaokeTimer?.cancel();
    _updateSubscription?.cancel();
    _sfxPlayer.dispose();
    super.dispose();
  }


  void _handleAutoSelectVoiceOption(String selOpt, int? selIdx) {
    if (_isQuizAnswered) return;
    final correctAns = widget.sheetData['correct_answer']?.toString() ?? '';
    final rawOptions = (widget.sheetData['options'] as List? ?? []).map((e) => e.toString()).toList();

    String? matchedOpt;
    if (selIdx != null && selIdx >= 0 && selIdx < rawOptions.length) {
      matchedOpt = rawOptions[selIdx];
    } else if (selOpt.isNotEmpty) {
      final targetLower = selOpt.toLowerCase().trim();
      for (final opt in rawOptions) {
        final optLower = opt.toLowerCase();
        if (optLower == targetLower ||
            optLower.contains(targetLower) ||
            targetLower.contains(optLower)) {
          matchedOpt = opt;
          break;
        }
      }
    }

    if (matchedOpt != null) {
      HapticFeedback.lightImpact();
      final correct = matchedOpt.toLowerCase() == correctAns.toLowerCase() ||
          correctAns.toLowerCase().contains(matchedOpt.toLowerCase()) ||
          matchedOpt.toLowerCase().contains(correctAns.toLowerCase());

      setState(() {
        _selectedQuizOption = matchedOpt;
        _selectedOptionId = matchedOpt;
        if (correct) {
          _isQuizAnswered = true;
          _hasAnswered = true;
          _inactivityTimer?.cancel();
          Timer(const Duration(milliseconds: 2600), () {
            if (!mounted) return;
            if (!widget.isEmbedded && Navigator.canPop(context)) {
              Navigator.pop(context);
            }
            widget.onDismissed?.call();
          });
        } else {
          _isQuizAnswered = false;
        }
      });

      _triggerSfx(correct ? 'celebration_fanfare' : 'button_click');
      widget.onOptionSelected?.call(matchedOpt, matchedOpt);
    }
  }

  void _handleOptionTap(String optId, String optLabel) {
    final comp = widget.sheetData['component']?.toString() ?? '';
    final isGame = comp == 'tic_tac_toe' ||
        comp == 'memory_match' ||
        comp == 'photo_memory_game' ||
        comp == 'jigsaw_puzzle' ||
        comp == 'topic_preference';
    if (!isGame && _hasAnswered) return;
    setState(() {
      _selectedOptionId = optId;
      if (!isGame) _hasAnswered = true;
    });

    widget.onOptionSelected?.call(optId, optLabel);
  }

  @override
  Widget build(BuildContext context) {
    final comp = widget.sheetData['component']?.toString() ?? 'banner';
    final title = widget.sheetData['title']?.toString() ?? '';
    final subtitle = widget.sheetData['subtitle']?.toString() ?? '';
    final badge = widget.sheetData['badge']?.toString() ?? '';

    // Check if bottom sheet contains a visual image
    final bool hasVisualImage = (widget.sheetData['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['media']?['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['hindi_reading']?['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['english_reading']?['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['science_concept']?['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['country_explorer']?['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['financial_smart']?['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['space_mission']?['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['story_scene']?['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['story']?['image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['good_habit']?['image_url']?.toString().isNotEmpty ?? false) ||
        (comp == 'visual_image_quiz') ||
        (comp == 'memory_match') ||
        (widget.sheetData['visual_image_url']?.toString().isNotEmpty ?? false) ||
        (widget.sheetData['has_image'] == true);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          constraints: widget.isEmbedded ? null : BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: widget.isEmbedded ? 12 : 18,
        vertical: widget.isEmbedded ? 10 : 14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xff120f26),
        borderRadius: widget.isEmbedded ? BorderRadius.circular(24) : const BorderRadius.vertical(top: Radius.circular(28)),
        border: widget.isEmbedded
            ? Border.all(color: const Color(0x337c3aed), width: 1.5)
            : const Border(top: BorderSide(color: Color(0x337c3aed), width: 1.5)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 32,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top row (badge, topics, mute, cross) - only shown in standalone modal (dashboard panel has top-left Back bar)
              if (!widget.isEmbedded && !hasVisualImage) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (badge.isNotEmpty) ...[
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xff8b5cf6), Color(0xffec4899)],
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  badge,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],

                          // Topics Quick Button
                          GestureDetector(
                            onTap: () => _showAllTopicsPicker(context),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xfff59e0b), Color(0xffec4899)],
                                ),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: const [
                                  BoxShadow(color: Color(0x44f59e0b), blurRadius: 6, offset: Offset(0, 2)),
                                ],
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('🎒', style: TextStyle(fontSize: 11)),
                                  SizedBox(width: 4),
                                  Text(
                                    'Topics',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Audio Toggle & Close button
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _isMuted = !_isMuted;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: _isMuted ? Colors.red.withOpacity(0.2) : Colors.white10,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _isMuted ? Icons.volume_off : Icons.volume_up,
                              color: _isMuted ? Colors.redAccent : Colors.white70,
                              size: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            if (!widget.isEmbedded && Navigator.canPop(context)) {
                              Navigator.pop(context);
                            }
                            widget.onDismissed?.call();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.white10,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, color: Colors.white70, size: 18),
                          ),
                        ),
                      ],
                    ),

                  ],
                ),
                const SizedBox(height: 12),
              ],

              // Title and Subtitle
              if (title.isNotEmpty) ...[
                Text(
                  title,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: widget.isEmbedded ? 17 : 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.2,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: const Color(0xffa78bfa),
                      fontSize: widget.isEmbedded ? 12.5 : 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                SizedBox(height: widget.isEmbedded ? 8 : 12),
              ],

              // Animated Countdown Progress Bar (if timer active)
              if (_totalSeconds > 0) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _remainingSeconds > 0 ? '⏱️ $_remainingSeconds sec remaining' : 'Time up!',
                      style: TextStyle(
                        color: _remainingSeconds <= 3 ? const Color(0xffef4444) : const Color(0xff34d399),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '$_totalSeconds s',
                      style: const TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: AnimatedBuilder(
                    animation: _progressController,
                    builder: (ctx, _) {
                      return LinearProgressIndicator(
                        value: 1.0 - _progressController.value,
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _remainingSeconds <= 3 ? const Color(0xffef4444) : const Color(0xff8b5cf6),
                        ),
                        minHeight: 5,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Polymorphic Component View
              if (comp == 'painting_canvas' || comp == 'letter_tracing')
                _buildPaintingCanvasView()
              else if (comp == 'visual_image_quiz')
                _buildVisualImageQuizView()
              else if (comp == 'video_player' || comp == 'media_player')
                _buildVideoPlayerView()
              else if (comp == 'musical_instrument')
                _buildMusicalInstrumentView()
              else if (comp == 'hindi_reading')
                _buildHindiReadingView()
              else if (comp == 'english_phonics')
                _buildEnglishPhonicsView()
              else if (comp == 'story' ||
                  (comp == 'story_scene' &&
                      ((((widget.sheetData['story'] as Map?)?['screens'] as List?)?.isNotEmpty ?? false) ||
                          (((widget.sheetData['story_scene'] as Map?)?['screens'] as List?)?.isNotEmpty ?? false))))
                _buildStoryView()
              else if (comp == 'story_scene')
                _buildMultiSceneStoryView()
              else if (comp == 'learning_card_interactive')
                _buildInteractiveLearningCardView()
              else if (comp == 'capture_photo')
                _buildCapturePhotoView()
              else if (comp == 'family_photo')
                _buildFamilyPhotoView()
              else if (comp == 'good_bad_habit')
                _buildGoodBadHabitView()
              else if (comp == 'tic_tac_toe')
                _buildTicTacToeView()
              else if (comp == 'memory_match')
                _buildMemoryMatchView()
              else if (comp == 'photo_memory_game')
                _buildPhotoMemoryView()
              else if (comp == 'jigsaw_puzzle')
                _buildJigsawPuzzleView()
              else if (comp == 'slide_order_puzzle')
                _buildSlideOrderPuzzleView()
              else if (comp == 'topic_preference')
                _buildTopicPreferenceView()
              else if (comp == 'maths_table')
                _buildMathsTableView()
              else if (comp == 'hindi_varnamala')
                _buildHindiVarnamalaView()
              else if (comp == 'places_gallery' || comp == 'places_tour')
                _buildPlacesGalleryView()
              else if (comp == 'media_card')
                _buildMediaCardView()
              else if (comp == 'quiz' || comp == 'game')
                _buildQuizOrGameView()
              else if (comp == 'news')
                _buildNewsView()
              else if (comp == 'flashcard')
                _buildFlashcardView()
              else
                _buildDefaultBannerView(),


              _buildActionBar(),

              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    ),
        if (!widget.isEmbedded)
          Positioned(
            top: -48,
            left: 12,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: Colors.white),
                onPressed: () => Navigator.of(context).maybePop(),
                tooltip: 'Back',
              ),
            ),
          ),
      ],
    );
  }

  // 0. Interactive Video Player View (Cartoons, Rhymes, Animated Stories, Science)
  Widget _buildVideoPlayerView() {
    final videoData = (widget.sheetData['video'] as Map<String, dynamic>?) ??
        (widget.sheetData['media'] as Map<String, dynamic>?);
    final posterUrl = videoData?['poster_url']?.toString() ?? widget.sheetData['poster_url']?.toString() ?? '';
    final duration = videoData?['duration']?.toString() ?? '';
    final moral = videoData?['moral']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Video Container with Neon Glow & Rounded Aspect Ratio
        Container(
          height: 220,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xff8b5cf6), width: 1.5),
            boxShadow: const [
              BoxShadow(color: Color(0x558b5cf6), blurRadius: 18, offset: Offset(0, 4)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_isVideoInitialized && _videoController != null && !_isVideoError)
                SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: _videoController!.value.size.width > 0 ? _videoController!.value.size.width : 16,
                      height: _videoController!.value.size.height > 0 ? _videoController!.value.size.height : 9,
                      child: VideoPlayer(_videoController!),
                    ),
                  ),
                )
              else if (posterUrl.isNotEmpty)
                Image.network(
                  posterUrl,
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xff1f1b3d),
                    alignment: Alignment.center,
                    child: const Icon(Icons.movie_creation_rounded, color: Colors.white38, size: 52),
                  ),
                )
              else
                Container(
                  color: const Color(0xff1f1b3d),
                  alignment: Alignment.center,
                  child: const Icon(Icons.play_circle_fill_rounded, color: Color(0xff8b5cf6), size: 64),
                ),

              // Buffering indicator
              if (!_isVideoInitialized && !_isVideoError)
                Container(
                  color: Colors.black45,
                  padding: const EdgeInsets.all(12),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Color(0xff8b5cf6), strokeWidth: 3),
                      SizedBox(height: 10),
                      Text("Video Load Ho Raha Hai...", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),

              // Play / Pause Overlay Button
              if (_isVideoInitialized && !_isVideoError)
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (_videoController!.value.isPlaying) {
                      _videoController!.pause();
                    } else {
                      _videoController!.play();
                    }
                  },
                  child: AnimatedOpacity(
                    opacity: _isVideoPlaying ? 0.0 : 0.9,
                    duration: const Duration(milliseconds: 250),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white70, width: 2),
                      ),
                      child: Icon(
                        _isVideoPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
                ),

              // Error banner
              if (_isVideoError)
                Container(
                  color: Colors.black87,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.wifi_off_rounded, color: Colors.orangeAccent, size: 36),
                      SizedBox(height: 6),
                      Text("Video stream unavailable offline", style: TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),

              // Video duration pill & live badge at top
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black87.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                      const SizedBox(width: 5),
                      const Text("HD VIDEO", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),

              if (duration.isNotEmpty)
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black87.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(duration, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Video Progress & Volume bar
        if (_isVideoInitialized && _videoController != null)
          Row(
            children: [
              IconButton(
                icon: Icon(
                  _videoController!.value.volume > 0 ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  color: const Color(0xffa78bfa),
                  size: 22,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  final currentVol = _videoController!.value.volume;
                  _videoController!.setVolume(currentVol > 0 ? 0.0 : 1.0);
                  setState(() {});
                },
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: VideoProgressIndicator(
                    _videoController!,
                    allowScrubbing: true,
                    colors: const VideoProgressColors(
                      playedColor: Color(0xffec4899),
                      bufferedColor: Color(0x448b5cf6),
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: Icon(
                  _isVideoPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                  color: const Color(0xff8b5cf6),
                  size: 26,
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  if (_videoController!.value.isPlaying) {
                    _videoController!.pause();
                  } else {
                    _videoController!.play();
                  }
                },
              ),
            ],
          ),

        if (moral.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x2210b981),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x5510b981)),
            ),
            child: Row(
              children: [
                const Text("🌟", style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    moral,
                    style: const TextStyle(color: Color(0xffa7f3d0), fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 10),
      ],
    );
  }

  // 1. High-Resolution Media Card View (Monuments: Taj Mahal, India Gate, etc.)
  Widget _buildMediaCardView() {
    final media = widget.sheetData['media'] as Map<String, dynamic>?;
    final imgUrl = media?['image_url']?.toString() ?? '';
    final caption = media?['caption']?.toString() ?? '';
    final quickFacts = (widget.sheetData['quick_facts'] as List?)?.cast<String>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Image.network(
                  imgUrl,
                  height: 190,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, err, stack) => Container(
                    height: 170,
                    color: const Color(0xff1f1b3d),
                    alignment: Alignment.center,
                    child: const Icon(Icons.photo_library_rounded, color: Colors.white38, size: 48),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xdd000000)],
                      ),
                    ),
                    child: Text(
                      caption,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Quick Facts Pills
        if (quickFacts.isNotEmpty) ...[
          const Text(
            'KEY HIGHLIGHTS',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          ...quickFacts.map((fact) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, color: Color(0xff34d399), size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        fact,
                        style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.3),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ],
    );
  }

  // 2. Interactive Age-Adaptive Quiz & Mini-Games View
  Widget _buildQuizOrGameView() {
    final input = widget.sheetData['interactive_input'] as Map<String, dynamic>?;
    final question = input?['question']?.toString() ?? '';
    final options = (input?['options'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final correctOpt = input?['correct_option']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (question.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xff1c183b),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x338b5cf6)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('❓', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    question,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 4 Options Cards (A, B, C, D)
        ...options.map((opt) {
          final optId = opt['id']?.toString() ?? '';
          final optLabel = opt['label']?.toString() ?? '';
          final isSelected = _selectedOptionId == optId;
          final isCorrect = _hasAnswered && optId.toLowerCase() == correctOpt.toLowerCase();
          final isWrongSelected = _hasAnswered && isSelected && !isCorrect;

          Color cardBg = const Color(0xff181533);
          Color borderCol = const Color(0x1a8b5cf6);
          Widget? statusIcon;

          if (isCorrect) {
            cardBg = const Color(0x3310b981);
            borderCol = const Color(0xff10b981);
            statusIcon = const Icon(Icons.check_circle_rounded, color: Color(0xff34d399), size: 20);
          } else if (isWrongSelected) {
            cardBg = const Color(0x33ef4444);
            borderCol = const Color(0xffef4444);
            statusIcon = const Icon(Icons.cancel_rounded, color: Color(0xfff87171), size: 20);
          } else if (isSelected) {
            cardBg = const Color(0x338b5cf6);
            borderCol = const Color(0xff8b5cf6);
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => _handleOptionTap(optId, optLabel),
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol, width: 1.4),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xff2a2456),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        optId,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        optLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (statusIcon != null) statusIcon,
                  ],
                ),
              ),
            ),
          );
        }),

        if (_resultUpdate != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _resultUpdate!['is_correct'] == true
                  ? const Color(0x2610b981)
                  : const Color(0x26ef4444),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _resultUpdate!['is_correct'] == true
                    ? const Color(0xff10b981)
                    : const Color(0xffef4444),
              ),
            ),
            child: Row(
              children: [
                Text(
                  _resultUpdate!['is_correct'] == true
                      ? '🎉 Sahi Jawab! (+10 pts)'
                      : '💡 Sahi Jawab: ${_resultUpdate!['correct_option'] ?? ''}',
                  style: TextStyle(
                    color: _resultUpdate!['is_correct'] == true
                        ? const Color(0xff34d399)
                        : const Color(0xfff87171),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                if (_resultUpdate!['score'] != null)
                  Text(
                    'Score: ${_resultUpdate!['score']}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 3. Today's News View
  Widget _buildNewsView() {
    final headlines = (widget.sheetData['quick_facts'] as List?)?.cast<String>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...headlines.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xff1c183b),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x268b5cf6)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.newspaper_rounded, color: Color(0xff60a5fa), size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            )),
      ],
    );
  }

  // 4. Alphabet Learning & Kids Phonics Flashcard View
  Widget _buildFlashcardView() {
    final alphaData = (widget.sheetData['alphabet_card'] as Map<String, dynamic>?) ??
        (widget.sheetData['card'] as Map<String, dynamic>?);
    if (alphaData != null && alphaData.containsKey('letter')) {
      return _buildAlphabetCardView(alphaData);
    }

    final media = widget.sheetData['media'] as Map<String, dynamic>?;
    final imgUrl = media?['image_url']?.toString() ?? '';
    final caption = media?['caption']?.toString() ?? '';
    final quickFacts = (widget.sheetData['quick_facts'] as List?)?.cast<String>() ?? [];

    return Column(
      children: [
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.network(
              imgUrl,
              height: 160,
              width: 160,
              fit: BoxFit.cover,
              errorBuilder: (ctx, err, stack) => const Icon(Icons.image, size: 80, color: Colors.white24),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (caption.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xff2d255f),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              caption,
              style: const TextStyle(color: Color(0xff38bdf8), fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),

        const SizedBox(height: 10),

        ...quickFacts.map((fact) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                fact,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            )),
      ],
    );
  }

  // 4.1 Rich Phonics Alphabet Flashcard View (A to Z)
  Widget _buildAlphabetCardView(Map<String, dynamic> alphaData) {
    final letter = alphaData['char']?.toString() ?? alphaData['letter']?.toString() ?? 'A';
    final word = alphaData['word']?.toString() ?? 'Apple';
    final hindiWord = alphaData['hindi_word']?.toString() ?? alphaData['hindi_meaning']?.toString() ?? '';
    final phonics = alphaData['phonics']?.toString() ?? '';
    final funFact = alphaData['fun_fact']?.toString() ?? '';
    final rawImgUrl = alphaData['image_url']?.toString() ?? '';
    final imgUrl = _resolveSheetImgUrl(rawImgUrl);
    final rawSpelling = (alphaData['spelling'] as List?)?.map((e) => e.toString()).toList() ??
        (alphaData['spelling_letters'] as List?)?.map((e) => e.toString()).toList() ??
        [];
    final cleanTokens = rawSpelling
        .where((c) => c.trim().isNotEmpty && c.trim() != '/' && !c.toLowerCase().contains('http') && c.length <= 2)
        .toList();
    final List<String> spelling = (cleanTokens.isNotEmpty && !rawSpelling.any((c) => c.toLowerCase().contains('http')))
        ? (cleanTokens.length > 9 ? word.split('/').first.trim().replaceAll(' ', '').toUpperCase().split('') : cleanTokens)
        : word.split('/').first.trim().replaceAll(' ', '').toUpperCase().split('');
    final emoji = alphaData['emoji']?.toString() ?? '✨';
    final hexStr = alphaData['color_hex']?.toString() ?? alphaData['theme_color']?.toString() ?? '#8B5CF6';
    final nextLetter = alphaData['next_letter']?.toString() ?? '';
    final prevLetter = alphaData['prev_letter']?.toString() ?? '';

    Color themeColor = const Color(0xff8b5cf6);
    try {
      if (hexStr.startsWith('#')) {
        themeColor = Color(int.parse('0xff${hexStr.replaceFirst('#', '')}'));
      }
    } catch (_) {}

    return Column(
      children: [
        // Top Letter & Phonics Header Row
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [themeColor.withOpacity(0.35), const Color(0xff1f1738)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: themeColor.withOpacity(0.5)),
          ),
          child: Row(
            children: [
              // Glowing Letter Badge
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: themeColor,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(color: themeColor.withOpacity(0.6), blurRadius: 10, offset: const Offset(0, 3)),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  letter,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Word & Hindi Meaning
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '$emoji for $word',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                if (hindiWord.isNotEmpty)
                                  TextSpan(
                                    text: '  ($hindiWord)',
                                    style: const TextStyle(
                                      color: Color(0xfffef08a),
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (phonics.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '🔊 $phonics',
                        style: const TextStyle(
                          color: Color(0xff38bdf8),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // High-res Image Card
        if (imgUrl.isNotEmpty) ...[
          Container(
            height: 190,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: themeColor.withOpacity(0.4), width: 1.5),
              boxShadow: [
                BoxShadow(color: themeColor.withOpacity(0.2), blurRadius: 12, offset: const Offset(0, 4)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.network(
                imgUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xff231742),
                  alignment: Alignment.center,
                  child: Text(emoji, style: const TextStyle(fontSize: 54)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Spelling Letter Bubbles: [A] [P] [P] [L] [E] (Wrap prevents right overflow!)
        if (spelling.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              runSpacing: 5,
              children: [
                const Text('📝', style: TextStyle(fontSize: 14)),
                ...spelling.map((char) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [themeColor, themeColor.withOpacity(0.8)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(color: themeColor.withOpacity(0.3), blurRadius: 4),
                        ],
                      ),
                      child: Text(
                        char,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Fun Fact Card
        if (funFact.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff451a03), Color(0xff78350f)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xfff59e0b).withOpacity(0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💡', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    funFact,
                    style: const TextStyle(color: Color(0xfffef08a), fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Previous and Next Letter Buttons
        Row(
          children: [
            if (prevLetter.isNotEmpty)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    widget.onOptionSelected?.call('alphabet_$prevLetter', 'Letter $prevLetter');
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: Text('⬅️ Letter $prevLetter', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            if (prevLetter.isNotEmpty && nextLetter.isNotEmpty)
              const SizedBox(width: 10),
            if (nextLetter.isNotEmpty)
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    _triggerSfx('match_chime');
                    widget.onOptionSelected?.call('alphabet_$nextLetter', 'Letter $nextLetter');
                  },
                  icon: const Text('✨', style: TextStyle(fontSize: 14)),
                  label: Text('Letter $nextLetter ➡️', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: themeColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  // 4.2 Interactive India Kids Travel Multi-Image Landmark Explorer
  Widget _buildPlacesGalleryView() {
    final pData = (widget.sheetData['place'] as Map<String, dynamic>?) ?? {};
    final name = pData['name']?.toString() ?? widget.sheetData['title']?.toString() ?? 'India Explorer';
    final city = pData['city']?.toString() ?? '';
    final state = pData['state']?.toString() ?? '';
    final category = pData['category']?.toString() ?? 'Landmark';
    final rating = pData['rating']?.toString() ?? '4.9';
    final bestForKids = pData['best_for_kids']?.toString() ?? pData['kids_hook']?.toString() ?? '';
    final rawFacts = (pData['kids_facts'] as List?) ?? (widget.sheetData['quick_facts'] as List?) ?? [];
    final funFact = pData['fun_fact']?.toString() ?? (rawFacts.isNotEmpty ? rawFacts.first.toString() : '');
    final curiosityQ = pData['curiosity_question']?.toString() ?? '';
    final rawImages = (pData['images'] as List?) ??
        (pData['gallery_images'] as List?) ??
        (widget.sheetData['media']?['gallery_images'] as List?) ??
        [];
    final List<Map<String, dynamic>> images = [];
    for (final item in rawImages) {
      if (item is Map<String, dynamic>) {
        images.add(item);
      } else if (item != null) {
        images.add({'url': item.toString(), 'caption': name});
      }
    }
    if (images.isEmpty && widget.sheetData['media']?['image_url'] != null) {
      images.add({'url': widget.sheetData['media']['image_url'].toString(), 'caption': name});
    }

    final rawChips = (pData['action_chips'] as List?) ??
        (widget.sheetData['options'] as List?) ??
        [];
    final List<Map<String, dynamic>> actionChips = [];
    for (final chip in rawChips) {
      if (chip is Map<String, dynamic>) {
        actionChips.add(chip);
      } else if (chip != null) {
        actionChips.add({'id': chip.toString(), 'label': chip.toString()});
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category + City / State Badge & Rating
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xfff59e0b), Color(0xffec4899)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(color: Color(0x44f59e0b), blurRadius: 6, offset: Offset(0, 2)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('📍', style: TextStyle(fontSize: 12)),
                  const SizedBox(width: 4),
                  Text(
                    '$city, $state'.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star_rounded, color: Color(0xfffbbf24), size: 16),
                  const SizedBox(width: 3),
                  Text(
                    rating,
                    style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '($category)',
                    style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Multi-image Carousel with PageView
        if (images.isNotEmpty) ...[
          Container(
            height: 210,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 5)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _placePageController,
                    itemCount: images.length,
                    onPageChanged: (idx) {
                      HapticFeedback.selectionClick();
                      setState(() => _activePlacePhotoIndex = idx);
                    },
                    itemBuilder: (ctx, index) {
                      final imgItem = images[index];
                      final url = imgItem['url']?.toString() ?? '';
                      final caption = imgItem['caption']?.toString() ?? '';
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: const Color(0xff1f1738),
                              alignment: Alignment.center,
                              child: const Icon(Icons.photo_size_select_actual_rounded, color: Colors.white24, size: 52),
                            ),
                          ),
                          // Bottom gradient overlay with caption
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0x33000000), Color(0xd909071a)],
                              ),
                            ),
                          ),
                          if (caption.isNotEmpty)
                            Positioned(
                              bottom: 12,
                              left: 14,
                              right: 70,
                              child: Text(
                                caption,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      );
                    },
                  ),

                  // Photo index counter pill (e.g. 📸 1 / 4)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('📸', style: TextStyle(fontSize: 11)),
                          const SizedBox(width: 4),
                          Text(
                            '${_activePlacePhotoIndex + 1} / ${images.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Prev / Next arrow buttons if multiple photos
                  if (images.length > 1) ...[
                    if (_activePlacePhotoIndex > 0)
                      Positioned(
                        left: 8,
                        top: 85,
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _placePageController.previousPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 22),
                          ),
                        ),
                      ),
                    if (_activePlacePhotoIndex < images.length - 1)
                      Positioned(
                        right: 8,
                        top: 85,
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _placePageController.nextPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 22),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),

          // Dot indicator row
          if (images.length > 1) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(images.length, (idx) {
                final isSelected = idx == _activePlacePhotoIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: isSelected ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xfff59e0b) : Colors.white24,
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
          ],
          const SizedBox(height: 12),
        ],

        // Best for Kids Spotlight Card
        if (bestForKids.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff2d174d), Color(0xff1c1236)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xffec4899).withOpacity(0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🎡', style: TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BEST FOR KIDS / बच्चों के लिए खास',
                        style: TextStyle(
                          color: Color(0xfff472b6),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        bestForKids,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Fun Fact Card
        if (funFact.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff451a03), Color(0xff78350f)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xfff59e0b).withOpacity(0.5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💡', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'KIDS FUN FACT / मजेदार बात',
                        style: TextStyle(
                          color: Color(0xfffbbf24),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        funFact,
                        style: const TextStyle(
                          color: Color(0xfffef08a),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Curiosity Interactive Question Bubble
        if (curiosityQ.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xff1e1b4b),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xff6366f1).withOpacity(0.4)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('🤔', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        curiosityQ,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          _triggerSfx('match_chime');
                          widget.onOptionSelected?.call('place_visited_yes', 'हाँ, मैं गया हूँ!');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xff10b981),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('🙋‍♂️ हाँ, देखा है!', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          widget.onOptionSelected?.call('place_visited_no', 'नहीं, जाना चाहता हूँ!');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xff334155),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('🌟 जाना चाहता हूँ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Quick Action Chips (e.g. 🚂 Chhook Chhook, 🐅 Tiger Safari, etc.)
        if (actionChips.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: actionChips.map((chip) {
              final chipId = chip['id']?.toString() ?? chip['label']?.toString() ?? 'action';
              final chipLabel = chip['label']?.toString() ?? chipId;
              return ActionChip(
                backgroundColor: const Color(0xff231842),
                side: BorderSide(color: const Color(0xffa855f7).withOpacity(0.5)),
                label: Text(
                  chipLabel,
                  style: const TextStyle(color: Color(0xffe9d5ff), fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  widget.onOptionSelected?.call(chipId, chipLabel);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
        ],

        // Next Landmark Button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.mediumImpact();
              _triggerSfx('match_chime');
              widget.onOptionSelected?.call('next_place', 'अगला दर्शनीय स्थल ➡️');
            },
            icon: const Text('🗺️', style: TextStyle(fontSize: 16)),
            label: const Text(
              'अगला Place घूमें (Next Landmark ➡️)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff8b5cf6),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              elevation: 4,
            ),
          ),
        ),
      ],
    );
  }

  // 5. Default Banner View
  Widget _buildDefaultBannerView() {
    final facts = (widget.sheetData['quick_facts'] as List?)?.cast<String>() ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: facts
          .map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $f', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ))
          .toList(),
    );
  }

  // 6. Interactive Illustrated Story View with Real-time Word-by-Word Karaoke Highlight
  int _activeStoryScreenIndex = 0;
  Timer? _storyAutoPlayTimer;
  bool _isStoryAutoPlaying = true;

  void _ensureStoryAutoPlay(List<Map<String, dynamic>> screens) {
    if (screens.length <= 1 || !_isStoryAutoPlaying) {
      _storyAutoPlayTimer?.cancel();
      return;
    }
    if (_storyAutoPlayTimer != null && _storyAutoPlayTimer!.isActive) return;
    _storyAutoPlayTimer = Timer.periodic(const Duration(seconds: 7), (t) {
      if (!mounted || !_isStoryAutoPlaying) {
        t.cancel();
        return;
      }
      if (_activeStoryScreenIndex < screens.length - 1) {
        setState(() {
          _activeStoryScreenIndex++;
          final nextTxt = screens[_activeStoryScreenIndex]['text']?.toString() ?? '';
          _storyWords = nextTxt.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
          _karaokeWordIndex = 0;
        });
        final nextTxt = screens[_activeStoryScreenIndex]['text']?.toString() ?? '';
        widget.onOptionSelected?.call('story_screen_$_activeStoryScreenIndex', nextTxt);
      } else {
        t.cancel();
      }
    });
  }

  Widget _buildAnimatedStoryFrame(String imgUrl, String motion, int sceneIdx) {
    final bool isZoomIn = motion == 'zoom_in';
    final bool isZoomOut = motion == 'zoom_out';
    final bool isSlideLeft = motion == 'slide_left';
    final bool isSlideRight = motion == 'slide_right';

    final double frameH = widget.isEmbedded ? 128.0 : 190.0;
    final resolvedUrl = _resolveSheetImgUrl(imgUrl);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 550),
      transitionBuilder: (child, anim) {
        if (isSlideLeft || isSlideRight) {
          final beginOffset = isSlideLeft ? const Offset(1.0, 0.0) : const Offset(-1.0, 0.0);
          return SlideTransition(
            position: Tween<Offset>(begin: beginOffset, end: Offset.zero).animate(
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
            ),
            child: child,
          );
        }
        return FadeTransition(opacity: anim, child: child);
      },
      child: SizedBox(
        key: ValueKey('story_frame_${sceneIdx}_$resolvedUrl'),
        height: frameH,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          key: ValueKey('story_tween_${sceneIdx}_$motion'),
          tween: Tween<double>(
            begin: isZoomOut ? 1.14 : 1.0,
            end: isZoomIn ? 1.14 : 1.0,
          ),
          duration: const Duration(milliseconds: 4800),
          curve: Curves.easeInOut,
          builder: (ctx, scale, child) => Transform.scale(scale: scale, child: child),
          child: Image.network(
            resolvedUrl,
            height: frameH,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (ctx, err, stack) => Container(
              height: 170,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xff2e1065), Color(0xff4c1d95)]),
                borderRadius: BorderRadius.circular(20),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.auto_stories_rounded, color: Colors.amber, size: 48),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStoryView() {
    final media = widget.sheetData['media'] as Map<String, dynamic>?;
    final storyScene = widget.sheetData['story_scene'] as Map<String, dynamic>?;
    final story = (widget.sheetData['story'] as Map<String, dynamic>?) ?? storyScene;
    final rawScreens = (story?['screens'] as List?) ?? (storyScene?['screens'] as List?) ?? [];
    final screens = rawScreens.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    if (_activeStoryScreenIndex >= screens.length && screens.isNotEmpty) {
      _activeStoryScreenIndex = screens.length - 1;
    }
    _ensureStoryAutoPlay(screens);
    final activeScreen = screens.isNotEmpty ? screens[_activeStoryScreenIndex] : null;
    final activeMotion = activeScreen?['motion']?.toString() ?? storyScene?['motion']?.toString() ?? 'zoom_in';
    final isMoralScreen = activeScreen?['is_moral'] == true ||
        (screens.isNotEmpty && _activeStoryScreenIndex == screens.length - 1);

    final imgUrl = _resolveSheetImgUrl(activeScreen?['image_url']?.toString() ??
        media?['image_url']?.toString() ??
        storyScene?['image_url']?.toString() ??
        story?['image_url']?.toString() ??
        '');
    final caption = media?['caption']?.toString() ?? '';
    final moral = story?['moral']?.toString() ??
        (caption.startsWith('Seekh:') ? caption.replaceFirst('Seekh:', '').trim() : caption);

    final rawWords = (story?['highlighted_words'] as List?)?.cast<dynamic>() ?? [];
    final highlightedWords = rawWords.map((w) => w.toString().toLowerCase()).toSet();

    final storyTitle = activeScreen?['title']?.toString() ??
        story?['title']?.toString() ??
        storyScene?['scene_title']?.toString() ??
        widget.sheetData['title']?.toString() ??
        '📖 Moral Story';
    final storyText = activeScreen?['text']?.toString() ??
        storyScene?['text']?.toString() ??
        story?['text']?.toString() ??
        story?['speech']?.toString() ??
        widget.sheetData['speech_hint']?.toString() ??
        '';
    if (_storyWords.isEmpty && storyText.isNotEmpty) {
      _storyWords = storyText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (screens.length > 1) ...[
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isMoralScreen ? const Color(0x33f59e0b) : const Color(0x336366f1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isMoralScreen ? const Color(0xfff59e0b) : const Color(0xff818cf8)),
                ),
                child: Text(
                  isMoralScreen
                      ? '🌟 Moral of the Story (${_activeStoryScreenIndex + 1}/${screens.length})'
                      : '🎬 Scene ${_activeStoryScreenIndex + 1} / ${screens.length} • $activeMotion',
                  style: TextStyle(
                    color: isMoralScreen ? const Color(0xfffbbf24) : const Color(0xffc7d2fe),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: _isStoryAutoPlaying ? 'Pause Auto-Play' : 'Play Story',
                onPressed: () {
                  setState(() {
                    _isStoryAutoPlaying = !_isStoryAutoPlaying;
                    if (!_isStoryAutoPlaying) {
                      _storyAutoPlayTimer?.cancel();
                    } else {
                      _ensureStoryAutoPlay(screens);
                    }
                  });
                },
                icon: Icon(
                  _isStoryAutoPlaying ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                  color: Colors.amberAccent,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _activeStoryScreenIndex > 0
                    ? () {
                        setState(() => _activeStoryScreenIndex--);
                        final nextTxt = screens[_activeStoryScreenIndex]['text']?.toString() ?? '';
                        widget.onOptionSelected?.call('story_screen_$_activeStoryScreenIndex', nextTxt);
                      }
                    : null,
                icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _activeStoryScreenIndex < screens.length - 1
                    ? () {
                        setState(() => _activeStoryScreenIndex++);
                        final nextTxt = screens[_activeStoryScreenIndex]['text']?.toString() ?? '';
                        widget.onOptionSelected?.call('story_screen_$_activeStoryScreenIndex', nextTxt);
                      }
                    : null,
                icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        // Story Illustration Card with smooth Zoom / Slide / Fixed / GIF motion
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              if (imgUrl.isNotEmpty)
                _buildAnimatedStoryFrame(imgUrl, activeMotion, _activeStoryScreenIndex)
              else
                Container(
                  height: 150,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff1e1b4b), Color(0xff4338ca)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.auto_stories_rounded, color: Color(0xfffbbf24), size: 44),
                      const SizedBox(height: 6),
                      Text(
                        storyTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              if (moral.isNotEmpty)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xee09071a)],
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.star_rounded, color: Color(0xfff59e0b), size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Seekh: $moral',
                            style: const TextStyle(
                              color: Color(0xfffef08a),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Moral Banner
        if (moral.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0x33f59e0b), Color(0x2210b981)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x55f59e0b), width: 1.2),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🌟', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SEEKH / MORAL OF THE STORY',
                        style: TextStyle(
                          color: Color(0xfffbbf24),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        moral,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Live Karaoke Word-by-Word Narration Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff181238), Color(0xff23154d)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0x448b5cf6), width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x447c3aed),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Karaoke Controls Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Text('🎙️', style: TextStyle(fontSize: 16)),
                      const SizedBox(width: 8),
                      const Text(
                        'LIVE STORY READER',
                        style: TextStyle(
                          color: Color(0xff38bdf8),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xff10b981).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xff10b981), width: 0.8),
                        ),
                        child: const Text(
                          'KARAOKE',
                          style: TextStyle(
                            color: Color(0xff34d399),
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _toggleKaraoke,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            _isKaraokePlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: _restartKaraoke,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.replay_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Interactive Word Flow
              if (_storyWords.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  children: List.generate(_storyWords.length, (idx) {
                    final word = _storyWords[idx];
                    final cleanWord = word.replaceAll(RegExp(r'[^a-zA-Z\u0900-\u097F]'), '').toLowerCase();
                    final isCurrentWord = idx == _karaokeWordIndex;
                    final isPastWord = idx < _karaokeWordIndex;
                    final isSpecialVocab = highlightedWords.contains(cleanWord);

                    if (isCurrentWord) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xfff59e0b), Color(0xffd97706)],
                          ),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0xfff59e0b),
                              blurRadius: 12,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          word,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.2,
                          ),
                        ),
                      );
                    } else if (isPastWord) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                        child: Text(
                          word,
                          style: TextStyle(
                            color: isSpecialVocab ? const Color(0xff38bdf8) : Colors.white,
                            fontSize: 14,
                            fontWeight: isSpecialVocab ? FontWeight.w800 : FontWeight.w500,
                            decoration: isSpecialVocab ? TextDecoration.underline : TextDecoration.none,
                          ),
                        ),
                      );
                    } else {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                        child: Text(
                          word,
                          style: TextStyle(
                            color: isSpecialVocab ? const Color(0xffa5b4fc) : Colors.white38,
                            fontSize: 14,
                            fontWeight: isSpecialVocab ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      );
                    }
                  }),
                )
              else
                const Text(
                  'Kahani shuru ho rahi hai...',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
            ],
          ),
        ),

        // Full Readable Story Scene Text Card
        if (storyText.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0x331e1b4b), Color(0x44312e81)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x44818cf8)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.menu_book_rounded, color: Color(0xff38bdf8), size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        storyTitle.toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xff38bdf8),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  storyText,
                  style: const TextStyle(
                    color: Color(0xfff8fafc),
                    fontSize: 14.5,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 6b. Interactive Tic-Tac-Toe (Zero-Kaata / X & O)
  Widget _buildTicTacToeView() {
    final gameData = widget.sheetData['game_data'] as Map<String, dynamic>?;
    final board = (gameData?['board'] as List?)?.cast<dynamic>() ?? List.filled(9, '');
    final status = gameData?['status']?.toString() ?? 'playing';
    final commentary = gameData?['commentary']?.toString() ?? 'Apni chaal chalo!';
    final playerScore = gameData?['player_score']?.toString() ?? '0';
    final aiScore = gameData?['ai_score']?.toString() ?? '0';

    Color statusColor = const Color(0xff38bdf8);
    String statusTitle = 'Tumhari Baari • Tap any box!';
    if (status == 'player_won') {
      statusColor = const Color(0xff10b981);
      statusTitle = '🎉 Balle Balle! Tum Jeet Gaye!';
    } else if (status == 'ai_won') {
      statusColor = const Color(0xfff97316);
      statusTitle = '🤖 AI Jeet Gaya! Ek aur round khelo!';
    } else if (status == 'draw') {
      statusColor = const Color(0xffa855f7);
      statusTitle = '🤝 Zabardast! Match Draw!';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Scoreboard & Status Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xff1f1b42),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: statusColor.withOpacity(0.4)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    statusTitle,
                    style: TextStyle(color: statusColor, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Row(
                children: [
                  Text(
                    '🧒 $playerScore : 🤖 $aiScore',
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3x3 Interactive Grid
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xff120e2e),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0x337c3aed), width: 1.5),
          ),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: 9,
            itemBuilder: (ctx, index) {
              final cell = board.length > index ? board[index]?.toString() ?? '' : '';
              final isX = cell == 'X';
              final isO = cell == 'O';

              return GestureDetector(
                onTap: () {
                  if (cell.isEmpty && status == 'playing') {
                    _handleOptionTap(index.toString(), 'cell_$index');
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: cell.isEmpty
                        ? const Color(0xff1e1842)
                        : (isX ? const Color(0x280284c7) : const Color(0x28f97316)),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isX
                          ? const Color(0xff38bdf8)
                          : (isO ? const Color(0xfffb923c) : const Color(0x268b5cf6)),
                      width: cell.isNotEmpty ? 2.2 : 1.0,
                    ),
                    boxShadow: cell.isNotEmpty
                        ? [
                            BoxShadow(
                              color: isX ? const Color(0x4438bdf8) : const Color(0x44fb923c),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            )
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    isX ? '❌' : (isO ? '⭕' : ''),
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // Live Voice Commentary Bubble
        if (commentary.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0x336366f1), Color(0x228b5cf6)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x448b5cf6)),
            ),
            child: Row(
              children: [
                const Text('💬', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    commentary,
                    style: const TextStyle(
                      color: Color(0xffe0e7ff),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),

        // Reset / Play Again Button
        if (status != 'playing')
          Center(
            child: TextButton.icon(
              onPressed: () => _handleOptionTap('reset', 'Restart Game'),
              icon: const Icon(Icons.refresh_rounded, color: Color(0xff38bdf8)),
              label: const Text(
                'Play Another Round 🔄',
                style: TextStyle(color: Color(0xff38bdf8), fontWeight: FontWeight.bold),
              ),
            ),
          ),
      ],
    );
  }

  // 6c. Interactive Memory Match Game (Card Pair Flip)
  Widget _buildMemoryMatchView() {
    final gameData = widget.sheetData['game_data'] as Map<String, dynamic>?;
    final cards = (gameData?['cards'] as List?)?.cast<dynamic>() ?? [];
    final matchedPairs = gameData?['matched_pairs']?.toString() ?? '0';
    final totalPairs = gameData?['total_pairs']?.toString() ?? '3';
    final commentary = gameData?['commentary']?.toString() ?? '';
    final status = gameData?['status']?.toString() ?? 'playing';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Match progress bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xff1e173e),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Matched: $matchedPairs / $totalPairs Pairs',
                style: const TextStyle(color: Color(0xff34d399), fontSize: 13, fontWeight: FontWeight.bold),
              ),
              Text(
                status == 'won' ? '🏆 Champion!' : '🔍 Find the pairs',
                style: const TextStyle(color: Color(0xfffbbf24), fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Cards Grid (2x3)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.9,
          ),
          itemCount: cards.length,
          itemBuilder: (ctx, index) {
            final card = cards[index] as Map<String, dynamic>;
            final symbol = card['symbol']?.toString() ?? '❓';
            final isFlipped = card['is_flipped'] == true;
            final isMatched = card['is_matched'] == true;

            return GestureDetector(
              onTap: () {
                if (!isMatched && !isFlipped && status == 'playing') {
                  _handleOptionTap(index.toString(), 'card_$index');
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                decoration: BoxDecoration(
                  gradient: isMatched
                      ? const LinearGradient(colors: [Color(0xff065f46), Color(0xff047857)])
                      : (isFlipped
                          ? const LinearGradient(colors: [Color(0xff1e3a8a), Color(0xff1d4ed8)])
                          : const LinearGradient(colors: [Color(0xff312e81), Color(0xff4338ca)])),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isMatched
                        ? const Color(0xff10b981)
                        : (isFlipped ? const Color(0xff60a5fa) : const Color(0xff6366f1)),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isMatched ? const Color(0x5510b981) : const Color(0x336366f1),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  isFlipped || isMatched ? symbol : '⭐',
                  style: TextStyle(fontSize: isFlipped || isMatched ? 36 : 28),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // Commentary bubble
        if (commentary.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x228b5cf6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x448b5cf6)),
            ),
            child: Row(
              children: [
                const Text('🦁', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    commentary,
                    style: const TextStyle(color: Color(0xffe2e8f0), fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // 6c-1. Interactive Topic Preference Choice View (Continue vs Switch Topic)
  Widget _buildTopicPreferenceView() {
    final currTopic = (widget.sheetData['current_topic'] as Map<String, dynamic>?) ?? {};
    final nextTopic = (widget.sheetData['suggested_topic'] as Map<String, dynamic>?) ?? {};
    final currTitle = currTopic['title']?.toString() ?? 'Current Activity';
    final currIcon = currTopic['icon']?.toString() ?? '🌟';
    final nextTitle = nextTopic['title']?.toString() ?? 'New Adventure';
    final nextIcon = nextTopic['icon']?.toString() ?? '🚀';
    final topics = (widget.sheetData['topics'] as List?)?.cast<dynamic>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Question Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff3b0764), Color(0xff1e1b4b)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xffa855f7), width: 1.5),
            boxShadow: const [
              BoxShadow(color: Color(0x55a855f7), blurRadius: 16, offset: Offset(0, 4)),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: Color(0x33ec4899),
                  shape: BoxShape.circle,
                ),
                child: const Text('✨', style: TextStyle(fontSize: 26)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Aage kya seekhna hai?',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bolkar batao ya button dabao! 10s me auto-switch hoga.',
                      style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2 Primary Choice Action Cards
        Row(
          children: [
            // Option 1: Continue Current
            Expanded(
              child: GestureDetector(
                onTap: () {
                  _triggerSfx('game_pop');
                  _handleOptionTap('continue_topic', 'Continue $currTitle');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff065f46), Color(0xff059669)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xff34d399), width: 2),
                    boxShadow: const [
                      BoxShadow(color: Color(0x44059669), blurRadius: 10, offset: Offset(0, 3)),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(currIcon, style: const TextStyle(fontSize: 32)),
                      const SizedBox(height: 8),
                      const Text(
                        'Isi Ko Continue',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currTitle,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xffa7f3d0), fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Option 2: Switch to Next Topic
            Expanded(
              child: GestureDetector(
                onTap: () {
                  _triggerSfx('celebration_fanfare');
                  _handleOptionTap('change_topic', 'Change to $nextTitle');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff7c3aed), Color(0xffdb2777)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xfff472b6), width: 2),
                    boxShadow: const [
                      BoxShadow(color: Color(0x55db2777), blurRadius: 10, offset: Offset(0, 3)),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(nextIcon, style: const TextStyle(fontSize: 32)),
                      const SizedBox(height: 8),
                      const Text(
                        'Naya Topic',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        nextTitle,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xfffbcfe8), fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Quick Topic Jump Section
        if (topics.isNotEmpty) ...[
          const Text(
            'Ya direct koi bhi topic chuno:',
            style: TextStyle(color: Color(0xffa78bfa), fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: topics.map((t) {
                final tMap = t as Map<String, dynamic>;
                final tid = tMap['id']?.toString() ?? '';
                final tTitle = tMap['title']?.toString() ?? '';
                final tIcon = tMap['icon']?.toString() ?? '🌟';

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: Text(tIcon, style: const TextStyle(fontSize: 14)),
                    label: Text(
                      tTitle,
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                    backgroundColor: const Color(0xff1e173e),
                    side: const BorderSide(color: Color(0x448b5cf6)),
                    onPressed: () {
                      _triggerSfx('game_pop');
                      _handleOptionTap('topic_$tid', tTitle);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }

  // 6c-2. Interactive Jigsaw Photo Puzzle View (2x2 / 3x2 Drag & Tap-to-Swap)
  Widget _buildJigsawPuzzleView() {
    final pData = widget.sheetData['puzzle'] as Map<String, dynamic>?;
    final nameHindi = pData?['name_hindi']?.toString() ?? 'Janwar';
    final nameEnglish = pData?['name_english']?.toString() ?? 'Animal';
    final spelling = pData?['spelling']?.toString() ?? '';
    final imageUrl = pData?['image_url']?.toString() ?? '';
    final fact = pData?['fact']?.toString() ?? '';
    final rows = pData?['rows'] as int? ?? 2;
    final cols = pData?['cols'] as int? ?? 2;
    final tiles = (pData?['tiles'] as List?)?.cast<dynamic>() ?? [];
    final isSolved = _isPuzzleSolved || (pData?['is_solved'] == true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header & Full Image Hint Thumbnail
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xff1e173e),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x448b5cf6)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$nameHindi ($nameEnglish)',
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    if (spelling.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        spelling,
                        style: const TextStyle(color: Color(0xfffbbf24), fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      isSolved
                          ? '🎉 Wah! Puzzle jod diya! +2 Stars ⭐⭐'
                          : 'Do tukdon par tap karke unhe swap karo!',
                      style: TextStyle(
                        color: isSolved ? const Color(0xff34d399) : const Color(0xff94a3b8),
                        fontSize: 11.5,
                        fontWeight: isSolved ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Hint thumbnail
              if (imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    children: [
                      Image.network(imageUrl, width: 56, height: 56, fit: BoxFit.cover),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          color: Colors.black54,
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: const Text(
                            'Hint 👁️',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Solved Full Picture OR Interactive Shuffled Grid
        if (isSolved && imageUrl.isNotEmpty)
          Container(
            height: 220,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xff10b981), width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0x6610b981), blurRadius: 20, offset: Offset(0, 4)),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(imageUrl, fit: BoxFit.cover),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.transparent, Colors.black87],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    child: Text(
                      fact.isNotEmpty ? fact : 'Aapne poori tasveer bana li! ⭐⭐',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: cols == 2 ? 1.2 : 1.0,
            ),
            itemCount: tiles.length,
            itemBuilder: (ctx, index) {
              final tile = tiles[index] as Map<String, dynamic>;
              final tileId = tile['id'] as int? ?? index;
              final isSelected = _selectedPuzzleTileIndex == index;

              // Row/Col coordinates for 2x2 or 3x2 photo slices
              final tRow = tile['row'] as int? ?? (tileId ~/ cols);
              final tCol = tile['col'] as int? ?? (tileId % cols);

              return GestureDetector(
                onTap: () {
                  if (isSolved) return;
                  _triggerSfx('game_pop');
                  if (_selectedPuzzleTileIndex == null) {
                    setState(() => _selectedPuzzleTileIndex = index);
                  } else if (_selectedPuzzleTileIndex == index) {
                    setState(() => _selectedPuzzleTileIndex = null);
                  } else {
                    final firstIdx = _selectedPuzzleTileIndex!;
                    setState(() {
                      _selectedPuzzleTileIndex = null;
                      // Optimistic local swap for zero-latency instant feedback
                      final temp = tiles[firstIdx];
                      tiles[firstIdx] = tiles[index];
                      tiles[index] = temp;
                    });
                    _handleOptionTap('puzzle_swap_${firstIdx}_$index', 'swap');
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? const Color(0xfff59e0b) : const Color(0xff7c3aed),
                      width: isSelected ? 3.5 : 2.0,
                    ),
                    boxShadow: isSelected
                        ? const [BoxShadow(color: Color(0x88f59e0b), blurRadius: 12, offset: Offset(0, 2))]
                        : null,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (imageUrl.isNotEmpty)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final tileW = constraints.maxWidth;
                            final tileH = constraints.maxHeight;
                            return Stack(
                              clipBehavior: Clip.hardEdge,
                              children: [
                                Positioned(
                                  left: -tCol * tileW,
                                  top: -tRow * tileH,
                                  width: cols * tileW,
                                  height: rows * tileH,
                                  child: Image.network(imageUrl, fit: BoxFit.cover),
                                ),
                              ],
                            );
                          },
                        )
                      else
                        Container(
                          color: const Color(0xff312e81),
                          child: Center(
                            child: Text(
                              '🧩 ${tileId + 1}',
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      if (isSelected)
                        Container(
                          color: const Color(0x33f59e0b),
                          child: const Center(
                            child: Icon(Icons.touch_app, color: Colors.amber, size: 28),
                          ),
                        ),
                      Positioned(
                        top: 4,
                        left: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Piece ${index + 1}',
                            style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  // 4-Slide Sequence Order Puzzle (4 distinct Admin-configured images arranged in order 1 → 2 → 3 → 4)
  Widget _buildSlideOrderPuzzleView() {
    final pData = (widget.sheetData['slide_puzzle'] as Map<String, dynamic>?) ?? {};
    final slides = (pData['slides'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final isSolved = pData['is_solved'] == true || _isPuzzleSolved;
    final hint = pData['hint']?.toString() ?? '';
    final explanation = pData['explanation']?.toString() ?? 'Wah Champ! Chaaro slides bilkul sahi order mein hain!';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hint.isNotEmpty && !isSolved) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x2238bdf8),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x5538bdf8)),
            ),
            child: Text('💡 $hint', style: const TextStyle(color: Color(0xff7dd3fc), fontSize: 12, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 10),
        ],
        if (isSolved)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xff065f46), Color(0xff047857)]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xff10b981), width: 2),
            ),
            child: Row(
              children: [
                const Text('🏆', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(explanation, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.0,
            ),
            itemCount: slides.length,
            itemBuilder: (ctx, index) {
              final sl = slides[index];
              final imgUrl = sl['image_url']?.toString() ?? '';
              final label = sl['label']?.toString() ?? 'Slide ${index + 1}';
              final targetOrder = (sl['order'] as num?)?.toInt() ?? (index + 1);
              final isSelected = _selectedPuzzleTileIndex == index;
              final isCorrectSpot = targetOrder == index + 1;

              return GestureDetector(
                onTap: () {
                  if (isSolved) return;
                  _triggerSfx('game_pop');
                  if (_selectedPuzzleTileIndex == null) {
                    setState(() => _selectedPuzzleTileIndex = index);
                  } else if (_selectedPuzzleTileIndex == index) {
                    setState(() => _selectedPuzzleTileIndex = null);
                  } else {
                    final firstIdx = _selectedPuzzleTileIndex!;
                    setState(() {
                      _selectedPuzzleTileIndex = null;
                      final tmp = slides[firstIdx];
                      slides[firstIdx] = slides[index];
                      slides[index] = tmp;
                      bool solvedNow = true;
                      for (int i = 0; i < slides.length; i++) {
                        if ((slides[i]['order'] as num?)?.toInt() != i + 1) {
                          solvedNow = false;
                          break;
                        }
                      }
                      if (solvedNow) {
                        pData['is_solved'] = true;
                        _isPuzzleSolved = true;
                        _triggerSfx('celebration_fanfare');
                        widget.onOptionSelected?.call('slide_puzzle_solved', pData['title']?.toString() ?? 'Puzzle Solved');
                      }
                    });
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xfff59e0b)
                          : (isCorrectSpot ? const Color(0xff10b981) : const Color(0xff7c3aed)),
                      width: isSelected ? 3 : 2,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (imgUrl.isNotEmpty)
                              Image.network(
                                imgUrl,
                                key: ValueKey('slide_${index}_$imgUrl'),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Center(child: Text('🖼️', style: TextStyle(fontSize: 28))),
                              )
                            else
                              const Center(child: Text('🧩', style: TextStyle(fontSize: 28))),
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isCorrectSpot ? const Color(0xff059669) : Colors.black87,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Slot ${index + 1}${isCorrectSpot ? " ✓" : ""}',
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                        color: const Color(0xff181433),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  // 6c-3. Interactive Real Photo Memory Match Game (Real Animal HD Cards)
  Widget _buildPhotoMemoryView() {
    final gameData = widget.sheetData['game_data'] as Map<String, dynamic>?;
    final cards = (gameData?['cards'] as List?)?.cast<dynamic>() ?? [];
    final matchedPairs = gameData?['matched_pairs']?.toString() ?? '0';
    final totalPairs = gameData?['total_pairs']?.toString() ?? '3';
    final commentary = gameData?['commentary']?.toString() ?? '';
    final status = gameData?['status']?.toString() ?? 'playing';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Progress Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xff1e173e),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x448b5cf6)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Matched: $matchedPairs / $totalPairs Pairs',
                style: const TextStyle(color: Color(0xff34d399), fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  status == 'preview'
                      ? '👁️ Yaad rakho photo kahan hai!'
                      : (status == 'won' ? '🏆 Saare Match Kar Liye!' : '🔍 Do ek jaise photo dhoondho!'),
                  style: const TextStyle(color: Color(0xfffbbf24), fontSize: 12, fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3x2 Real Photo Cards Grid
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.85,
          ),
          itemCount: cards.length,
          itemBuilder: (ctx, index) {
            final card = cards[index] as Map<String, dynamic>;
            final cardIdx = card['card_index'] as int? ?? index;
            final isFlipped = card['is_flipped'] == true;
            final isMatched = card['is_matched'] == true;
            final imageUrl = card['image_url']?.toString() ?? '';
            final nameHindi = card['name_hindi']?.toString() ?? '';
            final nameEnglish = card['name_english']?.toString() ?? '';
            final emoji = card['emoji']?.toString() ?? '🦁';

            final showContent = isFlipped || isMatched || status == 'preview';

            return GestureDetector(
              onTap: () {
                if (!isMatched && !isFlipped && status == 'playing') {
                  _triggerSfx('game_pop');
                  setState(() => card['is_flipped'] = true);
                  _handleOptionTap('photo_card_$cardIdx', 'card_$nameEnglish');
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                decoration: BoxDecoration(
                  gradient: isMatched
                      ? const LinearGradient(colors: [Color(0xff065f46), Color(0xff047857)])
                      : (showContent
                          ? const LinearGradient(colors: [Color(0xff1e3a8a), Color(0xff1d4ed8)])
                          : const LinearGradient(colors: [Color(0xff312e81), Color(0xff4338ca)])),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isMatched
                        ? const Color(0xff10b981)
                        : (showContent ? const Color(0xff60a5fa) : const Color(0xff6366f1)),
                    width: isMatched ? 2.5 : 1.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isMatched
                          ? const Color(0x6610b981)
                          : (showContent ? const Color(0x6660a5fa) : const Color(0x336366f1)),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: showContent
                    ? Column(
                        children: [
                          Expanded(
                            child: imageUrl.isNotEmpty
                                ? Image.network(imageUrl, width: double.infinity, fit: BoxFit.cover)
                                : Center(child: Text(emoji, style: const TextStyle(fontSize: 32))),
                          ),
                          Container(
                            width: double.infinity,
                            color: Colors.black87,
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Text(
                              nameHindi.isNotEmpty ? nameHindi : nameEnglish,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isMatched ? const Color(0xff34d399) : Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      )
                    : const Center(
                        child: Text(
                          '❓',
                          style: TextStyle(fontSize: 28),
                        ),
                      ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // Commentary bubble
        if (commentary.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x228b5cf6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x448b5cf6)),
            ),
            child: Row(
              children: [
                const Text('✨', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    commentary,
                    style: const TextStyle(color: Color(0xffe2e8f0), fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // 6d. Visual Maths Table Card (Pahade)
  Widget _buildMathsTableView() {
    final tableData = widget.sheetData['table_data'] as Map<String, dynamic>?;
    final num = tableData?['number'] ?? 2;
    final steps = (tableData?['steps'] as List?)?.cast<dynamic>() ?? [];
    final tip = tableData?['tip']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff065f46), Color(0xff047857)],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Text('🧮', style: TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Multiplication Table of $num',
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  if (tip.isNotEmpty)
                    Text(
                      tip,
                      style: const TextStyle(color: Color(0xffa7f3d0), fontSize: 11.5),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 3.2,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: steps.length,
          itemBuilder: (ctx, i) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xff1e293b),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0x3310b981)),
              ),
              alignment: Alignment.centerLeft,
              child: Text(
                steps[i]?.toString() ?? '',
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
              ),
            );
          },
        ),
      ],
    );
  }

  // 6e. Hindi Varnamala Card
  Widget _buildHindiVarnamalaView() {
    final varnamala = widget.sheetData['varnamala_data'] as Map<String, dynamic>?;
    final letter = varnamala?['letter']?.toString() ?? 'क';
    final word = varnamala?['word']?.toString() ?? '';
    final english = varnamala?['english']?.toString() ?? '';
    final funFact = varnamala?['fun_fact']?.toString() ?? '';
    final media = widget.sheetData['media'] as Map<String, dynamic>?;
    final imgUrl = media?['image_url']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imgUrl.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(
              imgUrl,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xff7c2d12), Color(0xff9a3412)]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  letter,
                  style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      word,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      english,
                      style: const TextStyle(color: Color(0xfffed7aa), fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      funFact,
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 7. Multimodal Video & Song Player View
  Widget _buildVideoOrSongPlayerView() {
    final isVideo = widget.sheetData['media_type'] == 'video';
    final title = widget.sheetData['title']?.toString() ?? (isVideo ? 'Educational Video' : 'Song');
    final singer = widget.sheetData['singer']?.toString() ?? '';
    final movie = widget.sheetData['movie']?.toString() ?? '';
    final duration = widget.sheetData['duration']?.toString() ?? '3:00';
    final thumbUrl = widget.sheetData['thumbnail_url']?.toString() ?? '';
    final lyrics = widget.sheetData['lyrics_hook']?.toString() ?? '';
    final desc = widget.sheetData['description']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isVideo
              ? [const Color(0xff1e1b4b), const Color(0xff312e81)]
              : [const Color(0xff3b0764), const Color(0xff581c87)],
        ),
        boxShadow: [
          BoxShadow(
            color: (isVideo ? Colors.indigo : Colors.purple).withOpacity(0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar with Badge and Close X button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isVideo ? Colors.redAccent.withOpacity(0.2) : Colors.pinkAccent.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isVideo ? Colors.redAccent : Colors.pinkAccent,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isVideo ? Icons.videocam_rounded : Icons.music_note_rounded,
                      size: 14,
                      color: isVideo ? Colors.redAccent : Colors.pinkAccent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isVideo ? 'KIDS VIDEO • $duration' : 'HINDI MUSIC • $duration',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isVideo ? Colors.redAccent : Colors.pinkAccent,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 22),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                  widget.onDismissed?.call();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Main Media Preview Card
          if (thumbUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Image.network(
                    thumbUrl,
                    height: 165,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 165,
                      color: Colors.black26,
                      child: Icon(isVideo ? Icons.play_circle_fill : Icons.album, size: 48, color: Colors.white54),
                    ),
                  ),
                  Container(
                    height: 165,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black.withOpacity(0.7)],
                      ),
                    ),
                  ),
                  // Animated Center Play Visualizer
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white38, width: 1.5),
                    ),
                    child: Icon(
                      isVideo ? Icons.play_arrow_rounded : Icons.graphic_eq_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  // Bottom overlay info
                  Positioned(
                    bottom: 8,
                    left: 12,
                    right: 12,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            duration,
                            style: const TextStyle(color: Colors.white, fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // Title and Subtitle Info
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
          if (singer.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              movie.isNotEmpty ? '$singer • Movie: $movie' : singer,
              style: const TextStyle(color: Color(0xffcbd5e1), fontSize: 12),
            ),
          ],
          if (lyrics.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const Text('🎶 ', style: TextStyle(fontSize: 14)),
                  Expanded(
                    child: Text(
                      lyrics,
                      style: const TextStyle(
                        color: Color(0xfffef08a),
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (desc.isNotEmpty && isVideo) ...[
            const SizedBox(height: 6),
            Text(
              desc,
              style: const TextStyle(color: Color(0xff94a3b8), fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }

  // 8. Interactive Action Bar (Next Story, Sing Again, Close, etc.)
  Widget _buildActionBar() {
    final interactive = widget.sheetData['interactive_input'] as Map<String, dynamic>?;
    final actions = (interactive?['actions'] as List?)?.cast<dynamic>() ??
        (widget.sheetData['actions'] as List?)?.cast<dynamic>() ??
        [];
    if (actions.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: actions.map((act) {
          final actMap = act as Map<String, dynamic>;
          final id = actMap['id']?.toString() ?? '';
          final label = actMap['label']?.toString() ?? 'Action';

          return ElevatedButton(
            onPressed: () {
              if (id == 'show_topics') {
                _showAllTopicsPicker(context);
                return;
              }
              widget.onOptionSelected?.call(id, label);
              final isNavOrStayAction = id.contains('next') ||
                  id.contains('prev') ||
                  id.contains('karaoke') ||
                  id.contains('sing') ||
                  id.startsWith('topic_') ||
                  id.startsWith('tier_') ||
                  id.startsWith('inst_') ||
                  id.startsWith('hread_') ||
                  id.startsWith('eread_') ||
                  id.contains('seen_') ||
                  id.contains('eaten_') ||
                  id.startsWith('photo_') ||
                  id.startsWith('puzzle_') ||
                  id.contains('continue') ||
                  id.contains('change') ||
                  id.contains('dusra') ||
                  id.contains('piano_') ||
                  id.contains('card') ||
                  id.contains('repeat') ||
                  id.contains('sentence') ||
                  id.contains('love_');
              if (!isNavOrStayAction && Navigator.canPop(context)) {
                Navigator.pop(context);
                widget.onDismissed?.call();
              }

            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff7c3aed),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 4,
              shadowColor: const Color(0x887c3aed),
            ),
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          );
        }).toList(),
      ),
    );
  }

  // 9. Kids Gamification Star Meter & Curriculum Ribbon
  Widget _buildGamificationRibbon(Map<String, dynamic> gam) {
    final stars = gam['stars'] as int? ?? 0;
    final level = gam['level'] as int? ?? 1;
    final levelTitle = gam['level_title']?.toString() ?? 'Junior Explorer 🥈';
    final currentTier = gam['curriculum_tier']?.toString() ?? 'primary';
    final starsInLevel = stars % 5;
    final progress = starsInLevel / 5.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0x33f59e0b), Color(0x337c3aed)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x55f59e0b), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Rank Badge & Star Counter
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0x44f59e0b),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      levelTitle,
                      style: const TextStyle(
                        color: Color(0xfffef08a),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Lvl $level',
                    style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.star_rounded, color: Color(0xfff59e0b), size: 18),
                  const SizedBox(width: 3),
                  Text(
                    '$stars Stars',
                    style: const TextStyle(
                      color: Color(0xfff59e0b),
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Progress bar towards next star / badge
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress == 0.0 && stars > 0 ? 1.0 : progress,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xfff59e0b)),
              minHeight: 4,
            ),
          ),
          const SizedBox(height: 8),
          // Curriculum selector chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text(
                  'Class:',
                  style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                _buildTierChip('🧸 Nursery', 'tier_nursery', currentTier == 'nursery'),
                const SizedBox(width: 6),
                _buildTierChip('🎒 Class 1-2', 'tier_primary', currentTier == 'primary'),
                const SizedBox(width: 6),
                _buildTierChip('🚀 Class 3-5', 'tier_advanced', currentTier == 'advanced'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTierChip(String label, String tierId, bool isActive) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onOptionSelected?.call(tierId, label);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xff8b5cf6) : Colors.white10,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive ? const Color(0xffc4b5fd) : Colors.white12,
            width: isActive ? 1.2 : 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.white60,
            fontSize: 10.5,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // 10. Dedicated Multimodal Good Habit vs Bad Habit View (Comparison + Marquee + Karaoke)
  Widget _buildGoodBadHabitView() {
    final goodHabit = widget.sheetData['good_habit'] as Map<String, dynamic>?;
    final badHabit = widget.sheetData['bad_habit'] as Map<String, dynamic>?;
    final marqueeItems = (widget.sheetData['marquee_ticker'] as List?)?.cast<String>() ?? [];
    final karaoke = widget.sheetData['karaoke'] as Map<String, dynamic>?;
    final superheroReward = widget.sheetData['superhero_reward']?.toString() ?? '';
    final kidRule = widget.sheetData['kid_rule']?.toString() ?? '';

    final goodText = goodHabit?['text']?.toString() ?? '';
    final goodImg = goodHabit?['image_url']?.toString() ?? '';

    final badText = badHabit?['text']?.toString() ?? '';
    final badImg = badHabit?['image_url']?.toString() ?? '';
    final whyBad = badHabit?['why_bad']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Continuous Flowing Marquee Ticker
        if (marqueeItems.isNotEmpty) ...[
          Container(
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0x3310b981), Color(0x338b5cf6), Color(0x33f59e0b)],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x448b5cf6)),
            ),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: marqueeItems.length * 6,
              itemBuilder: (ctx, idx) {
                final item = marqueeItems[idx % marqueeItems.length];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      Text(
                        item,
                        style: const TextStyle(
                          color: Color(0xfffef08a),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Text('•', style: TextStyle(color: Colors.white38, fontSize: 12)),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 2. Side-by-Side DOs vs DONTs comparison cards
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: DO (Green Card)
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x1a10b981),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xff10b981), width: 1.5),
                  boxShadow: const [
                    BoxShadow(color: Color(0x2210b981), blurRadius: 10, offset: Offset(0, 3)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xff10b981),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded, color: Colors.white, size: 13),
                          SizedBox(width: 4),
                          Text(
                            'DO THIS',
                            style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (goodImg.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          goodImg,
                          height: 95,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (ctx, err, stack) => Container(
                            height: 95,
                            color: Colors.white10,
                            alignment: Alignment.center,
                            child: const Icon(Icons.thumb_up_rounded, color: Color(0xff10b981), size: 36),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      goodText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Right: DON'T (Red Card)
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x1aef4444),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xffef4444), width: 1.5),
                  boxShadow: const [
                    BoxShadow(color: Color(0x22ef4444), blurRadius: 10, offset: Offset(0, 3)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xffef4444),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cancel_rounded, color: Colors.white, size: 13),
                          SizedBox(width: 4),
                          Text(
                            'DON\'T DO',
                            style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (badImg.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          badImg,
                          height: 95,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (ctx, err, stack) => Container(
                            height: 95,
                            color: Colors.white10,
                            alignment: Alignment.center,
                            child: const Icon(Icons.warning_amber_rounded, color: Color(0xffef4444), size: 36),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      badText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    if (whyBad.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        '⚠️ $whyBad',
                        style: const TextStyle(
                          color: Color(0xfffca5a5),
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // 3. Real-Time Word-by-Word Karaoke Reader
        if (_storyWords.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff2e1065), Color(0xff4c1d95)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xffc4b5fd), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text('🎤', style: TextStyle(fontSize: 16)),
                        const SizedBox(width: 6),
                        Text(
                          karaoke?['rhyme_title']?.toString() ?? 'Habit Karaoke Rhyme',
                          style: const TextStyle(
                            color: Color(0xfffef08a),
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: _toggleKaraoke,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _isKaraokePlaying ? '⏸️ Pause' : '▶️ Sing',
                          style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: List.generate(_storyWords.length, (idx) {
                    final word = _storyWords[idx];
                    final isHighlighted = idx == _karaokeWordIndex;
                    final isPast = idx < _karaokeWordIndex;

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: isHighlighted
                            ? const Color(0xfff59e0b)
                            : isPast
                                ? const Color(0x33a855f7)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        word,
                        style: TextStyle(
                          color: isHighlighted
                              ? Colors.black
                              : isPast
                                  ? const Color(0xffe9d5ff)
                                  : Colors.white70,
                          fontSize: isHighlighted ? 15 : 13,
                          fontWeight: isHighlighted ? FontWeight.w900 : FontWeight.w500,
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 4. Superhero Reward & Golden Rule Footer
        if (superheroReward.isNotEmpty || kidRule.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x26f59e0b),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x55f59e0b)),
            ),
            child: Row(
              children: [
                const Text('🦸', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (kidRule.isNotEmpty)
                        Text(
                          'Golden Rule: $kidRule',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      if (superheroReward.isNotEmpty)
                        Text(
                          'Reward: $superheroReward',
                          style: const TextStyle(color: Color(0xfffef08a), fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 11. Quick Topics Picker Modal (13 Kids Curriculum Topics)
  void _showAllTopicsPicker(BuildContext context) {
    HapticFeedback.selectionClick();
    final topics = [
      {'id': 'topic_music', 'icon': '🎹', 'title': 'Music / Piano', 'color': 0xfff43f5e},
      {'id': 'topic_hread', 'icon': '📖', 'title': 'Hindi Padhna', 'color': 0xffec4899},
      {'id': 'topic_eread', 'icon': '🔤', 'title': 'English Phonics', 'color': 0xff3b82f6},
      {'id': 'topic_cards', 'icon': '🦁', 'title': '15 Learning Cards', 'color': 0xff10b981},
      {'id': 'topic_habits', 'icon': '🌟', 'title': 'Good/Bad Habits', 'color': 0xff10b981},
      {'id': 'topic_varnamala', 'icon': '🕉️', 'title': 'Hindi 52 Akshar', 'color': 0xff8b5cf6},
      {'id': 'topic_alphabet', 'icon': '🔤', 'title': 'ABC Phonics', 'color': 0xff3b82f6},
      {'id': 'topic_counting', 'icon': '🔢', 'title': '1-100 Counting', 'color': 0xfff59e0b},
      {'id': 'topic_videos', 'icon': '📺', 'title': 'Cartoons & Rhymes', 'color': 0xffec4899},
      {'id': 'topic_quotes', 'icon': '☀️', 'title': '365 Kid Quotes', 'color': 0xffeab308},
      {'id': 'topic_ttt', 'icon': '🎮', 'title': 'Tic-Tac-Toe', 'color': 0xff06b6d4},
      {'id': 'topic_memory', 'icon': '🃏', 'title': 'Memory Cards', 'color': 0xffa855f7},
      {'id': 'topic_tables', 'icon': '🧮', 'title': 'Maths Tables', 'color': 0xff14b8a6},
      {'id': 'topic_story', 'icon': '📖', 'title': 'Moral Stories', 'color': 0xfff97316},
      {'id': 'topic_curiosity', 'icon': '❓', 'title': 'Kyun? Bank', 'color': 0xff6366f1},
      {'id': 'topic_riddles', 'icon': '🧩', 'title': 'Paheliyan', 'color': 0xff84cc16},
      {'id': 'topic_call_friend', 'icon': '📞', 'title': 'Delhi Friend Call', 'color': 0xffef4444},
    ];


    KidsSheetCoordinator.instance.show(
      context: context,
      sheetId: 'topic_menu_picker',
      backgroundColor: const Color(0xff161233),
      isScrollControlled: false,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xff161233),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Text('🎒', style: TextStyle(fontSize: 20)),
                      SizedBox(width: 8),
                      Text(
                        'Kids Learning Topics',
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: const Icon(Icons.close, color: Colors.white54, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Select any topic to switch AI conversation immediately:',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 1.15,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: topics.length,
                  itemBuilder: (ctx, i) {
                    final t = topics[i];
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        Navigator.pop(ctx);
                        widget.onOptionSelected?.call(t['id'] as String, t['title'] as String);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Color((t['color'] as int)).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Color((t['color'] as int)).withOpacity(0.5),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(t['icon'] as String, style: const TextStyle(fontSize: 26)),
                            const SizedBox(height: 4),
                            Text(
                              t['title'] as String,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // =========================================================================
  // 7 NEW INTERACTIVE CURRICULUM UI BUILDERS
  // =========================================================================

  // 1. Musical Instrument & Rainbow Piano View
  Widget _buildMusicalInstrumentView() {
    final instData = (widget.sheetData['instrument'] as Map<String, dynamic>?) ??
        (widget.sheetData['musical_instrument'] as Map<String, dynamic>?);
    final instName = instData?['name']?.toString() ?? widget.sheetData['title']?.toString() ?? 'Musical Instrument';
    final instIcon = instData?['icon']?.toString() ?? '🎵';
    final soundDesc = instData?['sound_desc']?.toString() ?? widget.sheetData['subtitle']?.toString() ?? '';
    final funFact = instData?['fun_fact']?.toString() ?? '';
    final rainbowKeys = ((instData?['rainbow_keys'] ?? instData?['keys']) as List?)?.cast<Map<String, dynamic>>() ?? [];
    final availableInstruments = ((instData?['available_instruments'] ?? widget.sheetData['actions']) as List?)?.cast<Map<String, dynamic>>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Instrument Header Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff2d124d), Color(0xff1a103c)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xffa855f7).withOpacity(0.35)),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xff8b5cf6), Color(0xffec4899)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(instIcon, style: const TextStyle(fontSize: 30)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      instName,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      soundDesc,
                      style: const TextStyle(color: Color(0xffc084fc), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (funFact.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xfff59e0b).withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xfff59e0b).withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Text('💡', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    funFact,
                    style: const TextStyle(color: Color(0xfffef08a), fontSize: 11.5, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),

        // Available Instruments Selector Pills
        if (availableInstruments.isNotEmpty) ...[
          const Text(
            'CHOOSE INSTRUMENT 🎸',
            style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.7),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: availableInstruments.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final inst = availableInstruments[idx];
                final id = inst['id']?.toString() ?? '';
                final name = inst['name']?.toString() ?? '';
                final icon = inst['icon']?.toString() ?? '🎵';
                final isCurrent = instName.toLowerCase().contains(name.toLowerCase());
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    _triggerSfx('note_chime');
                    widget.onOptionSelected?.call('inst_$id', 'Play $name');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isCurrent ? const Color(0xff8b5cf6) : const Color(0xff221b44),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isCurrent ? const Color(0xffc084fc) : Colors.white12,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(icon, style: const TextStyle(fontSize: 14)),
                        const SizedBox(width: 5),
                        Text(
                          name,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Rainbow Keys Piano / Keypad
        const Text(
          'RAINBOW PIANO KEYS 🎹 (Tap to Play)',
          style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.7),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xff0d091f),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: rainbowKeys.map((k) {
              final note = k['eng']?.toString() ?? k['note']?.toString() ?? '';
              final swar = k['swar']?.toString() ?? k['note']?.toString() ?? '';
              final colorHex = k['color']?.toString() ?? '#ec4899';
              final color = Color(int.tryParse(colorHex.replaceFirst('#', '0xff')) ?? 0xff8b5cf6);

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    _triggerSfx('note_chime');
                    widget.onOptionSelected?.call('note_$note', '$swar ($note)');
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: 105,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          color.withOpacity(0.95),
                          color.withOpacity(0.65),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: color.withOpacity(0.4),
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          swar,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          note,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // 2. Hindi Reading Engine View (Letter Blocks Breakdown)
  Widget _buildHindiReadingView() {
    final hData = widget.sheetData['hindi_reading'] as Map<String, dynamic>?;
    final word = hData?['word']?.toString() ?? '';
    final meaning = hData?['meaning']?.toString() ?? '';
    final level = hData?['level']?.toString() ?? '';
    final letters = (hData?['letters'] as List?)?.cast<String>() ?? [];
    final sentence = hData?['sentence']?.toString() ?? '';
    final imgUrl = hData?['image_url']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(
              imgUrl,
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Letters breakdown: [ क ] + [ म ] + [ ल ] = [ कमल ]
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff1e123a), Color(0xff2d174d)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xffec4899).withOpacity(0.4)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                ...letters.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final char = entry.value;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xffec4899), Color(0xfff59e0b)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: const [
                            BoxShadow(color: Color(0x66ec4899), blurRadius: 8, offset: Offset(0, 3)),
                          ],
                        ),
                        child: Text(
                          char,
                          style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
                        ),
                      ),
                      if (idx < letters.length - 1)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Text('+', style: TextStyle(color: Color(0xffc084fc), fontSize: 22, fontWeight: FontWeight.bold)),
                        ),
                    ],
                  );
                }),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text('=', style: TextStyle(color: Color(0xffc084fc), fontSize: 22, fontWeight: FontWeight.bold)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff10b981), Color(0xff3b82f6)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(color: Color(0x6610b981), blurRadius: 8, offset: Offset(0, 3)),
                    ],
                  ),
                  child: Text(
                    word,
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),

        // Meaning & Level Badge
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (meaning.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('💡 $meaning', style: const TextStyle(color: Color(0xffe2e8f0), fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            if (level.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xff8b5cf6).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('🎯 $level', style: const TextStyle(color: Color(0xffc084fc), fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // Example Sentence
        if (sentence.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xff1a1538),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white10),
            ),
            child: Text(
              '📖 "$sentence"',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Action Buttons
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  widget.onOptionSelected?.call('hread_listen', 'सुनो: $word');
                },
                icon: const Text('🔊', style: TextStyle(fontSize: 16)),
                label: const Text('सुनो और बोलो', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff3b82f6),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  _triggerSfx('match_chime');
                  widget.onOptionSelected?.call('hread_next', 'अगला शब्द');
                },
                icon: const Text('⭐', style: TextStyle(fontSize: 16)),
                label: const Text('अगला शब्द', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff10b981),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 3. English Phonics Reading Engine View (CVC Blocks)
  Widget _buildEnglishPhonicsView() {
    final eData = widget.sheetData['english_phonics'] as Map<String, dynamic>?;
    final word = eData?['word']?.toString() ?? '';
    final phonetic = eData?['phonetic']?.toString() ?? '';
    final letters = (eData?['letters'] as List?)?.cast<String>() ?? [];
    final vowelGroup = eData?['vowel_group']?.toString() ?? '';
    final sentence = eData?['sentence']?.toString() ?? '';
    final meaning = eData?['meaning']?.toString() ?? '';
    final imgUrl = eData?['image_url']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(
              imgUrl,
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Phonics Chunky Blocks: [ C ] [ A ] [ T ]
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff181033), Color(0xff29184d)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xff3b82f6).withOpacity(0.4)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: letters.map((char) {
                  final isLongWord = letters.length > 5;
                  return Container(
                    margin: EdgeInsets.symmetric(horizontal: isLongWord ? 3 : 5),
                    padding: EdgeInsets.symmetric(horizontal: isLongWord ? 11 : 16, vertical: isLongWord ? 7 : 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xff3b82f6), Color(0xff8b5cf6)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(color: Color(0x663b82f6), blurRadius: 6, offset: Offset(0, 2)),
                      ],
                    ),
                    child: Text(
                      char,
                      style: TextStyle(color: Colors.white, fontSize: isLongWord ? 21 : 27, fontWeight: FontWeight.w900),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Phonetic Pronunciation & Vowel Group
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (phonetic.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xff10b981).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xff10b981).withOpacity(0.4)),
                  ),
                  child: Text('🗣️ /$phonetic/', style: const TextStyle(color: Color(0xff34d399), fontSize: 13, fontWeight: FontWeight.bold)),
                ),
              if (vowelGroup.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('🔤 $vowelGroup', style: const TextStyle(color: Color(0xffcbd5e1), fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
              if (meaning.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('💡 $meaning', style: const TextStyle(color: Color(0xfffef08a), fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Sentence Example
        if (sentence.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xff1a1538),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white10),
            ),
            child: Text(
              '📘 "$sentence"',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Action Buttons: Listen & Repeat + Next Word
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  widget.onOptionSelected?.call('eread_listen', 'Repeat: $word');
                },
                icon: const Text('🔊', style: TextStyle(fontSize: 16)),
                label: const Text('Listen & Repeat', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff3b82f6),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  _triggerSfx('match_chime');
                  widget.onOptionSelected?.call('eread_next', 'Next Phonics Word');
                },
                icon: const Text('⭐', style: TextStyle(fontSize: 16)),
                label: const Text('Next Word ⭐', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff10b981),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 4. Multi-Scene Visual Story View
  Widget _buildMultiSceneStoryView() {
    final sData = widget.sheetData['story_scene'] as Map<String, dynamic>?;
    final sceneNum = (sData?['scene_num'] as num?)?.toInt() ?? (sData?['current_scene_num'] as num?)?.toInt() ?? 1;
    final totalScenes = (sData?['total_scenes'] as num?)?.toInt() ?? 1;
    final sceneTitle = sData?['scene_title']?.toString() ?? '';
    final text = sData?['text']?.toString() ?? '';
    final imgUrl = _resolveSheetImgUrl(sData?['image_url']?.toString() ?? '');
    final moral = sData?['moral']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Scene Stepper & Badge (Expanded + Wrap prevents overflow)
        Row(
          children: [
            Expanded(
              child: Text(
                'SCENE $sceneNum OF $totalScenes${sceneTitle.isNotEmpty ? ': $sceneTitle' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xffc084fc), fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.4),
              ),
            ),
            const SizedBox(width: 6),
            Wrap(
              spacing: 3,
              runSpacing: 3,
              children: List.generate(totalScenes.clamp(1, 10), (idx) {
                final isCurrent = idx + 1 == sceneNum;
                final isPassed = idx + 1 < sceneNum;
                return Container(
                  width: isCurrent ? 14 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? const Color(0xffec4899)
                        : (isPassed ? const Color(0xff10b981) : Colors.white24),
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Scene Dynamic Illustration
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Image.network(
                  imgUrl,
                  height: 185,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 160,
                    color: const Color(0xff1f1738),
                    alignment: Alignment.center,
                    child: const Icon(Icons.auto_stories_rounded, color: Colors.white24, size: 48),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('Scene $sceneNum', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Story Narration Text / Karaoke
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xff191333),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: _storyWords.isNotEmpty
              ? Wrap(
                  spacing: 4,
                  runSpacing: 5,
                  children: _storyWords.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final word = entry.value;
                    final isHighlighted = idx <= _karaokeWordIndex;
                    final isCurrentWord = idx == _karaokeWordIndex;

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: isCurrentWord
                            ? const Color(0xffec4899)
                            : (isHighlighted ? const Color(0x33a855f7) : Colors.transparent),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        word,
                        style: TextStyle(
                          color: isCurrentWord
                              ? Colors.white
                              : (isHighlighted ? const Color(0xfffef08a) : Colors.white70),
                          fontSize: 14,
                          fontWeight: isCurrentWord ? FontWeight.w900 : FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                    );
                  }).toList(),
                )
              : Text(
                  text,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500, height: 1.4),
                ),
        ),
        const SizedBox(height: 10),

        // Moral Box (if available in final scene)
        if (moral.isNotEmpty && sceneNum == totalScenes) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff451a03), Color(0xff78350f)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xfff59e0b).withOpacity(0.5)),
            ),
            child: Row(
              children: [
                const Text('🌟', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'सीख (Moral): $moral',
                    style: const TextStyle(color: Color(0xfffef08a), fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Scene Navigation Buttons
        Row(
          children: [
            if (sceneNum > 1) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    widget.onOptionSelected?.call('story_prev_scene', 'Previous Scene');
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text('पिछला दृश्य', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  if (sceneNum < totalScenes) {
                    widget.onOptionSelected?.call('story_next_scene', 'Next Scene');
                  } else {
                    _triggerSfx('celebration_fanfare');
                    widget.onOptionSelected?.call('topic_stories', 'Ek Aur Kahani');
                  }
                },
                icon: Icon(sceneNum < totalScenes ? Icons.arrow_forward_rounded : Icons.star_rounded, size: 18),
                label: Text(
                  sceneNum < totalScenes ? 'अगला दृश्य ➡️' : 'एक और कहानी ⭐',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: sceneNum < totalScenes ? const Color(0xff8b5cf6) : const Color(0xfff59e0b),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 5. 15-Category Interactive Learning Card View (Seen vs Eaten questions)
  Widget _buildInteractiveLearningCardView() {
    final cData = widget.sheetData['learning_card'] as Map<String, dynamic>?;
    final english = cData?['english']?.toString() ?? '';
    final category = cData?['category']?.toString() ?? 'General';
    final qType = cData?['question_type']?.toString() ?? 'seen';
    final qText = cData?['interactive_question']?.toString() ?? 'क्या आपने इसे देखा है?';
    final imgUrl = cData?['image_url']?.toString() ?? '';
    final whereFound = cData?['where_found']?.toString() ?? '';
    final tasteHealth = cData?['taste_or_health']?.toString() ?? '';
    final funFact = cData?['fun_fact']?.toString() ?? '';
    final caution = cData?['caution']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category Chip
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xffec4899).withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xffec4899).withOpacity(0.4)),
              ),
              child: Text(
                category.replaceAll('_', ' ').toUpperCase(),
                style: const TextStyle(color: Color(0xfff472b6), fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              english,
              style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Main Image Card
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(
              imgUrl,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                height: 160,
                color: const Color(0xff1b1433),
                alignment: Alignment.center,
                child: const Icon(Icons.image_rounded, color: Colors.white24, size: 48),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Interactive Question Prompt Bubble
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff2d174d), Color(0xff1c1236)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xffa855f7).withOpacity(0.4)),
          ),
          child: Column(
            children: [
              Text(
                qText,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        _triggerSfx('match_chime');
                        widget.onOptionSelected?.call(
                          qType == 'eaten' ? 'eaten_yes' : 'seen_yes',
                          qType == 'eaten' ? 'हाँ, खाया है!' : 'हाँ, देखा है!',
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff10b981),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: Text(
                        qType == 'eaten' ? '😋 हाँ, खाया है!' : '👀 हाँ, देखा है!',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        widget.onOptionSelected?.call(
                          qType == 'eaten' ? 'eaten_no' : 'seen_no',
                          qType == 'eaten' ? 'नहीं खाया' : 'नहीं देखा',
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff334155),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: Text(
                        qType == 'eaten' ? '🍽️ नहीं खाया' : '❌ नहीं देखा',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Caution Alert (for snakes / sharp / unhealthy items)
        if (caution.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xffef4444).withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xffef4444).withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Text('⚠️', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    caution,
                    style: const TextStyle(color: Color(0xfffca5a5), fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Details Pills (Where found / Taste / Fun fact)
        if (whereFound.isNotEmpty || tasteHealth.isNotEmpty || funFact.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (whereFound.isNotEmpty)
                  Text('📍 Kahan milta hai: $whereFound', style: const TextStyle(color: Color(0xffcbd5e1), fontSize: 12, fontWeight: FontWeight.w500)),
                if (tasteHealth.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('🥗 Swad aur Sehat: $tasteHealth', style: const TextStyle(color: Color(0xff86efac), fontSize: 12, fontWeight: FontWeight.w500)),
                ],
                if (funFact.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('💡 Mazedaar Baat: $funFact', style: const TextStyle(color: Color(0xfffef08a), fontSize: 12, fontWeight: FontWeight.w500)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Next Card Action Button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              widget.onOptionSelected?.call('card_next', 'अगला कार्ड');
            },
            icon: const Text('🃏', style: TextStyle(fontSize: 16)),
            label: const Text('अगला कार्ड (Next Card)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff8b5cf6),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  // 6. Camera Viewfinder Capture Photo View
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
              setState(() {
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
                setState(() {
                  _paintPoints.add(details.localPosition);
                  _paintColors.add(_currentPaintColor);
                  _paintWidths.add(_currentStrokeWidth);
                });
              },
              onPanUpdate: (details) {
                if (_isPaintingSubmitted) return;
                setState(() {
                  _paintPoints.add(details.localPosition);
                  _paintColors.add(_currentPaintColor);
                  _paintWidths.add(_currentStrokeWidth);
                });
              },
              onPanEnd: (details) {
                if (_isPaintingSubmitted) return;
                setState(() {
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
                        setState(() => _currentPaintColor = col);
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
                    setState(() => _currentStrokeWidth = w);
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
              setState(() => _isPaintingSubmitted = true);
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

                      setState(() {
                        _selectedQuizOption = opt;
                        if (correct) {
                          _isQuizAnswered = true;
                          _inactivityTimer?.cancel();
                          // Auto-close bottom sheet after celebration so child is never stuck!
                          Timer(const Duration(milliseconds: 2600), () {
                            if (!mounted) return;
                            if (!widget.isEmbedded && Navigator.canPop(context)) {
                              Navigator.pop(context);
                            }
                            widget.onDismissed?.call();
                          });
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


