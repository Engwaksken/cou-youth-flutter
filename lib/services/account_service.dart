import 'package:flutter/foundation.dart';

/// A role the signed-in person holds, e.g. "Diocesan Admin · Namirembe Diocese".
class AccountRole {
  const AccountRole({required this.role, required this.label, this.unit});

  final String role;
  final String label;
  final String? unit;

  String get display => unit == null || unit!.isEmpty ? label : '$label · $unit';
}

/// What kind of account is signed in, from the platform's `account` block.
///
/// Youth, leaders and other staff all use the same app. Leaders and admins also
/// get a "Leader tools" section; staff accounts may have no youth profile.
class AccountInfo {
  const AccountInfo({
    this.isAdmin = false,
    this.roles = const [],
    this.hasYouthProfile = true,
    this.canViewYouthProgress = false,
    this.adminUrl,
  });

  factory AccountInfo.fromJson(Map<String, dynamic> json) {
    final roles = json['roles'] is List
        ? (json['roles'] as List)
            .whereType<Map>()
            .map((item) => AccountRole(
                  role: '${item['role'] ?? ''}',
                  label: '${item['label'] ?? item['role'] ?? ''}',
                  unit: item['unit'] == null ? null : '${item['unit']}',
                ))
            .toList()
        : const <AccountRole>[];
    final adminUrl = '${json['admin_url'] ?? ''}'.trim();

    return AccountInfo(
      isAdmin: json['is_admin'] == true,
      roles: roles,
      hasYouthProfile: json['has_youth_profile'] != false,
      canViewYouthProgress: json['can_view_youth_progress'] == true,
      adminUrl: adminUrl.isEmpty ? null : adminUrl,
    );
  }

  final bool isAdmin;
  final List<AccountRole> roles;
  final bool hasYouthProfile;
  final bool canViewYouthProgress;
  final String? adminUrl;

  /// Leaders see the "Leader tools" section.
  bool get hasLeaderTools => isAdmin;
}

/// Whether the member has proved they own their email address or mobile number.
///
/// Until they do, the platform blocks events, groups, donations and other
/// interactive features, so the app keeps offering the verify screen.
class VerificationStatus {
  const VerificationStatus({
    required this.verified,
    this.required = true,
    this.channels = const ['email', 'phone'],
    this.defaultChannel = 'email',
    this.email,
    this.phone,
  });

  final bool verified;

  /// False when the platform has account verification switched off.
  final bool required;

  /// "email" and/or "phone": the ways the member may verify.
  final List<String> channels;
  final String defaultChannel;
  final String? email;
  final String? phone;

  bool get needsVerification => required && !verified;

  VerificationStatus copyWith({bool? verified, String? phone}) =>
      VerificationStatus(
        verified: verified ?? this.verified,
        required: required,
        channels: channels,
        defaultChannel: defaultChannel,
        email: email,
        phone: phone ?? this.phone,
      );
}

class AccountService {
  AccountService._();

  /// The signed-in account, or null when signed out or not yet known.
  static final ValueNotifier<AccountInfo?> current = ValueNotifier<AccountInfo?>(null);

  /// The signed-in member's verification state, or null when signed out or not yet known.
  static final ValueNotifier<VerificationStatus?> verification =
      ValueNotifier<VerificationStatus?>(null);

  /// Whether to prompt the signed-in member to verify. Staff accounts are never blocked.
  static bool get needsVerification =>
      (verification.value?.needsVerification ?? false) &&
      !(current.value?.isAdmin ?? false);

  /// Reads the `account` block from a sign-in or `/me` response, if there is one.
  static void updateFrom(Map<String, dynamic> response) {
    final account = response['account'];
    if (account is Map) {
      current.value = AccountInfo.fromJson(Map<String, dynamic>.from(account));
    }
    _updateVerification(response);
  }

  static void _updateVerification(Map<String, dynamic> response) {
    final user = response['user'] is Map ? response['user'] as Map : const {};
    final block = response['verification'];
    String? text(Object? value) {
      final out = '${value ?? ''}'.trim();
      return out.isEmpty ? null : out;
    }

    if (block is Map) {
      // The full picture, from /me.
      final channels = block['verification_channels'] is List
          ? (block['verification_channels'] as List).map((c) => '$c').toList()
          : const ['email', 'phone'];
      verification.value = VerificationStatus(
        verified: block['verified'] == true ||
            block['email_verified'] == true ||
            block['phone_verified'] == true,
        required: block['phone_verification_required'] != false,
        channels: channels.isEmpty ? const ['email', 'phone'] : channels,
        defaultChannel: block['default_channel'] == 'phone' ? 'phone' : 'email',
        email: text(user['email']),
        phone: text(user['phone']),
      );
    } else if (user.containsKey('verified')) {
      // A sign-in response: only whether the member is verified.
      final previous = verification.value;
      verification.value = VerificationStatus(
        verified: user['verified'] == true,
        required: previous?.required ?? true,
        channels: previous?.channels ?? const ['email', 'phone'],
        defaultChannel: previous?.defaultChannel ?? 'email',
        email: text(user['email']) ?? previous?.email,
        phone: previous?.phone,
      );
    }
  }

  /// Records that the member has just verified.
  static void markVerified({String? phone}) {
    final status = verification.value;
    verification.value = status == null
        ? const VerificationStatus(verified: true)
        : status.copyWith(verified: true, phone: phone);
  }

  static void clear() {
    current.value = null;
    verification.value = null;
  }
}
