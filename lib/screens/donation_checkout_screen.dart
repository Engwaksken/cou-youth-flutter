import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/external_links.dart';
import '../services/donation_checkout_service.dart';
import '../widgets/manual_payment_details.dart';
import '../widgets/payment_status_dialog.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';

class DonationCheckoutScreen extends StatefulWidget {
  const DonationCheckoutScreen({
    super.key,
    this.initialCampaign,
    this.contribution,
    this.service,
  });

  final Map<String, dynamic>? initialCampaign;

  /// A membership contribution to pay (from /membership-contributions)
  /// instead of a gift: no campaign, no anonymity, the fee's currency.
  /// Course tuition uses the same mode, built with [tuitionFor].
  final Map<String, dynamic>? contribution;

  /// The payment details for a paid course's tuition, from the course's `tuition` block.
  /// The whole balance is paid at once.
  static Map<String, dynamic> tuitionFor({
    required int courseId,
    required String courseTitle,
    required Map<String, dynamic> tuition,
  }) {
    final balance = double.tryParse('${tuition['balance'] ?? ''}') ?? 0;
    return {
      'kind': 'tuition',
      'id': courseId,
      'name': courseTitle,
      'remaining': balance,
      'minimum': balance,
      'currency': '${tuition['currency'] ?? 'UGX'}',
    };
  }

  /// For tests.
  final DonationCheckoutService? service;

  @override
  State<DonationCheckoutScreen> createState() => _DonationCheckoutScreenState();
}

class _DonationCheckoutScreenState extends State<DonationCheckoutScreen> {
  late final DonationCheckoutService _service =
      widget.service ?? DonationCheckoutService();
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _reference = TextEditingController();

  List<Map<String, dynamic>> _gateways = const [];
  List<Map<String, dynamic>> _campaigns = const [];

  int? _gatewayId;
  int? _campaignId;
  int? _activeDonationId;
  bool _activeIsCheckout = false;

  bool _anonymous = false;
  bool _loading = true;
  bool _busy = false;
  bool _verifying = false;
  bool _receiptBusy = false;

  String? _error;
  String? _paymentStatus;
  String? _paymentMessage;
  String? _receiptNumber;

  @override
  void initState() {
    super.initState();
    _campaignId = _asInt(widget.initialCampaign?['id']);
    final remaining = _feeRemaining;
    if (_contribution != null && remaining != null && remaining > 0) {
      _amount.text = remaining.ceil().toString();
    }
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _reference.dispose();
    super.dispose();
  }

  /// Providers that send a payment prompt to the giver's phone.
  static const _phoneProviders = {
    'mtn_momo',
    'mtn',
    'mtn_mobile_money',
    'airtel_money',
    'airtel',
    'airtel_momo',
    'iotec',
    'iotec_pay',
    'mobile_money',
  };

  /// The platform's smallest gift.
  static const _minimumAmount = 100;

  Map<String, dynamic> get _selectedGateway => _gateways.firstWhere(
    (gateway) => _asInt(gateway['id']) == _gatewayId,
    orElse: () => const <String, dynamic>{},
  );

  /// Gifts are made in the selected payment method's currency.
  String get _currency {
    final currency = '${_selectedGateway['currency'] ?? ''}'
        .trim()
        .toUpperCase();
    return currency.length == 3 ? currency : 'UGX';
  }

  /// Merchant code / bank transfer: the member pays outside the app, then sends
  /// the transaction ID for an admin to confirm.
  bool get _isManual =>
      _selectedGateway['needs_reference'] == true ||
      '${_selectedGateway['provider'] ?? ''}'.toLowerCase() == 'manual';

  Map<String, dynamic> get _manualDetails {
    final raw = _selectedGateway['payment_details'];
    return raw is Map ? Map<String, dynamic>.from(raw) : const {};
  }

  bool get _needsPhone => _phoneProviders.contains(
    '${_selectedGateway['provider'] ?? ''}'.toLowerCase(),
  );

  Map<String, dynamic>? get _contribution => widget.contribution;

  bool get _isContribution => _contribution != null;

  bool get _isTuition => _contribution?['kind'] == 'tuition';

  double? get _feeRemaining =>
      double.tryParse('${_contribution?['remaining'] ?? ''}');

  double get _feeMinimum =>
      double.tryParse('${_contribution?['minimum'] ?? ''}') ??
      _minimumAmount.toDouble();

  String get _feeCurrency =>
      '${_contribution?['currency'] ?? 'UGX'}'.trim().toUpperCase();

  String _money(num value) {
    final digits = value.round().toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  int? _asInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return const <String, dynamic>{};
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        _service.gateways(),
        if (!_isContribution) _service.campaigns(),
      ]);

      if (!mounted) return;

      // A contribution is paid in its own currency.
      final gateways = _isContribution
          ? results[0]
                .where(
                  (gateway) =>
                      '${gateway['currency'] ?? ''}'.trim().toUpperCase() ==
                      _feeCurrency,
                )
                .toList()
          : results[0];
      final campaigns = _isContribution
          ? const <Map<String, dynamic>>[]
          : results[1];

      int? selectedGateway = _gatewayId;
      final selectedStillExists =
          selectedGateway != null &&
          gateways.any((gateway) => _asInt(gateway['id']) == selectedGateway);

      if (!selectedStillExists) {
        selectedGateway = gateways.isEmpty
            ? null
            : _asInt(gateways.first['id']);
      }

      int? selectedCampaign = _campaignId;
      if (selectedCampaign != null &&
          !campaigns.any(
            (campaign) => _asInt(campaign['id']) == selectedCampaign,
          )) {
        selectedCampaign = null;
      }

      setState(() {
        _gateways = gateways;
        _campaigns = campaigns;
        _gatewayId = selectedGateway;
        _campaignId = selectedCampaign;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _isContribution
            ? 'Payment options could not be loaded. Please try again.'
            : 'Donation options could not be loaded. Please try again.';
      });
    }
  }

  Future<void> _pay() async {
    if (!_formKey.currentState!.validate()) return;

    if (_gatewayId == null) {
      setState(() {
        _error = 'Select a payment method before continuing.';
      });
      return;
    }

    final amount = double.tryParse(_amount.text.trim().replaceAll(',', ''));
    if (amount == null || amount <= 0) return;

    setState(() {
      _busy = true;
      _error = null;
      _paymentStatus = null;
      _paymentMessage = null;
      _receiptNumber = null;
      _activeDonationId = null;
    });

    try {
      final response = _isTuition
          ? await _service.donate(
              courseId: _asInt(_contribution!['id']),
              gatewayId: _gatewayId!,
              amount: amount,
              currency: _currency,
              phone: _isManual ? null : _phone.text,
              payerReference: _isManual ? _reference.text : null,
            )
          : _isContribution
          ? await _service.donate(
              membershipFeeId: _asInt(_contribution!['id']),
              gatewayId: _gatewayId!,
              amount: amount,
              currency: _currency,
              phone: _isManual ? null : _phone.text,
              payerReference: _isManual ? _reference.text : null,
            )
          : await _service.donate(
              campaignId: _campaignId,
              gatewayId: _gatewayId!,
              amount: amount,
              currency: _currency,
              name: _anonymous ? null : _name.text,
              email: _anonymous ? null : _email.text,
              phone: _isManual ? null : _phone.text,
              payerReference: _isManual ? _reference.text : null,
              anonymous: _anonymous,
            );

      if (!mounted) return;

      final data = _asMap(response['data']);
      final donation = _asMap(data['donation']);
      final payment = _asMap(data['payment']);
      final donationId = _asInt(donation['id']);
      final status = donation['status']?.toString() ?? 'pending';

      // Card and web gateways finish the payment on their own page.
      final checkoutUrl = '${payment['checkout_url'] ?? ''}'.trim();

      setState(() {
        _activeDonationId = donationId;
        _paymentStatus = status;
        _paymentMessage = checkoutUrl.isNotEmpty
            ? 'Finish the payment on the page that opened. This screen updates when it is done.'
            : payment['message']?.toString() ??
                  response['message']?.toString() ??
                  _messageForStatus(status);
      });

      final isCheckout =
          checkoutUrl.startsWith('https://') ||
          checkoutUrl.startsWith('http://');
      _activeIsCheckout = isCheckout;
      if (isCheckout) {
        await openExternalUrl(context, checkoutUrl);
        if (!mounted) return;
      }

      // A popup waits for the PIN (or the card / bank page), then shows the result.
      if (donationId != null) {
        setState(() => _busy = false);
        await _watchPayment(
          donationId,
          initial: donation,
          checkout: isCheckout,
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = _isContribution
              ? 'We could not start your payment. Please try again.'
              : 'We could not start your donation. Please try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Asks the server for the latest status (it checks with the provider).
  Future<Map<String, dynamic>> _checkDonation(int donationId) async {
    try {
      final verified = await _service.verifyDonation(donationId);
      final nested = _asMap(verified['donation']);
      return nested.isEmpty ? verified : nested;
    } on ApiException {
      return _service.donationStatus(donationId);
    }
  }

  Future<void> _watchPayment(
    int donationId, {
    Map<String, dynamic>? initial,
    bool checkout = false,
  }) async {
    if (!mounted || _verifying) return;
    setState(() => _verifying = true);
    final result = await PaymentStatusDialog.show(
      context,
      donationId: donationId,
      check: _checkDonation,
      initial: initial,
      isContribution: _isContribution,
      checkout: checkout,
    );
    if (!mounted) return;
    setState(() {
      _verifying = false;
      if (result == null || donationId != _activeDonationId) return;
      final status = result.status;
      final summary = result.donation['summary'];
      _paymentStatus = status;
      _receiptNumber =
          result.donation['receipt_number']?.toString() ?? _receiptNumber;
      _paymentMessage =
          summary is Map && '${summary['message'] ?? ''}'.isNotEmpty
          ? '${summary['message']}'
          : _messageForStatus(status);
      if (result.retry) {
        // Back to the form, ready to try again.
        _activeDonationId = null;
        _paymentStatus = null;
        _paymentMessage = null;
        _receiptNumber = null;
      }
    });
  }

  Future<void> _refreshPaymentStatus() async {
    final id = _activeDonationId;
    if (id == null || _verifying) return;
    await _watchPayment(id, checkout: _activeIsCheckout);
  }

  Future<void> _showReceipt() async {
    final id = _activeDonationId;
    if (id == null || _receiptBusy) return;

    setState(() => _receiptBusy = true);

    try {
      final receipt = await _service.receipt(id);
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Donation receipt'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _receiptRow('Receipt', receipt['receipt_number']),
              _receiptRow('Reference', receipt['reference']),
              _receiptRow(
                'Amount',
                '${receipt['currency'] ?? 'UGX'} ${receipt['amount'] ?? '—'}',
              ),
              _receiptRow('Donor', receipt['donor_name']),
              _receiptRow('Paid at', receipt['paid_at']),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _receiptBusy = false);
    }
  }

  Widget _receiptRow(String label, dynamic value) {
    final text = value?.toString().trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          SelectableText(
            text == null || text.isEmpty ? '—' : text,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  bool _isSuccessful(String? status) {
    return const {
      'test_successful',
      'successful',
      'paid',
      'completed',
    }.contains(status?.toLowerCase());
  }

  String _messageForStatus(String status) {
    switch (status.toLowerCase()) {
      case 'test_successful':
        return 'Test payment succeeded. No money was taken.';
      case 'successful':
      case 'paid':
      case 'completed':
        if (_isTuition) {
          return 'Tuition paid. Your certificate is issued when you finish the course, or now if you already have.';
        }
        return _isContribution
            ? 'Payment received. Your contribution is recorded with your church.'
            : 'Payment received successfully. Thank you for supporting youth ministry.';
      case 'failed':
        return 'The payment was not completed. Please try again.';
      case 'cancelled':
      case 'canceled':
        return 'The payment was cancelled.';
      case 'refunded':
        return 'This payment has been refunded.';
      default:
        return 'Waiting for payment approval. Check your phone and approve the payment request.';
    }
  }

  IconData _gatewayIcon(Map<String, dynamic> gateway) {
    final value =
        '${gateway['provider'] ?? ''} ${gateway['slug'] ?? ''} ${gateway['name'] ?? ''}'
            .toLowerCase();

    if (value.contains('bank')) return Icons.account_balance_rounded;
    if (value.contains('card') ||
        value.contains('visa') ||
        value.contains('master')) {
      return Icons.credit_card_rounded;
    }
    if (value.contains('mtn') ||
        value.contains('airtel') ||
        value.contains('mobile') ||
        value.contains('momo')) {
      return Icons.phone_android_rounded;
    }
    return Icons.account_balance_wallet_outlined;
  }

  Widget _paymentMethods() {
    if (_gateways.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderStrong),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline_rounded, color: AppColors.primary),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No payment methods available',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              _isContribution
                  ? 'No payment method takes $_feeCurrency yet. Pay through your church, or ask an administrator to enable one.'
                  : 'No payment gateway is currently enabled. Ask an administrator to enable a payment method, then refresh.',
              style: TextStyle(color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh payment methods'),
            ),
          ],
        ),
      );
    }

    return RadioGroup<int>(
      groupValue: _gatewayId,
      onChanged: (value) => setState(() => _gatewayId = value),
      child: Column(
        children: _gateways.map((gateway) {
          final id = _asInt(gateway['id']);
          final selected = id != null && id == _gatewayId;
          final name = gateway['name']?.toString().trim();
          final provider = gateway['provider']?.toString().trim();
          final currency = gateway['currency']?.toString().trim();
          final testMode =
              gateway['is_test_mode'] == true || gateway['is_test_mode'] == 1;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Semantics(
              button: true,
              selected: selected,
              label: 'Payment method ${name ?? 'Payment method'}',
              child: InkWell(
                onTap: id == null
                    ? null
                    : () => setState(() => _gatewayId = id),
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.primaryLight : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected
                          ? AppColors.primary
                          : AppColors.borderStrong,
                      width: selected ? 1.8 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white
                              : AppColors.primaryFaint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _gatewayIcon(gateway),
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name == null || name.isEmpty
                                  ? 'Payment method'
                                  : name,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if ((provider != null && provider.isNotEmpty) ||
                                (currency != null && currency.isNotEmpty)) ...[
                              const SizedBox(height: 2),
                              Text(
                                [
                                  if (provider != null && provider.isNotEmpty)
                                    provider.replaceAll('_', ' '),
                                  if (currency != null && currency.isNotEmpty)
                                    currency,
                                  if (testMode) 'Test',
                                ].join(' • '),
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Radio<int>(value: id ?? -1, enabled: id != null),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _paymentStatusCard() {
    final status = (_paymentStatus ?? 'pending').toLowerCase();
    final success = _isSuccessful(status);
    final failed = const {'failed', 'cancelled', 'canceled'}.contains(status);
    final accent = success
        ? AppColors.success
        : failed
        ? Theme.of(context).colorScheme.error
        : AppColors.primary;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  success
                      ? Icons.check_circle_outline_rounded
                      : failed
                      ? Icons.error_outline_rounded
                      : Icons.hourglass_top_rounded,
                  color: accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    success
                        ? (_isTuition
                              ? 'Tuition paid'
                              : _isContribution
                              ? 'Contribution paid'
                              : 'Donation successful')
                        : failed
                        ? 'Payment not completed'
                        : 'Payment pending',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _paymentMessage ?? _messageForStatus(status),
              style: const TextStyle(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            if (_receiptNumber != null && _receiptNumber!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Receipt: $_receiptNumber',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (success)
              OutlinedButton.icon(
                onPressed: _receiptBusy ? null : _showReceipt,
                icon: const Icon(Icons.receipt_long_rounded),
                label: Text(_receiptBusy ? 'Loading...' : 'View receipt'),
              )
            else if (!failed)
              OutlinedButton.icon(
                onPressed: _verifying ? null : _refreshPaymentStatus,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Refresh status'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contribution = _contribution;
    final remaining = _feeRemaining;
    return YouthScreenScaffold(
      title: _isTuition
          ? 'Pay tuition'
          : _isContribution
          ? 'Pay contribution'
          : 'Donate',
      subtitle: _isContribution
          ? '${contribution!['name'] ?? 'Membership contribution'}'
          : 'Support youth ministry securely.',
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: _loading
          ? YouthLoading(
              label: _isContribution
                  ? 'Loading payment options…'
                  : 'Loading donation options…',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              children: [
                if (_activeDonationId != null) _paymentStatusCard(),
                if (_error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (contribution != null && remaining != null)
                  Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    child: ListTile(
                      leading: Icon(
                        Icons.receipt_long_outlined,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        _isTuition
                            ? 'Tuition: ${contribution['name'] ?? 'Course'}'
                            : '${contribution['name'] ?? 'Contribution'}, ${contribution['year'] ?? ''}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        _isTuition
                            ? '$_feeCurrency ${_money(remaining)} to pay. Your certificate is issued once it is paid.'
                            : '$_feeCurrency ${_money(remaining)} left to pay',
                      ),
                    ),
                  ),
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_campaigns.isNotEmpty) ...[
                        Text(
                          'Campaign',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<int?>(
                          initialValue: _campaignId,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.favorite_outline_rounded),
                            hintText: 'General youth ministry support',
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('General youth ministry support'),
                            ),
                            ..._campaigns.map(
                              (campaign) => DropdownMenuItem<int?>(
                                value: _asInt(campaign['id']),
                                child: Text(
                                  campaign['title']?.toString() ?? 'Campaign',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: _busy
                              ? null
                              : (value) => setState(() => _campaignId = value),
                        ),
                        const SizedBox(height: 20),
                      ],
                      Text(
                        'Payment method',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Select how you want to pay.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      _paymentMethods(),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _amount,
                        // Tuition is a fixed amount.
                        readOnly: _isTuition,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Amount',
                          prefixText: '$_currency ',
                          prefixIcon: const Icon(Icons.payments_outlined),
                        ),
                        validator: (value) {
                          final amount = double.tryParse(
                            (value ?? '').trim().replaceAll(',', ''),
                          );
                          if (amount == null || amount <= 0) {
                            return 'Enter a valid amount.';
                          }
                          if (_isContribution) {
                            if (remaining != null && amount > remaining) {
                              return 'You have $_feeCurrency ${_money(remaining)} left to pay.';
                            }
                            if (amount < _feeMinimum) {
                              return 'The smallest payment is $_feeCurrency ${_money(_feeMinimum)}.';
                            }
                            return null;
                          }
                          if (amount < _minimumAmount) {
                            return 'The smallest gift is $_currency $_minimumAmount.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      if (_isManual) ...[
                        ManualPaymentDetails(details: _manualDetails),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _reference,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Transaction ID / payment reference',
                            hintText: 'From your Mobile Money SMS or bank slip',
                            prefixIcon: Icon(Icons.receipt_long_outlined),
                          ),
                          validator: (value) => (value ?? '').trim().isEmpty
                              ? 'Enter the transaction ID so we can find your payment.'
                              : null,
                        ),
                      ] else
                        TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: _needsPhone
                                ? 'Mobile money number'
                                : 'Phone number (optional)',
                            hintText: '07XXXXXXXX',
                            prefixIcon: const Icon(Icons.phone_outlined),
                          ),
                          validator: (value) =>
                              _needsPhone && (value ?? '').trim().isEmpty
                              ? 'Enter the mobile money number that will approve the payment.'
                              : null,
                        ),
                      const SizedBox(height: 8),
                      if (!_isContribution) ...[
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Donate anonymously'),
                          subtitle: const Text(
                            'Hide your name from public records.',
                          ),
                          value: _anonymous,
                          onChanged: _busy
                              ? null
                              : (value) => setState(() => _anonymous = value),
                        ),
                        if (!_anonymous) ...[
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                              prefixIcon: Icon(Icons.person_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email address',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 50,
                        child: FilledButton.icon(
                          onPressed: _busy || _gatewayId == null ? null : _pay,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.lock_outline_rounded),
                          label: Text(
                            _busy ? 'Starting payment…' : 'Proceed to pay',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
