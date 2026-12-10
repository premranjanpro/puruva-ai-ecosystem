import 'dart:convert';
import 'package:http/http.dart' as http;

class BillingPlanStatus {
  final String planId;
  final String planName;
  final String billingMode;
  final String quotaPeriod;
  final int freeMinutesLimit;
  final double minutesUsedInPeriod;
  final double overageRatePerMinute;
  final double remainingFreeMinutes;

  const BillingPlanStatus({
    required this.planId,
    required this.planName,
    required this.billingMode,
    required this.quotaPeriod,
    required this.freeMinutesLimit,
    required this.minutesUsedInPeriod,
    required this.overageRatePerMinute,
    required this.remainingFreeMinutes,
  });

  bool get isUnlimited => billingMode == 'unlimited';
  bool get isQuotaExhausted =>
      billingMode == 'quota_hard_stop' && remainingFreeMinutes <= 0;

  factory BillingPlanStatus.fromJson(Map<String, dynamic> json) {
    return BillingPlanStatus(
      planId: (json['planId'] ?? json['plan_id'] ?? '').toString(),
      planName: (json['planName'] ?? json['plan_name'] ?? 'Standard').toString(),
      billingMode: (json['billingMode'] ?? json['billing_mode'] ?? 'per_minute').toString(),
      quotaPeriod: (json['quotaPeriod'] ?? json['quota_period'] ?? 'none').toString(),
      freeMinutesLimit: (json['freeMinutesLimit'] ?? json['free_minutes_limit'] ?? 0) as int,
      minutesUsedInPeriod: ((json['minutesUsedInPeriod'] ?? json['minutes_used_in_period'] ?? 0) as num).toDouble(),
      overageRatePerMinute: ((json['overageRatePerMinute'] ?? json['overage_rate_per_minute'] ?? 0) as num).toDouble(),
      remainingFreeMinutes: ((json['remainingFreeMinutes'] ?? json['remaining_free_minutes'] ?? 0) as num).toDouble(),
    );
  }
}

class BillingPlanService {
  static Future<BillingPlanStatus?> fetchMyPlan({
    required String baseUrl,
    required String jwtToken,
    String appType = 'puruva_kids',
  }) async {
    final uri = Uri.parse('$baseUrl/api/billing/my-plan');
    final resp = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $jwtToken',
        'X-App-Type': appType,
      },
    );
    if (resp.statusCode != 200) return null;
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return BillingPlanStatus.fromJson(data);
  }
}
