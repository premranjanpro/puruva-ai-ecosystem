import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../widgets/premium_widgets.dart';
import 'upi_recharge_screen.dart';
import 'withdrawal_screen.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  double _balance = 0.0;
  List<dynamic> _transactions = [];
  List<dynamic> _upiRequests = [];
  bool _loading = true;

  // Strict Host Verification
  bool _isHost = false;
  double _hostAvailableEarnings = 0.0;
  double _hostTotalEarned = 0.0;
  double _hostPendingWithdrawals = 0.0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadWalletData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadWalletData() async {
    setState(() => _loading = true);
    try {
      final walletRes = await ApiClient.get('/api/wallet');
      if (walletRes != null) {
        if (walletRes['wallet'] != null && walletRes['wallet']['balance'] != null) {
          _balance = double.tryParse(walletRes['wallet']['balance'].toString()) ?? 0.0;
        }
        if (walletRes['transactions'] is List) {
          _transactions = walletRes['transactions'];
        }
      }

      // Also fetch user's UPI requests
      try {
        final upiRes = await ApiClient.get('/api/payments/my-upi-recharges');
        if (upiRes is List) {
          _upiRequests = upiRes;
        }
      } catch (_) {}

      // Strict Host Verification: Only approved hosts can access earnings & withdrawals
      try {
        final hostStatus = await ApiClient.get('/api/host/status');
        if (hostStatus != null && mounted) {
          final isH = hostStatus['isHost'] == true || hostStatus['isApproved'] == true || hostStatus['role'] == 'host';
          setState(() => _isHost = isH);
          if (isH) {
            final earningsRes = await ApiClient.get('/api/host/earnings');
            if (earningsRes != null && mounted) {
              setState(() {
                _hostAvailableEarnings = double.tryParse(earningsRes['available']?.toString() ?? '0') ?? 0.0;
                _hostTotalEarned = double.tryParse(earningsRes['total']?.toString() ?? '0') ?? 0.0;
                _hostPendingWithdrawals = double.tryParse(earningsRes['pendingWithdrawals']?.toString() ?? '0') ?? 0.0;
              });
            }
          }
        }
      } catch (_) {}
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading wallet: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleAddMoney() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator(color: Colors.purpleAccent)),
    );

    try {
      final methodsRes = await ApiClient.get('/api/payments/methods');
      if (!mounted) return;
      Navigator.pop(context); // Close loading dialog

      final isUpiActive = methodsRes?['upi_active'] == true;
      final isGatewayActive = methodsRes?['gateway_active'] == true;
      final activeUpi = (methodsRes?['active_upi_accounts'] as List<dynamic>?) ?? [];

      if (isUpiActive && isGatewayActive) {
        // Both active: let user choose
        _showPaymentMethodSelector(activeUpi);
      } else if (isUpiActive) {
        // Only UPI active: open UPI Recharge directly
        _navigateToUpiRecharge(activeUpi);
      } else if (isGatewayActive) {
        // Only Gateway active
        _initiateGatewayPayment();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Recharge methods are temporarily unavailable. Please try again shortly.'),
            backgroundColor: Colors.orangeAccent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not fetch payment methods: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  void _showPaymentMethodSelector(List<dynamic> activeUpi) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xff181126),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Select Recharge Method', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                IconButton(icon: const Icon(Icons.close, color: Colors.white54), onPressed: () => Navigator.pop(ctx)),
              ],
            ),
            const SizedBox(height: 14),

            // Option 1: Direct UPI
            InkWell(
              onTap: () {
                Navigator.pop(ctx);
                _navigateToUpiRecharge(activeUpi);
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.purpleAccent.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.purpleAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.qr_code_2_rounded, color: Colors.purpleAccent, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text('Direct UPI / QR Code', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                          SizedBox(height: 2),
                          Text('GPay, PhonePe, Paytm with Receipt Upload', style: TextStyle(fontSize: 12, color: Colors.white54)),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 16),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Option 2: Payment Gateway
            InkWell(
              onTap: () {
                Navigator.pop(ctx);
                _initiateGatewayPayment();
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: Colors.cyanAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.credit_card_rounded, color: Colors.cyanAccent, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text('Online Gateway', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                          SizedBox(height: 2),
                          Text('Debit/Credit Cards, Net Banking & Wallets', style: TextStyle(fontSize: 12, color: Colors.white54)),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 16),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  void _navigateToUpiRecharge(List<dynamic> activeUpi) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UpiRechargeScreen(preloadedUpiAccounts: activeUpi),
      ),
    );
    if (result == true) {
      _loadWalletData();
    }
  }

  void _initiateGatewayPayment() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Payment Gateway redirect initialized...'),
        backgroundColor: Colors.purple,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      child: RefreshIndicator(
        onRefresh: _loadWalletData,
        color: Colors.purpleAccent,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 4),
                const Text('Wallet', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
                  onPressed: _loadWalletData,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Balance Card
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff4a154b), Color(0xff1f1035), Color(0xff120924)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(color: Colors.purpleAccent.withOpacity(0.2), blurRadius: 20, offset: const Offset(0, 6)),
                ],
                border: Border.all(color: Colors.purpleAccent.withOpacity(0.3)),
              ),
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Available Balance', style: TextStyle(color: Colors.white70, fontSize: 14)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.greenAccent.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 14),
                            SizedBox(width: 4),
                            Text('Active', style: TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '₹${_balance.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 4),
                  const Text('Real-time balance linked to your calling account', style: TextStyle(color: Colors.white38, fontSize: 12)),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purpleAccent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        elevation: 4,
                      ),
                      onPressed: _handleAddMoney,
                      icon: const Icon(Icons.add_circle_outline_rounded, color: Colors.white),
                      label: const Text('Add Money', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),

            // Exclusive Host Earnings & Withdrawal Card (Only shown to Approved Hosts)
            if (_isHost) ...[
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xff162238), Color(0xff0d1524)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.cyanAccent.withOpacity(0.35)),
                  boxShadow: [
                    BoxShadow(color: Colors.cyanAccent.withOpacity(0.12), blurRadius: 16, offset: const Offset(0, 4)),
                  ],
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.cyanAccent.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.verified_user_rounded, color: Colors.cyanAccent, size: 18),
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Host Call Earnings',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.cyanAccent.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.cyanAccent.withOpacity(0.3)),
                          ),
                          child: const Text('Verified Host', style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Withdrawable Balance', style: TextStyle(color: Colors.white54, fontSize: 12)),
                            const SizedBox(height: 2),
                            Text(
                              '₹${_hostAvailableEarnings.toStringAsFixed(2)}',
                              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Colors.cyanAccent, letterSpacing: -0.5),
                            ),
                          ],
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.cyanAccent,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                            elevation: 4,
                          ),
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const WithdrawalScreen()),
                            );
                            _loadWalletData();
                          },
                          icon: const Icon(Icons.account_balance_rounded, size: 18),
                          label: const Text('Withdraw', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                        ),
                      ],
                    ),
                    if (_hostPendingWithdrawals > 0) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.orangeAccent.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orangeAccent.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.hourglass_top_rounded, color: Colors.orangeAccent, size: 14),
                            const SizedBox(width: 6),
                            Text(
                              '₹${_hostPendingWithdrawals.toStringAsFixed(2)} payout pending verification',
                              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),

            // Tabs for Transactions vs UPI Recharges
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.all(4),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: Colors.purpleAccent.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(10),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white54,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                tabs: const [
                  Tab(text: 'Ledger Txns'),
                  Tab(text: 'UPI Recharge Requests'),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Tab Content
            AnimatedBuilder(
              animation: _tabController,
              builder: (context, _) {
                if (_tabController.index == 0) {
                  return _buildTransactionsList();
                } else {
                  return _buildUpiRequestsList();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionsList() {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: CircularProgressIndicator(color: Colors.purpleAccent),
        ),
      );
    }

    if (_transactions.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(30),
        alignment: Alignment.center,
        child: Column(
          children: const [
            Icon(Icons.receipt_long_rounded, size: 48, color: Colors.white24),
            SizedBox(height: 10),
            Text('No transactions yet', style: TextStyle(color: Colors.white54, fontSize: 14)),
          ],
        ),
      );
    }

    return Column(
      children: _transactions.map((tx) {
        final amt = double.tryParse(tx['amount']?.toString() ?? '0') ?? 0;
        final isCredit = amt >= 0;
        final title = tx['note']?.toString() ?? tx['txn_type']?.toString() ?? 'Transaction';
        final date = tx['created_at']?.toString().split('T').first ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.04),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(0.06)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (isCredit ? Colors.greenAccent : Colors.redAccent).withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                  color: isCredit ? Colors.greenAccent : Colors.redAccent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(date, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                  ],
                ),
              ),
              Text(
                '${isCredit ? "+" : ""}₹${amt.abs().toStringAsFixed(2)}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  color: isCredit ? Colors.greenAccent : Colors.white,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildUpiRequestsList() {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(30),
          child: CircularProgressIndicator(color: Colors.purpleAccent),
        ),
      );
    }

    if (_upiRequests.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(30),
        alignment: Alignment.center,
        child: Column(
          children: const [
            Icon(Icons.qr_code_scanner_rounded, size: 48, color: Colors.white24),
            SizedBox(height: 10),
            Text('No UPI recharge requests submitted yet', style: TextStyle(color: Colors.white54, fontSize: 14)),
          ],
        ),
      );
    }

    return Column(
      children: _upiRequests.map((req) {
        final status = req['status']?.toString().toLowerCase() ?? 'pending';
        final amt = double.tryParse(req['amount']?.toString() ?? '0') ?? 0;
        final utr = req['utr_number']?.toString() ?? 'N/A';
        final note = req['admin_note']?.toString();
        final date = req['created_at']?.toString().split('T').first ?? '';

        Color statusColor;
        IconData statusIcon;
        String statusLabel;

        switch (status) {
          case 'approved':
            statusColor = Colors.greenAccent;
            statusIcon = Icons.check_circle_rounded;
            statusLabel = 'APPROVED';
            break;
          case 'rejected':
            statusColor = Colors.redAccent;
            statusIcon = Icons.cancel_rounded;
            statusLabel = 'REJECTED';
            break;
          default:
            statusColor = Colors.orangeAccent;
            statusIcon = Icons.hourglass_top_rounded;
            statusLabel = 'PENDING VERIFICATION';
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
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
                  Text('₹${amt.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, color: statusColor, size: 12),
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
                  Text('UTR: $utr', style: const TextStyle(color: Colors.white70, fontSize: 13, fontFamily: 'monospace')),
                  Text(date, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                ],
              ),
              if (note != null && note.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('Admin Note: $note', style: TextStyle(fontSize: 12, color: statusColor.withOpacity(0.9))),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }
}
