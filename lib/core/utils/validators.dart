import '../localization/bilingual_text.dart';

/// Input validation helpers for forms and data entry.
abstract class Validators {
  static String? requiredField(
    String? value, [
    String message = 'This field is required',
  ]) {
    if (value == null || value.trim().isEmpty) {
      return message;
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return pickText('Email is required', 'ইমেইল লিখুন');
    }
    final emailRegex = RegExp(r'^[\w\-\.\+]+@([\w\-]+\.)+[\w\-]{2,}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return pickText('Enter a valid email address', 'সঠিক ইমেইল ঠিকানা লিখুন');
    }
    return null;
  }

  static String? optionalEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return email(value);
  }

  static String? bdPhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return pickText('Phone number is required', 'ফোন নম্বর লিখুন');
    }
    final clean = value.replaceAll(RegExp(r'\D'), '');
    // Standard Bangladesh numbers: 013, 014, 015, 016, 017, 018, 019
    final bdRegex = RegExp(r'^(?:88)?01[3-9]\d{8}$');
    if (!bdRegex.hasMatch(clean)) {
      return pickText(
        'Enter a valid 11-digit Bangladeshi mobile number',
        '১১-সংখ্যার সঠিক বাংলাদেশি মোবাইল নম্বর লিখুন',
      );
    }
    return null;
  }

  static String? optionalBdPhone(String? value) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    return bdPhone(value);
  }

  /// Normalizes a valid Bangladeshi phone input into E.164 format (+8801XXXXXXXXX).
  static String normalizeBdPhone(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('01') && digits.length == 11) {
      return '+88$digits';
    }
    if (digits.startsWith('8801') && digits.length == 13) {
      return '+$digits';
    }
    return value.trim();
  }

  static String? otp(String? value, [int length = 4]) {
    if (value == null || value.trim().isEmpty) {
      return pickText('Enter the verification code', 'যাচাইকরণ কোড লিখুন');
    }
    if (value.trim().length != length ||
        !RegExp(r'^\d+$').hasMatch(value.trim())) {
      return pickText(
        'Enter a valid $length-digit numeric code',
        '$length-সংখ্যার সঠিক কোড লিখুন',
      );
    }
    return null;
  }

  static String? positiveNumber(String? value, [String fieldName = 'Amount']) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null || parsed <= 0) {
      return pickText(
        'Enter a valid positive number',
        'শূন্যের বেশি সঠিক সংখ্যা লিখুন',
      );
    }
    return null;
  }
}
