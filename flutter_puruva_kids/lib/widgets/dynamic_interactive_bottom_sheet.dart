import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_client.dart';
import '../services/kids_sheet_coordinator.dart';


part 'interactive_sheet/sheet_media_and_cards.dart';
part 'interactive_sheet/sheet_stories_and_games.dart';
part 'interactive_sheet/sheet_puzzles_and_academics.dart';
part 'interactive_sheet/sheet_habits_and_phonics.dart';
part 'interactive_sheet/sheet_creative_and_visual_quiz.dart';
part 'interactive_sheet/sheet_clock_and_calendar.dart';
part 'interactive_sheet/sheet_drawing_studio.dart';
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

    // Do NOT override AudioPlayer.global.setAudioContext here — changing
    // isSpeakerphoneOn / AndroidAudioFocus on sheet open re-routes WebRTC audio
    // and causes sudden AI voice volume/tone drops.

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
        comp == 'good_bad_habit' ||
        comp == 'weekdays_card' ||
        comp == 'months_card' ||
        comp == 'clock_learning' ||
        comp == 'clock_puzzle' ||
        comp == 'drawing_studio' ||
        comp == 'media_card' ||
        comp == 'quiz' ||
        comp == 'info_document' ||
        comp == 'friend_list' ||
        comp == 'game_list' ||
        comp == 'usage_summary' ||
        comp == 'drawing_list' ||
        comp == 'last_drawing';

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
        _videoController = VideoPlayerController.networkUrl(
          Uri.parse(videoUrl),
          videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
        )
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: widget.isEmbedded ? 16 : 19,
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

              // Modality badge when LangGraph restricts input mode
              if ((widget.sheetData['input_mode'] ?? '').toString().isNotEmpty &&
                  (widget.sheetData['input_mode'] ?? 'any').toString() != 'any')
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9).withOpacity(0.18),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.5)),
                    ),
                    child: Text(
                      widget.sheetData['input_mode'] == 'speak_only'
                          ? '🎙️ Bolkar jawab do!'
                          : widget.sheetData['input_mode'] == 'click_only'
                              ? '👆 Tap karke chuno!'
                              : '⌨️ Type karke batao!',
                      style: const TextStyle(color: Color(0xFF7DD3FC), fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),

              // Polymorphic Component View
              if (comp == 'dynamic_choice')
                _buildDynamicChoiceView()
              else if (comp == 'painting_canvas' || comp == 'letter_tracing')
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
              else if (comp == 'weekdays_card')
                _buildWeekdaysCardView()
              else if (comp == 'months_card')
                _buildMonthsCardView()
              else if (comp == 'clock_learning')
                _buildClockLearningView()
              else if (comp == 'clock_puzzle')
                _buildClockPuzzleView()
              else if (comp == 'drawing_studio')
                _buildDrawingStudioView()
              else if (comp == 'info_document')
                _buildInfoDocumentView()
              else if (comp == 'friend_list')
                _buildFriendListView()
              else if (comp == 'game_list')
                _buildGameListView()
              else if (comp == 'usage_summary')
                _buildUsageSummaryView()
              else if (comp == 'drawing_list')
                _buildDrawingListView()
              else if (comp == 'last_drawing')
                _buildLastDrawingView()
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
            top: -42,
            left: 12,
            child: Material(
              color: const Color(0xFF1E1B4B),
              shape: StadiumBorder(
                side: BorderSide(color: Colors.white.withOpacity(0.18), width: 1),
              ),
              elevation: 4,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  if (!widget.isEmbedded && Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                  widget.onDismissed?.call();
                },
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.arrow_back_ios_new, size: 14, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        'Back',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }


  // 6. Interactive Illustrated Story View with Real-time Word-by-Word Karaoke Highlight
  int _activeStoryScreenIndex = 0;
  Timer? _storyAutoPlayTimer;
  bool _isStoryAutoPlaying = true;


  Future<void> _openWhatsApp(String phone, String message) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final encoded = Uri.encodeComponent(message);
    final url = cleanPhone.isNotEmpty
        ? Uri.parse('https://wa.me/$cleanPhone?text=$encoded')
        : Uri.parse('https://wa.me/?text=$encoded');
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[BottomSheet] WhatsApp launch error: $e');
    }
  }

  Widget _buildDynamicChoiceView() {
    final rawOptions = (widget.sheetData['options'] as List?) ?? [];
    final prompt = (widget.sheetData['prompt'] ?? '').toString().trim();
    final headerSub = (widget.sheetData['subtitle'] ?? '').toString().trim();
    final showPrompt = prompt.isNotEmpty && prompt != headerSub;
    const palette = <Color>[
      Color(0xFF6366F1),
      Color(0xFFEC4899),
      Color(0xFF10B981),
      Color(0xFFF59E0B),
      Color(0xFF0EA5E9),
      Color(0xFF8B5CF6),
    ];

    Widget buildCard(int i) {
      final raw = rawOptions[i];
      final opt = raw is Map ? Map<String, dynamic>.from(raw) : {'id': 'opt_$i', 'label': raw.toString()};
      final id = (opt['id'] ?? 'opt_$i').toString();
      final label = (opt['label'] ?? opt['text'] ?? id).toString();
      final emoji = (opt['emoji'] ?? '✨').toString();
      final desc = (opt['subtitle'] ?? opt['description'] ?? '').toString();
      final isSelected = _selectedOptionId == id;
      final cardColor = palette[i % palette.length];

      return InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _selectedOptionId = id;
            _hasAnswered = true;
          });
          widget.onOptionSelected?.call(id, label);
          if (!widget.isEmbedded && Navigator.canPop(context)) {
            Navigator.pop(context);
            widget.onDismissed?.call();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: double.infinity,
          constraints: BoxConstraints(minHeight: rawOptions.length <= 2 ? 132 : 108),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isSelected
                  ? [cardColor, cardColor.withOpacity(0.85)]
                  : [cardColor.withOpacity(0.32), cardColor.withOpacity(0.16)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? Colors.white : cardColor.withOpacity(0.8),
              width: isSelected ? 2.2 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: cardColor.withOpacity(0.25),
                offset: const Offset(0, 4),
                blurRadius: 0,
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: TextStyle(fontSize: rawOptions.length <= 2 ? 36 : 30)),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  desc,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final rows = <Widget>[];
    for (int i = 0; i < rawOptions.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 12));
      rows.add(
        Row(
          children: [
            Expanded(child: buildCard(i)),
            const SizedBox(width: 12),
            if (i + 1 < rawOptions.length)
              Expanded(child: buildCard(i + 1))
            else
              const Expanded(child: SizedBox()),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showPrompt)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              prompt,
              style: const TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
            ),
          ),
        ...rows,
        const SizedBox(height: 14),
        const Text(
          '💡 Tap karo ya bolkar jawab do!',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildInfoDocumentView() {
    final doc = widget.sheetData['info_doc'] as Map<String, dynamic>? ?? {};
    final content = doc['content']?.toString() ?? '';
    final waPhone = doc['whatsapp_phone']?.toString() ?? '';
    final waMsg = doc['whatsapp_message']?.toString() ?? 'Namaste Puruva Admin, mujhe help chahiye.';
    final waLabel = doc['whatsapp_label']?.toString() ?? 'WhatsApp Admin Support';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.06),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: Text(
            content,
            style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.5),
          ),
        ),
        if (waPhone.isNotEmpty) ...[
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => _openWhatsApp(waPhone, waMsg),
            icon: const Icon(Icons.chat, size: 18),
            label: Text(waLabel),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff16a34a),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFriendListView() {
    final friends = (widget.sheetData['friends'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    if (friends.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Abhi koi friend add nahi hai.', style: TextStyle(color: Colors.white70)),
      );
    }
    return Column(
      children: friends.map((f) {
        final name = f['friend_name']?.toString() ?? f['name']?.toString() ?? 'Buddy';
        final fid = f['friend_user_id']?.toString() ?? f['id']?.toString() ?? '';
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              const CircleAvatar(radius: 18, backgroundColor: Color(0xff6366f1), child: Icon(Icons.person, color: Colors.white, size: 18)),
              const SizedBox(width: 10),
              Expanded(child: Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
              ElevatedButton.icon(
                onPressed: () => widget.onOptionSelected?.call('call_friend_$fid', 'Call $name'),
                icon: const Icon(Icons.call, size: 15),
                label: const Text('Call'),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xff10b981), foregroundColor: Colors.white),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildGameListView() {
    final games = (widget.sheetData['games'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    return Column(
      children: games.map((g) {
        final title = g['title']?.toString() ?? 'Game';
        final emoji = g['emoji']?.toString() ?? '🎮';
        final action = g['action']?.toString() ?? g['id']?.toString() ?? '';
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            tileColor: Colors.white.withOpacity(0.07),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white12)),
            leading: Text(emoji, style: const TextStyle(fontSize: 22)),
            title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14)),
            trailing: const Icon(Icons.play_arrow_rounded, color: Color(0xff34d399)),
            onTap: () => widget.onOptionSelected?.call(action, title),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildUsageSummaryView() {
    final u = widget.sheetData['usage'] as Map<String, dynamic>? ?? {};
    final daily = (u['daily_breakdown'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final waPhone = u['whatsapp_phone']?.toString() ?? '';
    final waMsg = u['whatsapp_message']?.toString() ?? 'My Puruva Kids Usage Report';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _usageKpi('Calls', '${u['total_calls'] ?? 0}', const Color(0xff38bdf8)),
            const SizedBox(width: 8),
            _usageKpi('Minutes', '${u['total_minutes'] ?? 0}', const Color(0xffa78bfa)),
            const SizedBox(width: 8),
            _usageKpi('Stars', '${u['stars_earned'] ?? 0}', const Color(0xfffbbf24)),
          ],
        ),
        if (daily.isNotEmpty) ...[
          const SizedBox(height: 12),
          ...daily.take(7).map((d) => Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(d['date_label']?.toString() ?? '', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                Text('${d['calls'] ?? 0} calls • ${d['minutes'] ?? 0}m • ⭐${d['stars'] ?? 0}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5)),
              ],
            ),
          )),
        ],
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () => _openWhatsApp(waPhone, waMsg),
          icon: const Icon(Icons.send, size: 17),
          label: const Text('Send Usage on WhatsApp'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xff16a34a),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  Widget _usageKpi(String label, String value, Color accent) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: accent.withOpacity(0.14), borderRadius: BorderRadius.circular(12), border: Border.all(color: accent.withOpacity(0.4))),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawingListView() {
    final list = (widget.sheetData['drawings'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    return Column(
      children: list.take(20).map((d) {
        final id = d['id']?.toString() ?? '';
        final title = d['title']?.toString() ?? 'Sketch';
        final emoji = d['emoji']?.toString() ?? '🎨';
        return Container(
          margin: const EdgeInsets.only(bottom: 7),
          child: ListTile(
            tileColor: Colors.white.withOpacity(0.07),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colors.white12)),
            leading: Text(emoji, style: const TextStyle(fontSize: 22)),
            title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5)),
            trailing: const Icon(Icons.brush, color: Color(0xfff472b6), size: 18),
            onTap: () => widget.onOptionSelected?.call('draw_act|open|$id', 'Draw $title'),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLastDrawingView() {
    final art = widget.sheetData['drawing_art'] as Map<String, dynamic>? ?? {};
    final snap = art['snapshot_url']?.toString() ?? '';
    final fb = art['feedback']?.toString() ?? '';
    final waMsg = art['whatsapp_message']?.toString() ?? 'Dekho meri drawing!';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snap.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.network(_resolveSheetImgUrl(snap), height: 180, fit: BoxFit.contain),
          ),
        const SizedBox(height: 10),
        Text(fb, style: const TextStyle(color: Colors.white, fontSize: 13.5)),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () => _openWhatsApp('', waMsg),
          icon: const Icon(Icons.share, size: 17),
          label: const Text('Send Drawing on WhatsApp'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xff16a34a),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  void _applyState(VoidCallback fn) => setState(fn);
}
