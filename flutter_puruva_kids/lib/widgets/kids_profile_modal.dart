import 'package:flutter/material.dart';
import '../services/kids_profile_service.dart';
import '../services/kids_content_sync_service.dart';

/// Friendly Kid Profile Modal for selecting Age (3-12), City, and Gender (Boy/Girl).
/// Shown automatically if Age is missing, and editable anytime from Profile.
class KidsProfileModal extends StatefulWidget {
  final bool isFirstTime;
  const KidsProfileModal({super.key, this.isFirstTime = false});

  static Future<bool?> show(BuildContext context, {bool isFirstTime = false}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: !isFirstTime,
      enableDrag: !isFirstTime,
      backgroundColor: Colors.transparent,
      builder: (_) => KidsProfileModal(isFirstTime: isFirstTime),
    );
  }

  @override
  State<KidsProfileModal> createState() => _KidsProfileModalState();
}

class _KidsProfileModalState extends State<KidsProfileModal> {
  final _nameCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  int _selectedAge = 6;
  String _selectedGender = 'boy';
  String _selectedLanguage = 'hinglish';
  bool _saving = false;

  static const _quickCities = ['Delhi', 'Mumbai', 'Patna', 'Jaipur', 'Lucknow', 'Bengaluru', 'Kolkata'];

  @override
  void initState() {
    super.initState();
    final p = KidsProfileService.instance;
    _nameCtrl.text = p.name;
    _cityCtrl.text = p.city;
    if (p.age != null) _selectedAge = p.age!;
    if (p.gender.isNotEmpty) _selectedGender = p.gender;
    if (p.language.isNotEmpty) _selectedLanguage = p.language;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await KidsProfileService.instance.save(
        name: _nameCtrl.text,
        age: _selectedAge,
        city: _cityCtrl.text.isEmpty ? 'India' : _cityCtrl.text,
        gender: _selectedGender,
        language: _selectedLanguage,
      );
      await KidsContentSyncService.instance.syncIfNeeded(age: _selectedAge, forceRefresh: true);
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xff161230),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: Color(0x558b5cf6), width: 1.5)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text('🌟', style: TextStyle(fontSize: 24)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.isFirstTime ? 'Apna Profile Banao Champ!' : 'Update Kids Profile',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                if (!widget.isFirstTime)
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Aapki age ke hisaab se Puruva best quizzes, puzzles aur stories laayegi!',
              style: TextStyle(color: Colors.white70, fontSize: 12.5),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _nameCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Bachhe ka Naam (Optional)',
                labelStyle: const TextStyle(color: Colors.white60),
                filled: true,
                fillColor: const Color(0xff231d4a),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 14),

            const Text('🎂 Age chuno (3 – 12 saal):', style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(10, (i) {
                final age = i + 3;
                final active = _selectedAge == age;
                return ChoiceChip(
                  label: Text('$age yrs'),
                  selected: active,
                  selectedColor: const Color(0xff6366f1),
                  backgroundColor: const Color(0xff231d4a),
                  labelStyle: TextStyle(color: active ? Colors.white : Colors.white70, fontWeight: FontWeight.bold),
                  onSelected: (_) => setState(() => _selectedAge = age),
                );
              }),
            ),
            const SizedBox(height: 14),

            const Text('👧👦 Gender:', style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('👦 Boy')),
                    selected: _selectedGender == 'boy',
                    selectedColor: const Color(0xff2563eb),
                    backgroundColor: const Color(0xff231d4a),
                    labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    onSelected: (_) => setState(() => _selectedGender = 'boy'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('👧 Girl')),
                    selected: _selectedGender == 'girl',
                    selectedColor: const Color(0xffdb2777),
                    backgroundColor: const Color(0xff231d4a),
                    labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    onSelected: (_) => setState(() => _selectedGender = 'girl'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            const Text('🗣️ AI Reply Language (Puruva kis bhasha mein bole?):', style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final item in const [
                  ('hinglish', '✨ Hinglish'),
                  ('hindi', '🇮🇳 Hindi'),
                  ('english', '🔤 English'),
                ]) ...[
                  Expanded(
                    child: ChoiceChip(
                      label: Center(child: Text(item.$2, style: const TextStyle(fontSize: 12.5))),
                      selected: _selectedLanguage == item.$1,
                      selectedColor: const Color(0xff7c3aed),
                      backgroundColor: const Color(0xff231d4a),
                      labelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      onSelected: (_) => setState(() => _selectedLanguage = item.$1),
                    ),
                  ),
                  if (item.$1 != 'english') const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 14),

            const Text('🏙️ Aap kis City se ho?', style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _quickCities.map((c) {
                final active = _cityCtrl.text.toLowerCase() == c.toLowerCase();
                return ActionChip(
                  label: Text(c),
                  backgroundColor: active ? const Color(0xff059669) : const Color(0xff231d4a),
                  labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
                  onPressed: () => setState(() => _cityCtrl.text = c),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _cityCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Ya apni city type karein (e.g. Varanasi, Pune...)',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                filled: true,
                fillColor: const Color(0xff231d4a),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff10b981),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(
                  _saving ? 'Syncing Age Content...' : 'Save & Start Learning 🚀',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
