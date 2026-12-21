import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/signalr_service.dart';
import 'game_registry.dart';
import 'multiplayer_score_bar.dart';

// ── 10 New Kids Educational Games (Solo + 2-Player Online Ready) ─────────────

class ColorDashGame extends BaseGame {
  @override String get id => 'color_dash';
  @override String get title => 'Color Dash';
  @override String get subtitle => 'Tap the requested color fast!';
  @override String get category => 'Ages 3–5';
  @override IconData get icon => Icons.palette_rounded;
  @override List<Color> get gradient => const [Color(0xFF047857), Color(0xFF10B981)];
  @override Widget buildGameScreen(BuildContext context) => const _SpeedQuizMiniGame(gameId: 'color_dash', title: 'Color Dash', mode: _MiniMode.colorDash);
}

class ShapeFinderGame extends BaseGame {
  @override String get id => 'shape_finder';
  @override String get title => 'Shape Finder';
  @override String get subtitle => 'Spot the right shape quickly!';
  @override String get category => 'Ages 3–5';
  @override IconData get icon => Icons.category_rounded;
  @override List<Color> get gradient => const [Color(0xFF0E7490), Color(0xFF06B6D4)];
  @override Widget buildGameScreen(BuildContext context) => const _SpeedQuizMiniGame(gameId: 'shape_finder', title: 'Shape Finder', mode: _MiniMode.shapeFinder);
}

class CountCrittersGame extends BaseGame {
  @override String get id => 'count_critters';
  @override String get title => 'Count Critters';
  @override String get subtitle => 'Count cute emojis & tap!';
  @override String get category => 'Ages 3–6';
  @override IconData get icon => Icons.pets_rounded;
  @override List<Color> get gradient => const [Color(0xFFB45309), Color(0xFFD97706)];
  @override Widget buildGameScreen(BuildContext context) => const _SpeedQuizMiniGame(gameId: 'count_critters', title: 'Count Critters', mode: _MiniMode.countCritters);
}

class FruitBasketGame extends BaseGame {
  @override String get id => 'fruit_catch';
  @override String get title => 'Fruit Basket';
  @override String get subtitle => 'Pick healthy fruits only!';
  @override String get category => 'Ages 4–7';
  @override IconData get icon => Icons.eco_rounded;
  @override List<Color> get gradient => const [Color(0xFF15803D), Color(0xFF22C55E)];
  @override Widget buildGameScreen(BuildContext context) => const _SpeedQuizMiniGame(gameId: 'fruit_catch', title: 'Fruit Basket', mode: _MiniMode.fruitCatch);
}

class EmojiRiddleGame extends BaseGame {
  @override String get id => 'emoji_riddle';
  @override String get title => 'Emoji Riddle';
  @override String get subtitle => 'Guess the clue from emojis!';
  @override String get category => 'Ages 5–9';
  @override IconData get icon => Icons.psychology_alt_rounded;
  @override List<Color> get gradient => const [Color(0xFF4338CA), Color(0xFF6366F1)];
  @override Widget buildGameScreen(BuildContext context) => const _SpeedQuizMiniGame(gameId: 'emoji_riddle', title: 'Emoji Riddle', mode: _MiniMode.emojiRiddle);
}

class OddOneOutGame extends BaseGame {
  @override String get id => 'odd_one_out';
  @override String get title => 'Odd One Out';
  @override String get subtitle => 'Find the 1 different emoji!';
  @override String get category => 'Ages 5–9';
  @override IconData get icon => Icons.grid_view_rounded;
  @override List<Color> get gradient => const [Color(0xFFBE185D), Color(0xFFEC4899)];
  @override Widget buildGameScreen(BuildContext context) => const _SpeedQuizMiniGame(gameId: 'odd_one_out', title: 'Odd One Out', mode: _MiniMode.oddOneOut);
}

class PatternPopGame extends BaseGame {
  @override String get id => 'pattern_pop';
  @override String get title => 'Pattern Pop';
  @override String get subtitle => 'Complete the next pattern!';
  @override String get category => 'Ages 6–10';
  @override IconData get icon => Icons.auto_awesome_mosaic_rounded;
  @override List<Color> get gradient => const [Color(0xFF6D28D9), Color(0xFFA855F7)];
  @override Widget buildGameScreen(BuildContext context) => const _SpeedQuizMiniGame(gameId: 'pattern_pop', title: 'Pattern Pop', mode: _MiniMode.patternPop);
}

class TableSprintGame extends BaseGame {
  @override String get id => 'table_sprint';
  @override String get title => 'Table Sprint';
  @override String get subtitle => 'Fast multiplication duel!';
  @override String get category => 'Ages 7–12';
  @override IconData get icon => Icons.flash_on_rounded;
  @override List<Color> get gradient => const [Color(0xFFDC2626), Color(0xFFEA580C)];
  @override Widget buildGameScreen(BuildContext context) => const _SpeedQuizMiniGame(gameId: 'table_sprint', title: 'Table Sprint', mode: _MiniMode.tableSprint);
}

class SpellingBeeGame extends BaseGame {
  @override String get id => 'spelling_bee';
  @override String get title => 'Spelling Bee';
  @override String get subtitle => 'Pick the correct spelling!';
  @override String get category => 'Ages 7–12';
  @override IconData get icon => Icons.spellcheck_rounded;
  @override List<Color> get gradient => const [Color(0xFF0369A1), Color(0xFF0284C7)];
  @override Widget buildGameScreen(BuildContext context) => const _SpeedQuizMiniGame(gameId: 'spelling_bee', title: 'Spelling Bee', mode: _MiniMode.spellingBee);
}

class BuddyTicTacToeGame extends BaseGame {
  @override String get id => 'tic_tac_toe';
  @override String get title => 'Buddy Tic-Tac-Toe';
  @override String get subtitle => 'Lion vs Panda classic duel!';
  @override String get category => 'Ages 5–12';
  @override IconData get icon => Icons.tag_rounded;
  @override List<Color> get gradient => const [Color(0xFF4338CA), Color(0xFF7C3AED)];
  @override Widget buildGameScreen(BuildContext context) => const TicTacToeScreen();
}

enum _MiniMode { colorDash, shapeFinder, countCritters, fruitCatch, emojiRiddle, oddOneOut, patternPop, tableSprint, spellingBee }

class _SpeedQuizMiniGame extends StatefulWidget {
  final String gameId;
  final String title;
  final _MiniMode mode;
  final String? roomId;
  final String? opponentName;
  final int? seed;

  const _SpeedQuizMiniGame({
    required this.gameId,
    required this.title,
    required this.mode,
    this.roomId,
    this.opponentName,
    this.seed,
  });

  @override
  State<_SpeedQuizMiniGame> createState() => _SpeedQuizMiniGameState();
}

class _SpeedQuizMiniGameState extends State<_SpeedQuizMiniGame> {
  late Random _rng;
  int _score = 0;
  int _opponentScore = 0;
  int _secondsLeft = 45;
  int _round = 0;
  bool _finished = false;
  String _prompt = '';
  List<String> _options = [];
  String _answer = '';
  String _feedback = '';
  Timer? _timer;
  StreamSubscription<Map<String, dynamic>>? _mpSub;

  @override
  void initState() {
    super.initState();
    _rng = widget.seed != null ? Random(widget.seed!) : Random();
    if (widget.roomId != null && widget.roomId!.isNotEmpty) {
      SignalRService().joinGameRoom(widget.roomId!);
      _mpSub = SignalRService().gameEventStream.listen((evt) {
        if (evt['roomId'] != widget.roomId) return;
        final payload = evt['payload'];
        if (payload is Map && payload['score'] is num && mounted) {
          setState(() => _opponentScore = (payload['score'] as num).toInt());
        }
      });
    }
    _nextRound();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _finished = true);
      } else {
        setState(() {
          _secondsLeft--;
          final isOnlineHuman = widget.roomId != null && widget.roomId!.isNotEmpty && !widget.roomId!.startsWith('bot_');
          if (!isOnlineHuman && _secondsLeft % 4 == 0 && _rng.nextBool()) {
            _opponentScore += 10;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _mpSub?.cancel();
    if (widget.roomId != null && widget.roomId!.isNotEmpty) {
      SignalRService().leaveGameRoom(widget.roomId!);
    }
    super.dispose();
  }

  void _nextRound() {
    _round++;
    switch (widget.mode) {
      case _MiniMode.colorDash:
        final items = [('RED', '🔴'), ('BLUE', '🔵'), ('GREEN', '🟢'), ('YELLOW', '🟡')];
        final pick = items[_rng.nextInt(items.length)];
        _prompt = 'Tap ${pick.$1}!';
        _answer = pick.$2;
        _options = items.map((e) => e.$2).toList()..shuffle(_rng);
      case _MiniMode.shapeFinder:
        final items = [('Circle', '⚪'), ('Triangle', '🔺'), ('Star', '⭐'), ('Square', '🟦')];
        final pick = items[_rng.nextInt(items.length)];
        _prompt = 'Find ${pick.$1}!';
        _answer = pick.$2;
        _options = items.map((e) => e.$2).toList()..shuffle(_rng);
      case _MiniMode.countCritters:
        final emojis = ['🐼', '🦁', '🐸', '🦋', '🐥'];
        final e = emojis[_rng.nextInt(emojis.length)];
        final cnt = 2 + _rng.nextInt(6);
        _prompt = List.filled(cnt, e).join(' ');
        _answer = '$cnt';
        final opts = <String>{'$cnt'};
        while (opts.length < 4) { opts.add('${1 + _rng.nextInt(9)}'); }
        _options = opts.toList()..shuffle(_rng);
      case _MiniMode.fruitCatch:
        final good = ['🍎', '🍌', '🍇', '🥭', '🍓'];
        final junk = ['🍔', '🍟', '🥤', '🍩'];
        final g = good[_rng.nextInt(good.length)];
        _prompt = 'Tap the healthy fruit!';
        _answer = g;
        final j = (List<String>.from(junk)..shuffle(_rng)).take(3).toList();
        _options = [g, ...j]..shuffle(_rng);
      case _MiniMode.emojiRiddle:
        final riddles = [
          ('👑 + 🦁', 'Lion', ['Lion', 'Cat', 'Fish', 'Crow']),
          ('🐘 + 💧', 'Elephant', ['Elephant', 'Ant', 'Bee', 'Frog']),
          ('☀️ + 🌈', 'Rainbow', ['Rainbow', 'Snow', 'Night', 'Book']),
          ('🚀 + 🌙', 'Rocket', ['Rocket', 'Car', 'Boat', 'Train']),
        ];
        final r = riddles[_rng.nextInt(riddles.length)];
        _prompt = 'Guess: ${r.$1}';
        _answer = r.$2;
        _options = List<String>.from(r.$3)..shuffle(_rng);
      case _MiniMode.oddOneOut:
        final pairs = [('🍎', '🍅'), ('🐶', '🐺'), ('⭐', '🌟'), ('😀', '😄')];
        final p = pairs[_rng.nextInt(pairs.length)];
        _prompt = 'Find the odd one out!';
        _answer = p.$2;
        _options = [p.$1, p.$1, p.$1, p.$2]..shuffle(_rng);
      case _MiniMode.patternPop:
        final start = 2 + _rng.nextInt(5);
        final step = 2 + _rng.nextInt(3);
        _prompt = '$start, ${start + step}, ${start + step * 2}, ?';
        final ans = start + step * 3;
        _answer = '$ans';
        _options = ['$ans', '${ans + 1}', '${ans - 1}', '${ans + 2}']..shuffle(_rng);
      case _MiniMode.tableSprint:
        final a = 2 + _rng.nextInt(9);
        final b = 2 + _rng.nextInt(9);
        final ans = a * b;
        _prompt = '$a × $b = ?';
        _answer = '$ans';
        final opts = <String>{'$ans'};
        while (opts.length < 4) { opts.add('${max(1, ans + _rng.nextInt(10) - 5)}'); }
        _options = opts.toList()..shuffle(_rng);
      case _MiniMode.spellingBee:
        final words = [
          ('🍎 Fruit', 'APPLE', ['APPLE', 'APLE', 'APPEL', 'APLLE']),
          ('🦁 King', 'LION', ['LION', 'LOIN', 'LYON', 'LIEN']),
          ('📚 Read', 'BOOK', ['BOOK', 'BOK', 'BOOCK', 'BUOK']),
          ('⭐ Sky', 'STAR', ['STAR', 'STARE', 'STR', 'SATR']),
        ];
        final w = words[_rng.nextInt(words.length)];
        _prompt = 'Pick right spelling (${w.$1})';
        _answer = w.$2;
        _options = List<String>.from(w.$3)..shuffle(_rng);
    }
  }

  void _tap(String opt) {
    if (_finished) return;
    HapticFeedback.lightImpact();
    if (opt == _answer) {
      setState(() {
        _score += 10;
        _feedback = '✅ Shabash! +10';
      });
      if (widget.roomId != null && widget.roomId!.isNotEmpty) {
        SignalRService().sendGameEvent(roomId: widget.roomId!, eventType: 'score', payload: {'score': _score});
      }
    } else {
      setState(() => _feedback = 'Oops! Correct: $_answer');
    }
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted && !_finished) setState(() => _nextRound());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF09071A),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              MultiplayerScoreBar(
                gameTitle: widget.title,
                myScore: _score,
                opponentScore: _opponentScore,
                opponentName: widget.opponentName ?? 'AI Buddy',
                secondsLeft: _secondsLeft,
                onExit: () => Navigator.pop(context),
              ),
              const SizedBox(height: 18),
              Text(widget.title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
              Text('Round $_round', style: const TextStyle(color: Colors.white54, fontSize: 13)),
              const Spacer(),
              if (!_finished) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF14112C),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Text(_prompt, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 12),
                Text(_feedback, style: const TextStyle(color: Color(0xFFFBBF24), fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 18),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 2.0,
                  children: _options.map((opt) => ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E293B),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFF334155), width: 1.5)),
                    ),
                    onPressed: () => _tap(opt),
                    child: Text(opt, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  )).toList(),
                ),
              ] else ...[
                Text(
                  _score >= _opponentScore ? '🏆 You Win!' : '👏 Great Effort!',
                  style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 28, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                Text(
                  'You: ⭐ $_score  vs  ${widget.opponentName ?? 'AI Buddy'}: ⭐ $_opponentScore',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _score = 0;
                          _opponentScore = 0;
                          _secondsLeft = 45;
                          _round = 0;
                          _finished = false;
                          _feedback = '';
                          _nextRound();
                        });
                        _timer?.cancel();
                        _timer = Timer.periodic(const Duration(seconds: 1), (t) {
                          if (!mounted) return;
                          if (_secondsLeft <= 1) {
                            t.cancel();
                            setState(() => _finished = true);
                          } else {
                            setState(() {
                              _secondsLeft--;
                              final isOnlineHuman = widget.roomId != null && widget.roomId!.isNotEmpty && !widget.roomId!.startsWith('bot_');
                              if (!isOnlineHuman && _secondsLeft % 4 == 0 && _rng.nextBool()) {
                                _opponentScore += 10;
                              }
                            });
                          }
                        });
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
                      child: const Text('Play Again', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981), padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
                      child: const Text('Done', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ],
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

class TicTacToeScreen extends StatefulWidget {
  final String? roomId;
  final String mySymbol;
  const TicTacToeScreen({super.key, this.roomId, this.mySymbol = '🦁'});

  @override
  State<TicTacToeScreen> createState() => _TicTacToeScreenState();
}

class _TicTacToeScreenState extends State<TicTacToeScreen> {
  List<String> _board = List.filled(9, '');
  String _turn = '🦁';
  String _winner = '';
  StreamSubscription<Map<String, dynamic>>? _mpSub;

  @override
  void initState() {
    super.initState();
    if (widget.roomId != null && widget.roomId!.isNotEmpty) {
      SignalRService().joinGameRoom(widget.roomId!);
      _mpSub = SignalRService().gameEventStream.listen((evt) {
        if (evt['roomId'] != widget.roomId || evt['eventType'] != 'move') return;
        final payload = evt['payload'];
        if (payload is Map && payload['cell'] is num && mounted) {
          final cell = (payload['cell'] as num).toInt();
          final sym = (payload['symbol'] ?? (_turn == '🦁' ? '🐼' : '🦁')).toString();
          if (cell >= 0 && cell < 9 && _board[cell].isEmpty && _winner.isEmpty) {
            setState(() {
              _board[cell] = sym;
              _winner = _checkWinner();
              if (_winner.isEmpty) _turn = sym == '🦁' ? '🐼' : '🦁';
            });
          }
        }
      });
    }
  }

  @override
  void dispose() {
    _mpSub?.cancel();
    if (widget.roomId != null && widget.roomId!.isNotEmpty) {
      SignalRService().leaveGameRoom(widget.roomId!);
    }
    super.dispose();
  }

  void _tapCell(int i) {
    if (_board[i].isNotEmpty || _winner.isNotEmpty) return;
    final isOnline = widget.roomId != null && widget.roomId!.isNotEmpty;
    if (isOnline && _turn != widget.mySymbol) return;
    final sym = _turn;
    setState(() {
      _board[i] = sym;
      _winner = _checkWinner();
      if (_winner.isEmpty) _turn = sym == '🦁' ? '🐼' : '🦁';
    });
    if (isOnline) {
      SignalRService().sendGameEvent(roomId: widget.roomId!, eventType: 'move', payload: {'cell': i, 'symbol': sym});
    }
  }

  String _checkWinner() {
    const lines = [
      [0, 1, 2], [3, 4, 5], [6, 7, 8],
      [0, 3, 6], [1, 4, 7], [2, 5, 8],
      [0, 4, 8], [2, 4, 6],
    ];
    for (final l in lines) {
      if (_board[l[0]].isNotEmpty && _board[l[0]] == _board[l[1]] && _board[l[1]] == _board[l[2]]) {
        return _board[l[0]];
      }
    }
    return _board.every((c) => c.isNotEmpty) ? 'Draw' : '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF09071A),
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Buddy Tic-Tac-Toe')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _winner.isEmpty ? 'Turn: $_turn' : (_winner == 'Draw' ? '🤝 Draw!' : '🏆 $_winner Wins!'),
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 280,
                height: 280,
                child: GridView.builder(
                  itemCount: 9,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => _tapCell(i),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF14112C),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Colors.white24),
                      ),
                      alignment: Alignment.center,
                      child: Text(_board[i], style: const TextStyle(fontSize: 40)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => setState(() { _board = List.filled(9, ''); _turn = '🦁'; _winner = ''; }),
                child: const Text('Play Again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
