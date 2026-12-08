import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../services/api_client.dart';
import '../widgets/premium_widgets.dart';

class UpiRechargeScreen extends StatefulWidget {
  final List<dynamic>? preloadedUpiAccounts;

  const UpiRechargeScreen({super.key, this.preloadedUpiAccounts});

  @override
  State<UpiRechargeScreen> createState() => _UpiRechargeScreenState();
}

class _UpiRechargeScreenState extends State<UpiRechargeScreen> {
  final _amountController = TextEditingController(text: '200');
  final _utrController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  List<dynamic> _upiAccounts = [];
  int _selectedAccountIndex = 0;
  File? _receiptImage;
  bool _loading = false;
  bool _submitting = false;

  final List<int> _quickAmounts = [100, 200, 500, 1000, 2000];

  @override
  void initState() {
    super.initState();
    if (widget.preloadedUpiAccounts != null && widget.preloadedUpiAccounts!.isNotEmpty) {
      _upiAccounts = widget.preloadedUpiAccounts!;
    } else {
      _fetchPaymentMethods();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _utrController.dispose();
    super.dispose();
  }

  Future<void> _fetchPaymentMethods() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.get('/api/payments/methods');
      if (res != null && res['active_upi_accounts'] != null) {
        setState(() {
          _upiAccounts = res['active_upi_accounts'] as List<dynamic>;
          _selectedAccountIndex = 0;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load UPI details: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic> get _currentAccountConfig {
    if (_upiAccounts.isEmpty) return {};
    final acc = _upiAccounts[_selectedAccountIndex];
    if (acc['config_json'] is String) {
      try {
        return jsonDecode(acc['config_json']);
      } catch (_) {
        return {};
      }
    } else if (acc['config_json'] is Map) {
      return Map<String, dynamic>.from(acc['config_json']);
    }
    return {};
  }

  String get _currentUpiId {
    final cfg = _currentAccountConfig;
    return cfg['upi_id']?.toString() ?? 'pruva@ybl';
  }

  String get _currentBusinessName {
    final cfg = _currentAccountConfig;
    return cfg['business_name']?.toString() ?? 'Pruva Voice Technologies';
  }

  String get _currentQrImageUrl {
    final cfg = _currentAccountConfig;
    return cfg['qr_image_url']?.toString() ?? '';
  }

  String get _currentAccountTitle {
    if (_upiAccounts.isEmpty) return 'UPI Payment';
    final acc = _upiAccounts[_selectedAccountIndex];
    return acc['display_name']?.toString() ?? acc['provider_name']?.toString() ?? 'UPI Payment';
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          _receiptImage = File(picked.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not capture image: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _submitRecharge() async {
    final amountText = _amountController.text.trim();
    final utrText = _utrController.text.trim();

    final amount = double.tryParse(amountText);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid recharge amount'), backgroundColor: Colors.orangeAccent),
      );
      return;
    }

    if (utrText.isEmpty || utrText.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter valid 12-digit UTR / Reference number'), backgroundColor: Colors.orangeAccent),
      );
      return;
    }

    final userId = ApiClient.user?['id']?.toString();
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User session not found. Please log in again.'), backgroundColor: Colors.redAccent),
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/payments/upi-recharge');
      final request = http.MultipartRequest('POST', uri);

      if (ApiClient.token != null) {
        request.headers['Authorization'] = 'Bearer ${ApiClient.token}';
      }

      request.fields['user_id'] = userId;
      request.fields['amount'] = amount.toStringAsFixed(2);
      request.fields['utr_number'] = utrText;
      request.fields['upi_id'] = _currentUpiId;
      request.fields['business_name'] = _currentBusinessName;

      if (_receiptImage != null) {
        request.files.add(
          await http.MultipartFile.fromPath('receipt_file', _receiptImage!.path),
        );
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (!mounted) return;
        _showSuccessDialog();
      } else {
        String msg = 'Failed to submit request';
        try {
          final body = jsonDecode(response.body);
          if (body['message'] != null) msg = body['message'];
        } catch (_) {}
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Submission error: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xff1a1429),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Colors.purpleAccent, width: 1.5)),
        title: Row(
          children: const [
            Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 30),
            SizedBox(width: 10),
            Text('Request Submitted', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your UPI payment recharge request has been sent for admin verification.',
              style: TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Amount: ₹${_amountController.text}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('UTR: ${_utrController.text}', style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 4),
                  const Text('Status: PENDING REVIEW', style: TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Once admin approves your receipt, the balance will be instantly added to your wallet.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purpleAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context, true); // Return true to trigger wallet refresh
            },
            child: const Text('Back to Wallet', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final curAmount = double.tryParse(_amountController.text.trim()) ?? 0;
    final qrData = 'upi://pay?pa=$_currentUpiId&pn=${Uri.encodeComponent(_currentBusinessName)}&am=${curAmount > 0 ? curAmount.toStringAsFixed(2) : ""}&cu=INR';
    final fallbackQrUrl = 'https://api.qrserver.com/v1/create-qr-code/?size=280x280&data=${Uri.encodeComponent(qrData)}';
    final activeQrUrl = _currentQrImageUrl.isNotEmpty ? _currentQrImageUrl : fallbackQrUrl;

    return PremiumScaffold(
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.purpleAccent))
          : ListView(
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 4),
                    const Text('Manual UPI Recharge', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 16),

                // Multiple UPI Account Selector
                if (_upiAccounts.length > 1) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.account_balance_rounded, color: Colors.purpleAccent, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<int>(
                              value: _selectedAccountIndex,
                              dropdownColor: const Color(0xff1d1430),
                              isExpanded: true,
                              items: List.generate(_upiAccounts.length, (idx) {
                                final acc = _upiAccounts[idx];
                                return DropdownMenuItem(
                                  value: idx,
                                  child: Text(
                                    acc['display_name'] ?? acc['provider_name'] ?? 'Account ${idx + 1}',
                                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                                  ),
                                );
                              }),
                              onChanged: (val) {
                                if (val != null) setState(() => _selectedAccountIndex = val);
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Step 1: Select Amount
                PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: Colors.purpleAccent.withOpacity(0.3), borderRadius: BorderRadius.circular(6)),
                            child: const Text('STEP 1', style: TextStyle(color: Colors.purpleAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 8),
                          const Text('Enter Recharge Amount', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          prefixIcon: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 14),
                            child: Text('₹', style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.purpleAccent)),
                          ),
                          prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                          hintText: '0',
                          hintStyle: const TextStyle(color: Colors.white30),
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.06),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: _quickAmounts.map((amt) {
                          final isSelected = _amountController.text.trim() == amt.toString();
                          return ActionChip(
                            label: Text('₹$amt', style: TextStyle(color: isSelected ? Colors.white : Colors.white70, fontWeight: FontWeight.bold)),
                            backgroundColor: isSelected ? Colors.purpleAccent : Colors.white.withOpacity(0.06),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isSelected ? Colors.purpleAccent : Colors.white12)),
                            onPressed: () {
                              setState(() {
                                _amountController.text = amt.toString();
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Step 2: Scan QR & Pay
                PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: Colors.cyanAccent.withOpacity(0.3), borderRadius: BorderRadius.circular(6)),
                            child: const Text('STEP 2', style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 8),
                          const Text('Scan QR or Copy UPI ID', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(_currentBusinessName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
                      const SizedBox(height: 4),
                      Text('Account: $_currentAccountTitle', style: const TextStyle(fontSize: 12, color: Colors.white54)),
                      const SizedBox(height: 14),

                      // QR Code Container
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(color: Colors.purpleAccent.withOpacity(0.3), blurRadius: 16, offset: const Offset(0, 4)),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            activeQrUrl,
                            width: 200,
                            height: 200,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Container(
                              width: 200,
                              height: 200,
                              color: Colors.grey.shade200,
                              child: const Center(child: Text('QR unavailable', style: TextStyle(color: Colors.black54))),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // UPI ID with Copy Button
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.fingerprint_rounded, color: Colors.cyanAccent, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('UPI ID / VPA', style: TextStyle(fontSize: 11, color: Colors.white54)),
                                  Text(_currentUpiId, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.copy_rounded, color: Colors.purpleAccent, size: 22),
                              tooltip: 'Copy UPI ID',
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: _currentUpiId));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('UPI ID copied to clipboard!'), duration: Duration(seconds: 2), backgroundColor: Colors.purple),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Open PhonePe, GPay, Paytm or BHIM → Send payment to this UPI ID or QR',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.white54),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Step 3: UTR & Receipt Proof
                PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: Colors.greenAccent.withOpacity(0.3), borderRadius: BorderRadius.circular(6)),
                            child: const Text('STEP 3', style: TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                          ),
                          const SizedBox(width: 8),
                          const Text('Submit Payment Proof', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // UTR Input
                      TextField(
                        controller: _utrController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                        decoration: InputDecoration(
                          labelText: '12-Digit UTR / Transaction Reference *',
                          labelStyle: const TextStyle(color: Colors.white70),
                          hintText: 'e.g. 424190823412',
                          hintStyle: const TextStyle(color: Colors.white30),
                          prefixIcon: const Icon(Icons.tag_rounded, color: Colors.greenAccent),
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.06),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Receipt Photo Box
                      const Text('Upload Payment Screenshot / Receipt:', style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      if (_receiptImage != null) ...[
                        Stack(
                          children: [
                            Container(
                              width: double.infinity,
                              height: 180,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: Colors.greenAccent.withOpacity(0.5)),
                                image: DecorationImage(
                                  image: FileImage(_receiptImage!),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: GestureDetector(
                                onTap: () => setState(() => _receiptImage = null),
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                                  child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],

                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickReceipt(ImageSource.camera),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.purpleAccent),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              icon: const Icon(Icons.camera_alt_rounded, color: Colors.purpleAccent),
                              label: const Text('Take Photo', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickReceipt(ImageSource.gallery),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.white24),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              icon: const Icon(Icons.photo_library_rounded, color: Colors.white70),
                              label: const Text('Gallery', style: TextStyle(color: Colors.white70)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // Submit Button
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _submitRecharge,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.purpleAccent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      elevation: 6,
                    ),
                    child: _submitting
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.send_rounded, color: Colors.white),
                              SizedBox(width: 10),
                              Text('Submit Verification Request', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
    );
  }
}
