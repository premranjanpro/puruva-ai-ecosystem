import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../features/chat/kids_chat_room_screen.dart';
import '../services/api_client.dart';
import '../services/kids_content_sync_service.dart';

class AllDrawingsScreen extends StatefulWidget {
  final String userId;
  final String apiBaseUrl;
  final void Function(Map<String, dynamic> sketchCard)? onSelectDrawing;

  const AllDrawingsScreen({
    super.key,
    this.userId = '',
    this.apiBaseUrl = '',
    this.onSelectDrawing,
  });

  @override
  State<AllDrawingsScreen> createState() => _AllDrawingsScreenState();
}

class _AllDrawingsScreenState extends State<AllDrawingsScreen> {
  String _selectedCategory = 'All';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ensureLoaded();
  }

  Future<void> _ensureLoaded() async {
    if (KidsContentSyncService.instance.drawingSketches.isNotEmpty) return;
    setState(() => _loading = true);
    try {
      await KidsContentSyncService.instance.syncIfNeeded();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Map<String, dynamic> _toStudyCard(Map<String, dynamic> raw) {
    final id = (raw['id'] ?? '').toString();
    final title = (raw['title'] ?? raw['title_en'] ?? 'Drawing Sketch').toString();
    final catLabel = (raw['category'] ?? raw['group_name'] ?? 'Drawing Studio').toString();
    final img = (raw['image_url'] ?? '').toString();
    final emoji = (raw['emoji'] ?? '🎨').toString();
    final mode = (raw['drawing_mode'] ?? 'tap_fill').toString();
    return {
      'id': id,
      'category': 'drawing_sketch',
      'bubbleType': 'drawing_canvas',
      'emoji': emoji,
      'title': title,
      'subtitle': '$catLabel • Mode: $mode',
      'imageUrl': img,
      'drawingMode': mode,
      'rewardStars': 3,
      'voiceText': 'Chalo $title draw aur color karte hain!',
    };
  }

  void _handleSelect(Map<String, dynamic> raw) {
    HapticFeedback.lightImpact();
    final card = _toStudyCard(raw);
    if (widget.onSelectDrawing != null) {
      widget.onSelectDrawing!(card);
      Navigator.pop(context);
      return;
    }
    final uid = widget.userId.isNotEmpty
        ? widget.userId
        : (ApiClient.user?['id']?.toString() ?? 'kid');
    final base = widget.apiBaseUrl.isNotEmpty ? widget.apiBaseUrl : ApiClient.baseUrl;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => KidsChatRoomScreen(
          apiBaseUrl: base,
          userId: uid,
          title: '🎨 ${(raw['title'] ?? 'Drawing Studio').toString()}',
          isPuruvaAi: true,
          initialCategory: 'drawing_sketch',
          initialStudyCard: card,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sketches = KidsContentSyncService.instance.drawingSketches;
    final dynamicCats = sketches
        .map((s) => (s['category'] ?? s['group_name'] ?? 'General').toString().trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList();
    final categories = ['All', ...dynamicCats];

    final filtered = sketches.where((s) {
      if (_selectedCategory == 'All') return true;
      final c = (s['category'] ?? s['group_name'] ?? 'General').toString().trim();
      return c.toLowerCase() == _selectedCategory.toLowerCase();
    }).toList();

    final base = widget.apiBaseUrl.isNotEmpty ? widget.apiBaseUrl : ApiClient.baseUrl;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.palette_rounded, color: Color(0xFFF472B6), size: 22),
            const SizedBox(width: 8),
            Text(
              'Drawing Studio (${sketches.length} Sketches)',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final cat = categories[i];
                    final isSel = _selectedCategory == cat;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedCategory = cat),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: isSel
                              ? const LinearGradient(colors: [Color(0xFFBE185D), Color(0xFFF43F5E)])
                              : null,
                          color: isSel ? null : Colors.white.withOpacity(0.06),
                          border: Border.all(
                            color: isSel ? const Color(0xFFF472B6) : Colors.white12,
                          ),
                        ),
                        child: Text(
                          cat,
                          style: TextStyle(
                            color: isSel ? Colors.white : Colors.white70,
                            fontSize: 12,
                            fontWeight: isSel ? FontWeight.w800 : FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: _loading && filtered.isEmpty
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFFF472B6)))
                  : filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'No sketches found in this category!',
                            style: TextStyle(color: Colors.white60, fontSize: 14),
                          ),
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.92,
                          ),
                          itemCount: filtered.length,
                          itemBuilder: (_, idx) {
                            final s = filtered[idx];
                            final title = (s['title'] ?? 'Sketch').toString();
                            final cat = (s['category'] ?? s['group_name'] ?? 'Drawing').toString();
                            final emoji = (s['emoji'] ?? '🎨').toString();
                            final img = (s['image_url'] ?? '').toString();
                            final resolvedImg = img.startsWith('http')
                                ? img
                                : (img.isNotEmpty ? '$base$img' : '');
                            return GestureDetector(
                              onTap: () => _handleSelect(s),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  gradient: LinearGradient(
                                    colors: [
                                      const Color(0xFFBE185D).withOpacity(0.24),
                                      const Color(0xFF1E1B4B).withOpacity(0.85),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  border: Border.all(color: const Color(0xFFF472B6).withOpacity(0.45)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          width: double.infinity,
                                          color: Colors.black26,
                                          child: resolvedImg.isNotEmpty
                                              ? Image.network(
                                                  resolvedImg,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) => Center(
                                                    child: Text(emoji, style: const TextStyle(fontSize: 38)),
                                                  ),
                                                )
                                              : Center(
                                                  child: Text(emoji, style: const TextStyle(fontSize: 38)),
                                                ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            cat,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: Colors.white60, fontSize: 11),
                                          ),
                                        ),
                                        const Text(
                                          'DRAW 🎨',
                                          style: TextStyle(
                                            color: Color(0xFFF472B6),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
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
      ),
    );
  }
}
