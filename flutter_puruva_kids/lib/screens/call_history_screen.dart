import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import '../services/api_client.dart';
import '../services/ai_call_service.dart';
import 'calling_screen.dart';
import 'ai_talk_screen.dart';
import 'direct_chat_screen.dart';
import 'ai_chat_screen.dart';
import '../features/chat/kids_chat_room_screen.dart';

class CallHistoryScreen extends StatefulWidget {
  const CallHistoryScreen({super.key});

  @override
  State<CallHistoryScreen> createState() => _CallHistoryScreenState();
}

class _CallHistoryScreenState extends State<CallHistoryScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<dynamic> _allCalls = [];
  String _selectedFilter = 'All'; // 'All' | 'Incoming' | 'Outgoing' | 'Missed'

  // AI Persona Calls State
  bool _isAiTab = false;
  List<dynamic> _aiCalls = [];
  String _selectedAiFilter = 'All'; // 'All' | 'Outbound Tasks' | 'AI Voice'
  String? _currentlyPlayingCallId;
  bool _isPlayingAudio = false;
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _fetchHistory();
    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlayingAudio = false;
          _currentlyPlayingCallId = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _fetchHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await ApiClient.get('/api/calls/history');
      final aiRes = await AiCallService.getAiCallHistory();

      if (!mounted) return;
      final rawCalls = res is List ? res : [];

      // 100% Strictly isolate Person-to-Person calls from AI/Task calls
      final personCalls = rawCalls.where((c) {
        final callType = (c['call_type'] ?? '').toString().toLowerCase();
        final roomName = (c['room_name'] ?? '').toString().toLowerCase();
        final isCallerSameAsHost = c['caller_user_id'] != null && c['caller_user_id'] == c['host_user_id'];
        final isAi = callType == 'ai' ||
            callType == 'ai_call' ||
            callType == 'task_call' ||
            callType == 'outbound_ai' ||
            roomName.startsWith('ai_') ||
            roomName.startsWith('task_') ||
            c['is_outbound_ai'] == true ||
            isCallerSameAsHost;
        return !isAi;
      }).toList();

      // Ensure AI calls list has only genuine AI calls
      final rawAiCalls = aiRes;
      final sanitizedAiCalls = rawAiCalls.where((c) {
        final callType = (c['call_type'] ?? '').toString().toLowerCase();
        final roomName = (c['room_name'] ?? '').toString().toLowerCase();
        final isCallerSameAsHost = c['caller_user_id'] != null && c['caller_user_id'] == c['host_user_id'];
        return callType == 'ai' ||
            callType == 'ai_call' ||
            callType == 'task_call' ||
            callType == 'outbound_ai' ||
            roomName.startsWith('ai_') ||
            roomName.startsWith('task_') ||
            c['is_outbound_ai'] == true ||
            isCallerSameAsHost ||
            c['persona_id'] != null;
      }).toList();

      setState(() {
        _allCalls = personCalls;
        _aiCalls = sanitizedAiCalls;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not load call history: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _togglePlayRecording(String callId, String filename) async {
    if (filename.isEmpty) return;

    if (_currentlyPlayingCallId == callId && _isPlayingAudio) {
      await _audioPlayer.pause();
      setState(() => _isPlayingAudio = false);
      return;
    }

    try {
      final safeFile = filename.startsWith('recording:') ? filename.replaceFirst('recording:', '') : filename;
      final url = '${ApiClient.baseUrl}/api/ai/recordings/$safeFile';
      setState(() {
        _currentlyPlayingCallId = callId;
        _isPlayingAudio = true;
      });
      await _audioPlayer.stop();
      await _audioPlayer.play(UrlSource(url));
    } catch (e) {
      print('[CallHistory] Error playing recording: $e');
      if (mounted) {
        setState(() {
          _isPlayingAudio = false;
          _currentlyPlayingCallId = null;
        });
      }
    }
  }

  List<dynamic> get _filteredCalls {
    if (_selectedFilter == 'All') return _allCalls;
    return _allCalls.where((c) {
      final isCaller = c['is_caller'] == true;
      final status = (c['status'] ?? '').toString().toLowerCase();

      if (_selectedFilter == 'Missed') {
        return status == 'missed' || status == 'failed' || (status == 'ringing' && c['duration_seconds'] == 0);
      }
      if (_selectedFilter == 'Incoming') {
        return !isCaller;
      }
      if (_selectedFilter == 'Outgoing') {
        return isCaller;
      }
      return true;
    }).toList();
  }

  List<dynamic> get _filteredAiCalls {
    if (_selectedAiFilter == 'All') return _aiCalls;
    return _aiCalls.where((c) {
      final isOutbound = c['is_outbound_ai'] == true || (c['room_name'] ?? '').toString().startsWith('task_');
      if (_selectedAiFilter == 'Outbound Tasks') return isOutbound;
      if (_selectedAiFilter == 'AI Voice') return !isOutbound;
      return true;
    }).toList();
  }

  String _formatDuration(dynamic secondsRaw) {
    final int sec = (secondsRaw is num) ? secondsRaw.toInt() : int.tryParse(secondsRaw?.toString() ?? '0') ?? 0;
    if (sec <= 0) return '0s';
    final mins = sec ~/ 60;
    final remainingSecs = sec % 60;
    if (mins > 0) {
      return '${mins}m ${remainingSecs}s';
    }
    return '${sec}s';
  }

  String _formatTimestamp(dynamic dateStr) {
    if (dateStr == null) return '';
    try {
      final dt = DateTime.parse(dateStr.toString()).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);

      final hourStr = dt.hour > 12 ? (dt.hour - 12).toString() : (dt.hour == 0 ? '12' : dt.hour.toString());
      final amPm = dt.hour >= 12 ? 'PM' : 'AM';
      final minStr = dt.minute.toString().padLeft(2, '0');
      final timeFormatted = '$hourStr:$minStr $amPm';

      if (diff.inDays == 0 && dt.day == now.day) {
        return 'Today, $timeFormatted';
      } else if (diff.inDays == 1 || (diff.inDays == 0 && dt.day != now.day)) {
        return 'Yesterday, $timeFormatted';
      } else {
        return '${dt.day}/${dt.month}/${dt.year} • $timeFormatted';
      }
    } catch (_) {
      return dateStr.toString();
    }
  }

  void _callBack(Map<String, dynamic> call) {
    final otherUserId = call['other_party_user_id']?.toString();
    final otherName = call['other_party_name']?.toString() ?? 'User';
    final rate = (call['rate_per_minute'] ?? 0).toString();

    if (otherUserId == null || otherUserId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot call: User ID unavailable')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CallingScreen(
          hostUserId: otherUserId,
          username: otherName,
          rate: '₹$rate/min',
        ),
      ),
    );
  }

  void _openChat(Map<String, dynamic> call) {
    final otherUserId = call['other_party_user_id']?.toString() ?? 
        (call['caller_user_id'] == ApiClient.user?['id'] ? call['host_user_id'] : call['caller_user_id'])?.toString();
    final otherName = call['other_party_name']?.toString() ?? 
        (call['caller_user_id'] == ApiClient.user?['id'] ? call['host_username'] : call['caller_username'])?.toString() ?? 'User';

    if (otherUserId == null || otherUserId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot open chat: User ID unavailable')),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DirectChatScreen(
          hostUserId: otherUserId,
          hostUsername: otherName,
          isHostOnline: true,
        ),
      ),
    );
  }

  void _openAiChat(Map<String, dynamic> call) {
    final personaId = call['persona_id']?.toString() ?? 'persona_role_companion';
    final personaName = call['persona_name']?.toString() ?? call['title']?.toString() ?? 'Pruva AI Companion';

    if (personaId.toLowerCase().contains('kids')) {
      final uid = ApiClient.user?['id']?.toString() ?? 'guest';
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => KidsChatRoomScreen(
            apiBaseUrl: ApiClient.baseUrl,
            userId: uid,
            title: '🤖 Puruva AI',
            isPuruvaAi: true,
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AiChatScreen(
          personaId: personaId,
          personaName: personaName,
        ),
      ),
    );
  }

  String _sanitizeAvatar(dynamic rawIcon, dynamic rawGender) {
    final s = rawIcon?.toString().trim() ?? '';
    if (s.isEmpty || s == 'neutral_voice' || s == 'admin_shield' || s.length > 4) {
      final g = rawGender?.toString().toLowerCase() ?? '';
      if (g == 'female') return '👩';
      if (g == 'male') return '👨';
      return '👤';
    }
    return s;
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: const Color(0xff080712),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xff080712), Color(0xff180f2d), Color(0xff0f081d)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Top Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Call History',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.white70),
                      onPressed: _fetchHistory,
                    ),
                  ],
                ),
              ),

              // Segmented Tab Switcher: Person Calls vs AI Personas
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _isAiTab = false),
                          child: Container(
                            decoration: BoxDecoration(
                              color: !_isAiTab ? const Color(0xff8b5cf6) : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.people_alt_rounded, size: 16, color: Colors.white),
                                const SizedBox(width: 6),
                                Text(
                                  'Person Calls (${_allCalls.length})',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: !_isAiTab ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _isAiTab = true),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _isAiTab ? const Color(0xff06b6d4) : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.smart_toy_rounded, size: 16, color: Colors.white),
                                const SizedBox(width: 6),
                                Text(
                                  'AI Personas (${_aiCalls.length})',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: _isAiTab ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (!_isAiTab) ...[
                // Filter Chips Bar for P2P Calls
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: ['All', 'Incoming', 'Outgoing', 'Missed'].map((filter) {
                      final isSelected = _selectedFilter == filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            filter,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white60,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                          selected: isSelected,
                          onSelected: (_) => setState(() => _selectedFilter = filter),
                          selectedColor: const Color(0xff8b5cf6),
                          backgroundColor: Colors.white.withOpacity(0.08),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          side: BorderSide.none,
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 8),

                // Calls List / State Views
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(color: Color(0xffa855f7)),
                        )
                      : _errorMessage != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                                    const SizedBox(height: 12),
                                    Text(
                                      _errorMessage!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(color: Colors.white70, fontSize: 14),
                                    ),
                                    const SizedBox(height: 16),
                                    ElevatedButton(
                                      onPressed: _fetchHistory,
                                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xff8b5cf6)),
                                      child: const Text('Try Again'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : _filteredCalls.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.phone_disabled_outlined,
                                        size: 56,
                                        color: Colors.white.withOpacity(0.2),
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'No call records found',
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.6),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Your previous voice calls will appear here',
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.35),
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : RefreshIndicator(
                                  onRefresh: _fetchHistory,
                                  color: const Color(0xffa855f7),
                                  backgroundColor: const Color(0xff1e1238),
                                  child: ListView.builder(
                                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                    itemCount: _filteredCalls.length,
                                    physics: const AlwaysScrollableScrollPhysics(
                                      parent: BouncingScrollPhysics(),
                                    ),
                                    itemBuilder: (context, index) {
                                      final call = _filteredCalls[index];
                                      final isCaller = call['is_caller'] == true;
                                      final status = (call['status'] ?? '').toString().toLowerCase();
                                      final durationSec = (call['duration_seconds'] is num) ? (call['duration_seconds'] as num).toInt() : (int.tryParse(call['duration_seconds']?.toString() ?? '0') ?? 0);
                                      final isMissed = status == 'missed' || status == 'failed' || (durationSec == 0 && status != 'connected');
                                      String otherName = (call['other_party_name'] ?? '').toString().trim();
                                      if (otherName.isEmpty || otherName == 'Unknown User') {
                                        final phone = (call['other_party_phone'] ?? '').toString().trim();
                                        otherName = phone.isNotEmpty ? phone : 'User';
                                      }
                                      final otherIcon = _sanitizeAvatar(call['other_party_icon'], call['other_party_gender']);
                                      final duration = _formatDuration(call['duration_seconds']);
                                      final timestamp = _formatTimestamp(call['started_at'] ?? call['created_at']);
                                      final totalAmount = (call['total_amount'] ?? 0).toString();

                                      IconData directionIcon;
                                      Color iconColor;

                                      if (isMissed) {
                                        directionIcon = Icons.call_missed;
                                        iconColor = Colors.redAccent;
                                      } else if (isCaller) {
                                        directionIcon = Icons.call_made;
                                        iconColor = Colors.blueAccent;
                                      } else {
                                        directionIcon = Icons.call_received;
                                        iconColor = const Color(0xff10b981);
                                      }

                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 12),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.04),
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(
                                            color: Colors.white.withOpacity(0.07),
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            // Avatar / Profile Icon
                                            Container(
                                              width: 46,
                                              height: 46,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: LinearGradient(
                                                  colors: isCaller
                                                      ? [const Color(0xff3b82f6), const Color(0xff1d4ed8)]
                                                      : [const Color(0xffec4899), const Color(0xffbe185d)],
                                                ),
                                              ),
                                              alignment: Alignment.center,
                                              child: Text(
                                                otherIcon,
                                                style: const TextStyle(fontSize: 22),
                                              ),
                                            ),
                                            const SizedBox(width: 14),

                                            // User info and Call Meta
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    otherName,
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 15,
                                                      fontWeight: FontWeight.w700,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      Icon(directionIcon, size: 14, color: iconColor),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        isMissed ? 'Missed' : duration,
                                                        style: TextStyle(
                                                          color: isMissed ? Colors.redAccent : Colors.white60,
                                                          fontSize: 12,
                                                          fontWeight: isMissed ? FontWeight.w600 : FontWeight.w400,
                                                        ),
                                                      ),
                                                      if (!isMissed && totalAmount != '0') ...[
                                                        Text(
                                                          ' • ₹$totalAmount',
                                                          style: const TextStyle(
                                                            color: Color(0xff34d399),
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    timestamp,
                                                    style: TextStyle(
                                                      color: Colors.white.withOpacity(0.4),
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),

                                            // Chat Action
                                            IconButton(
                                              onPressed: () => _openChat(call),
                                              icon: Container(
                                                width: 38,
                                                height: 38,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: const Color(0xff6366f1).withOpacity(0.18),
                                                  border: Border.all(
                                                    color: const Color(0xff6366f1).withOpacity(0.4),
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.chat_bubble_outline_rounded,
                                                  size: 17,
                                                  color: Color(0xffa5b4fc),
                                                ),
                                              ),
                                              tooltip: 'Chat with User',
                                            ),

                                            // Quick Call Back Action
                                            IconButton(
                                              onPressed: () => _callBack(call),
                                              icon: Container(
                                                width: 38,
                                                height: 38,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: const Color(0xff10b981).withOpacity(0.18),
                                                  border: Border.all(
                                                    color: const Color(0xff10b981).withOpacity(0.4),
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.phone,
                                                  size: 18,
                                                  color: Color(0xff34d399),
                                                ),
                                              ),
                                              tooltip: 'Call Back',
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                ),
              ] else ...[
                // AI Calls List
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: CircularProgressIndicator(color: Color(0xff06b6d4)),
                        )
                      : _buildAiCallsList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _getPersonaInfo(dynamic rawPersonaId, [dynamic rawTaskTitle]) {
    final taskTitle = rawTaskTitle?.toString().trim() ?? '';
    final pid = rawPersonaId?.toString().toLowerCase() ?? '';
    final combined = '$pid ${taskTitle.toLowerCase()}';

    String name = taskTitle.isNotEmpty ? taskTitle : 'AI Voice Assistant';
    String icon = '🤖';
    Color color = const Color(0xff06b6d4);

    if (combined.contains('cab') || combined.contains('travel') || combined.contains('fleet') || combined.contains('driver')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'Cab & Fleet Assistant';
      icon = '🚖';
      color = const Color(0xfff59e0b);
    } else if (combined.contains('franchise') || combined.contains('retail') || combined.contains('outlet')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'Franchise Partner Evaluation';
      icon = '🏢';
      color = const Color(0xff8b5cf6);
    } else if (combined.contains('sales') || combined.contains('enterprise') || combined.contains('saas') || combined.contains('b2b')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'Enterprise SaaS Sales';
      icon = '💼';
      color = const Color(0xff2563eb);
    } else if (combined.contains('software') || combined.contains('developer') || combined.contains('recruiter') || combined.contains('tech') || combined.contains('hr')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'Technical Recruiter & HR';
      icon = '💻';
      color = const Color(0xff0284c7);
    } else if (combined.contains('banking') || combined.contains('loan') || combined.contains('credit') || combined.contains('finance')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'SME Lending & Credit Officer';
      icon = '🏦';
      color = const Color(0xff10b981);
    } else if (combined.contains('real_estate') || combined.contains('property') || combined.contains('commercial')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'Commercial Property Consultant';
      icon = '🏠';
      color = const Color(0xfff97316);
    } else if (combined.contains('support') || combined.contains('care') || combined.contains('csat') || combined.contains('retention')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'VIP Customer Care & Retention';
      icon = '🎧';
      color = const Color(0xffec4899);
    } else if (combined.contains('education') || combined.contains('course') || combined.contains('counselor') || combined.contains('edtech')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'EdTech & Career Counselor';
      icon = '🎓';
      color = const Color(0xffa855f7);
    } else if (combined.contains('companion') || combined.contains('romantic')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'Romantic Companion';
      icon = '❤️';
      color = const Color(0xffec4899);
    } else if (combined.contains('kids')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'Kids Learning Buddy';
      icon = '👶';
      color = const Color(0xfff97316);
    } else if (combined.contains('parents')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'Parents Care Assistant';
      icon = '👵';
      color = const Color(0xff10b981);
    } else if (combined.contains('english')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'Spoken English Coach';
      icon = '🗣️';
      color = const Color(0xff8b5cf6);
    } else if (combined.contains('task')) {
      name = taskTitle.isNotEmpty ? taskTitle : 'AI Outbound Task Call';
      icon = '🎯';
      color = const Color(0xff38bdf8);
    }

    return {'name': name, 'icon': icon, 'color': color};
  }

  Widget _buildAiCallsList() {
    final filtered = _filteredAiCalls;

    return Column(
      children: [
        // AI Category / Mode Filter Bar
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: ['All', 'Outbound Tasks', 'AI Voice'].map((filter) {
              final isSelected = _selectedAiFilter == filter;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(
                    filter,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white60,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedAiFilter = filter),
                  selectedColor: const Color(0xff06b6d4),
                  backgroundColor: Colors.white.withOpacity(0.08),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  side: BorderSide.none,
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 4),

        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.smart_toy_outlined, size: 56, color: Colors.white.withOpacity(0.2)),
                      const SizedBox(height: 12),
                      Text(
                        _aiCalls.isEmpty ? 'No AI call records found' : 'No calls matching "$_selectedAiFilter"',
                        style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Your calls with AI Personas will appear here',
                        style: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 13),
                      ),
                      if (_aiCalls.isEmpty) ...[
                        const SizedBox(height: 18),
                        ElevatedButton.icon(
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiTalkScreen())),
                          icon: const Icon(Icons.call, size: 16),
                          label: const Text('Start AI Call'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xff06b6d4),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _fetchHistory,
                  color: const Color(0xff06b6d4),
                  backgroundColor: const Color(0xff180f2d),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: filtered.length,
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    itemBuilder: (context, index) {
                      final call = filtered[index];
          final callId = call['call_id']?.toString() ?? '';
          final personaId = call['persona_id']?.toString() ?? '';
          final taskTitle = call['task_title']?.toString() ?? '';
          final personaMeta = _getPersonaInfo(personaId, taskTitle);
          final duration = _formatDuration(call['duration_seconds']);
          final timestamp = _formatTimestamp(call['started_at'] ?? call['created_at']);
          final memory = call['memory_summary']?.toString() ?? '';
          final recordingFile = call['recording_file']?.toString() ?? '';
          final isPlayingThis = _currentlyPlayingCallId == callId && _isPlayingAudio;
          final isOutbound = call['is_outbound_ai'] == true || (call['room_name'] ?? '').toString().startsWith('task_call_');
          final totalAmount = (call['total_amount'] ?? 0).toString();
          final matchScore = int.tryParse(call['match_score']?.toString() ?? '0') ?? 0;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: (personaMeta['color'] as Color).withOpacity(0.2), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (personaMeta['color'] as Color).withOpacity(0.18),
                        border: Border.all(color: (personaMeta['color'] as Color).withOpacity(0.5)),
                      ),
                      alignment: Alignment.center,
                      child: Text(personaMeta['icon'] as String, style: const TextStyle(fontSize: 22)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  personaMeta['name'] as String,
                                  style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (matchScore > 0) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xff10b981).withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xff10b981).withOpacity(0.5)),
                                  ),
                                  child: Text(
                                    '$matchScore% Match',
                                    style: const TextStyle(color: Color(0xff34d399), fontSize: 10, fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: isOutbound ? const Color(0xff38bdf8).withOpacity(0.15) : const Color(0xffa855f7).withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isOutbound ? 'Outbound AI' : 'AI Voice',
                                  style: TextStyle(
                                    color: isOutbound ? const Color(0xff38bdf8) : const Color(0xffc084fc),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '$timestamp • $duration',
                                style: TextStyle(color: Colors.white.withOpacity(0.45), fontSize: 11.5),
                              ),
                              if (!isOutbound && totalAmount != '0' && totalAmount != '0.00') ...[
                                Text(
                                  ' • ₹$totalAmount',
                                  style: const TextStyle(
                                    color: Color(0xff34d399),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Play Recording Action
                    if (recordingFile.isNotEmpty)
                      IconButton(
                        onPressed: () => _togglePlayRecording(callId, recordingFile),
                        icon: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isPlayingThis ? Colors.amber.withOpacity(0.2) : const Color(0xff06b6d4).withOpacity(0.18),
                            border: Border.all(color: isPlayingThis ? Colors.amber : const Color(0xff06b6d4)),
                          ),
                          child: Icon(
                            isPlayingThis ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            size: 20,
                            color: isPlayingThis ? Colors.amber : const Color(0xff06b6d4),
                          ),
                        ),
                        tooltip: isPlayingThis ? 'Pause Recording' : 'Listen Recording',
                      ),
                    // Chat with AI Persona Action
                    IconButton(
                      onPressed: () => _openAiChat(call),
                      icon: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xff8b5cf6).withOpacity(0.18),
                          border: Border.all(color: const Color(0xff8b5cf6).withOpacity(0.5)),
                        ),
                        child: const Icon(Icons.chat_bubble_outline_rounded, size: 17, color: Color(0xffc084fc)),
                      ),
                      tooltip: 'Chat with AI Persona',
                    ),

                    IconButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiTalkScreen())),
                      icon: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xff10b981).withOpacity(0.18),
                          border: Border.all(color: const Color(0xff10b981)),
                        ),
                        child: const Icon(Icons.phone_in_talk_rounded, size: 18, color: Color(0xff34d399)),
                      ),
                      tooltip: 'Call Persona Again',
                    ),
                  ],
                ),
                if (memory.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white.withOpacity(0.06)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('🧠 ', style: TextStyle(fontSize: 12)),
                        Expanded(
                          child: Text(
                            memory,
                            style: const TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.3),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
                    );
                  },
                ),
              ),
        ),
      ],
    );
  }
}
