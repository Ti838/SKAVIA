import 'dart:math';

/// Helpers for generating and extracting 4-digit anti-fraud Job Security OTPs
/// stored in `service_requests.service_notes`.
abstract class JobOtpUtil {
  static final Random _secureRandom = Random.secure();
  static final RegExp _otpRegex = RegExp(
    r'OTP[:\s#-]*(\d{4})',
    caseSensitive: false,
  );

  /// Generates a random 4-digit numeric OTP in `1000..9999`.
  static String generateOtp() {
    final code = 1000 + _secureRandom.nextInt(9000);
    return code.toString();
  }

  /// Extracts a 4-digit OTP from [serviceNotes] (e.g. `OTP: 4829`).
  /// Returns an empty string when there is none. Never derive a code from the
  /// booking ID: it would be wrong, and it could be guessed.
  static String extractOtp(String? serviceNotes) =>
      _otpRegex.firstMatch(serviceNotes ?? '')?.group(1) ?? '';
}
