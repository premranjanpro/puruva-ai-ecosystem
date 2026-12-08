import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../widgets/premium_widgets.dart';

class WithdrawalScreen extends StatefulWidget {
  const WithdrawalScreen({super.key});

  @override
  State<WithdrawalScreen> createState() => _WithdrawalScreenState();
}

class _WithdrawalScreenState extends State<WithdrawalScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _upiController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();

  bool _isCheckingHost = true;
  bool _isApprovedHost = false;
  bool _isSubmitting = false;
  bool _loadingData = false;

  double _availableBalance = 0.0;
  double _pendingAmount = 0.0;
  double _totalEarned = 0.0;

  List<dynamic> _withdrawals = [];
  List<dynamic> _savedPayoutMethods = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _verifyHostAndLoad();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _upiController.dispose();
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _verifyHostAndLoad() async {
    setState(() => _isCheckingHost = true);
    try {
      final user = ApiClient.user;
      final role = (user?['role'] ?? user?['Role'])?.toString().toLowerCase();
      final isHLocal = user?['isHost'] == true || user?['is_host'] == true || user?['isHostApproved'] == true || user?['is_host_approved'] == true || role == 'host';
      if (isHLocal && mounted) {
        setState(() => _isApprovedHost = true);
      }

      final statusRes = await ApiClient.get('/api/host/status');
      if (statusRes != null && mounted) {
        final approved = statusRes['isHost'] == true || statusRes['isApproved'] == true || statusRes['role'] == 'host';
        setState(() {
          _isApprovedHost = approved;
          _isCheckingHost = false;
        });

        if (approved) {
          _loadEarningsAndHistory();
        }
      } else {
        if (mounted) setState(() => _isCheckingHost = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isCheckingHost = false);
    }
  }

  Future<void> _loadEarningsAndHistory() async {
    setState(() => _loadingData = true);
    try {
      // 1. Load Host Earnings
      final earningsRes = await ApiClient.get('/api/host/earnings');
      if (earningsRes != null && mounted) {
        setState(() {
          _availableBalance = double.tryParse(earningsRes['available']?.toString() ?? '0') ?? 0.0;
          _pendingAmount = double.tryParse(earningsRes['pendingWithdrawals']?.toString() ?? '0') ?? 0.0;
          _totalEarned = double.tryParse(earningsRes['total']?.toString() ?? '0') ?? 0.0;
        });
      }

      // 2. Load Withdrawal History
      final histRes = await ApiClient.get('/api/host/withdrawals');
      if (histRes is List && mounted) {
        setState(() => _withdrawals = histRes);
      }

      // 3. Load Saved Payout Methods
      try {
        final methodsRes = await ApiClient.get('/api/host/payout-methods');
        if (methodsRes is List && methodsRes.isNotEmpty && mounted) {
          _savedPayoutMethods = methodsRes;
          final first = methodsRes.first;
          if (_upiController.text.isEmpty && first['upi_id'] != null) {
            _upiController.text = first['upi_id'].toString();
          }
          if (_nameController.text.isEmpty && first['account_holder'] != null) {
            _nameController.text = first['account_holder'].toString();
          }
        }
      } catch (_) {}
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load host data: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingData = false);
    }
  }

  Future<void> _submitWithdrawalRequest() async {
    final upiId = _upiController.text.trim();
    final name = _nameController.text.trim();
    final amountText = _amountController.text.trim();

    if (upiId.isEmpty) {
      _showError('Please enter your UPI ID (e.g. user@okaxis)');
      return;
    }
    if (!upiId.contains('@')) {
      _showError('Please enter a valid UPI ID containing @');
      return;
    }
    if (name.isEmpty) {
      _showError('Please enter Account Holder Name');
      return;
    }
    final amount = double.tryParse(amountText);
    if (amount == null || amount <= 0) {
      _showError('Please enter a valid withdrawal amount');
      return;
    }
    if (amount > _availableBalance) {
      _showError('Insufficient available balance. You can withdraw up to ₹${_availableBalance.toStringAsFixed(2)}');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      // 1. Save or retrieve payout method
      final pmRes = await ApiClient.post('/api/host/payout-method', {
        'upiId': upiId,
        'accountHolder': name,
        'qrImageUrl': null,
      });
      final payoutMethodId = pmRes['payoutMethodId'];

      if (payoutMethodId == null) {
        throw Exception('Failed to save payout method');
      }

      // 2. Request withdrawal
      await ApiClient.post('/api/host/withdraw', {
        'payoutMethodId': payoutMethodId,
        'amount': amount,
      });

      if (!mounted) return;
      _amountController.clear();

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xff18142a),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: const [
              Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 28),
              SizedBox(width: 10),
              Text('Request Submitted', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            'Your withdrawal request for ₹${amount.toStringAsFixed(2)} has been queued. Our accounts team will verify and transfer directly to $upiId.',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _tabController.animateTo(1); // Switch to history tab
              },
              child: const Text('View Status', style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      _loadEarningsAndHistory();
    } catch (e) {
      _showError('Withdrawal failed: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.redAccent),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingHost) {
      return const PremiumScaffold(
        child: Center(
          child: CircularProgressIndicator(color: Colors.cyanAccent),
        ),
      );
    }

    if (!_isApprovedHost) {
      return PremiumScaffold(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.shield_outlined, size: 64, color: Colors.redAccent),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Host Account Required',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Withdrawal of calling earnings is strictly restricted to verified hosts. Regular caller accounts cannot initiate withdrawals.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white60, fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 28),
                PremiumButton(
                  text: 'Back to Home',
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PremiumScaffold(
      child: RefreshIndicator(
        onRefresh: _loadEarningsAndHistory,
        color: Colors.cyanAccent,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            // Header
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 4),
                const Text('Host Withdrawal', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: Colors.white)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.cyanAccent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.cyanAccent.withOpacity(0.3)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_rounded, color: Colors.cyanAccent, size: 14),
                      SizedBox(width: 4),
                      Text('Verified Host', style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Host Available Earnings Card
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff0d2b45), Color(0xff12182b), Color(0xff0a0e1a)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.cyanAccent.withOpacity(0.35)),
                boxShadow: [
                  BoxShadow(color: Colors.cyanAccent.withOpacity(0.12), blurRadius: 20, offset: const Offset(0, 6)),
                ],
              ),
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Available to Withdraw', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 6),
                  Text(
                    '₹${_availableBalance.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.04),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withOpacity(0.06)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Pending Payout', style: TextStyle(color: Colors.white38, fontSize: 11)),
                              const SizedBox(height: 3),
                              Text('₹${_pendingAmount.toStringAsFixed(2)}', style: const TextStyle(color: Colors.orangeAccent, fontSize: 16, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.04),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withOpacity(0.06)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Total Earned', style: TextStyle(color: Colors.white38, fontSize: 11)),
                              const SizedBox(height: 3),
                              Text('₹${_totalEarned.toStringAsFixed(2)}', style: const TextStyle(color: Colors.greenAccent, fontSize: 16, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Tab Bar: Payout Request vs Payout History
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.all(4),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: Colors.cyanAccent.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(10),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: Colors.black,
                unselectedLabelColor: Colors.white54,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                tabs: const [
                  Tab(text: 'Request Payout'),
                  Tab(text: 'Payout History'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Tab View Body
            AnimatedBuilder(
              animation: _tabController,
              builder: (context, _) {
                if (_tabController.index == 0) {
                  return _buildRequestPayoutForm();
                } else {
                  return _buildPayoutHistoryList();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestPayoutForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Name Input
        const Text('Account Holder Name', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: _nameController,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            hintText: 'e.g. Rahul Sharma',
            hintStyle: const TextStyle(color: Colors.white30),
            prefixIcon: const Icon(Icons.person_rounded, color: Colors.cyanAccent, size: 20),
            filled: true,
            fillColor: Colors.white.withOpacity(0.05),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.cyanAccent)),
          ),
        ),
        const SizedBox(height: 14),

        // UPI ID Input
        const Text('UPI ID (VPA)', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: _upiController,
          style: const TextStyle(color: Colors.white, fontSize: 15),
          decoration: InputDecoration(
            hintText: 'e.g. user@okaxis or mobile@paytm',
            hintStyle: const TextStyle(color: Colors.white30),
            prefixIcon: const Icon(Icons.qr_code_rounded, color: Colors.cyanAccent, size: 20),
            filled: true,
            fillColor: Colors.white.withOpacity(0.05),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.cyanAccent)),
          ),
        ),
        const SizedBox(height: 14),

        // Amount Input
        const Text('Withdrawal Amount (₹)', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: _amountController,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          decoration: InputDecoration(
            hintText: 'Enter amount',
            hintStyle: const TextStyle(color: Colors.white30, fontSize: 15),
            prefixIcon: const Icon(Icons.currency_rupee_rounded, color: Colors.greenAccent, size: 20),
            filled: true,
            fillColor: Colors.white.withOpacity(0.05),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.1))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Colors.greenAccent)),
          ),
        ),
        const SizedBox(height: 10),

        // Quick Amount Chips
        Wrap(
          spacing: 8,
          children: [
            _buildQuickChip(100),
            _buildQuickChip(500),
            _buildQuickChip(1000),
            ActionChip(
              label: const Text('Max All', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
              backgroundColor: Colors.cyanAccent.withOpacity(0.15),
              side: BorderSide(color: Colors.cyanAccent.withOpacity(0.4)),
              onPressed: () {
                if (_availableBalance > 0) {
                  _amountController.text = _availableBalance.toStringAsFixed(0);
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 24),

        // Submit Button
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.cyanAccent,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
            ),
            onPressed: _isSubmitting ? null : _submitWithdrawalRequest,
            child: _isSubmitting
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.send_rounded, size: 20),
                      SizedBox(width: 8),
                      Text('Request Payout via UPI', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        const Center(
          child: Text(
            'Payouts are credited directly to your UPI ID within 2-4 business hours.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickChip(int amt) {
    return ActionChip(
      label: Text('₹$amt', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70)),
      backgroundColor: Colors.white.withOpacity(0.06),
      side: BorderSide(color: Colors.white.withOpacity(0.1)),
      onPressed: () {
        _amountController.text = amt.toString();
      },
    );
  }

  Widget _buildPayoutHistoryList() {
    if (_loadingData) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: CircularProgressIndicator(color: Colors.cyanAccent),
        ),
      );
    }

    if (_withdrawals.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(40),
        alignment: Alignment.center,
        child: Column(
          children: const [
            Icon(Icons.receipt_long_rounded, size: 52, color: Colors.white24),
            SizedBox(height: 12),
            Text('No withdrawal requests yet', style: TextStyle(color: Colors.white54, fontSize: 15)),
            SizedBox(height: 4),
            Text('Your submitted payouts will show here.', style: TextStyle(color: Colors.white30, fontSize: 12)),
          ],
        ),
      );
    }

    return Column(
      children: _withdrawals.map((item) {
        final amt = double.tryParse(item['amount']?.toString() ?? '0') ?? 0;
        final status = item['status']?.toString().toLowerCase() ?? 'pending';
        final upi = item['upi_id']?.toString() ?? 'UPI';
        final utr = item['utr_reference']?.toString();
        final adminNote = item['admin_note']?.toString();
        final date = item['requested_at']?.toString().split('T').first ?? '';

        Color statusColor;
        IconData statusIcon;
        String statusLabel;

        switch (status) {
          case 'paid':
            statusColor = Colors.greenAccent;
            statusIcon = Icons.check_circle_rounded;
            statusLabel = 'PAID';
            break;
          case 'rejected':
            statusColor = Colors.redAccent;
            statusIcon = Icons.cancel_rounded;
            statusLabel = 'REJECTED';
            break;
          default:
            statusColor = Colors.orangeAccent;
            statusIcon = Icons.hourglass_top_rounded;
            statusLabel = 'PENDING';
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.04),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: statusColor.withOpacity(0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('₹${amt.toStringAsFixed(2)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: statusColor.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, color: statusColor, size: 13),
                        const SizedBox(width: 4),
                        Text(statusLabel, style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('UPI: $upi', style: const TextStyle(color: Colors.white70, fontSize: 13, fontFamily: 'monospace')),
                  Text(date, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                ],
              ),
              if (utr != null && utr.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.greenAccent.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.greenAccent.withOpacity(0.2)),
                  ),
                  child: Text('UTR Ref: $utr', style: const TextStyle(color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: 'monospace')),
                ),
              ],
              if (adminNote != null && adminNote.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('Admin Note: $adminNote', style: TextStyle(fontSize: 12, color: statusColor.withOpacity(0.9))),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }
}
