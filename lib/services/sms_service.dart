import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/booking_model.dart';

class SmsService {
  static final SmsService _instance = SmsService._internal();
  factory SmsService() => _instance;
  SmsService._internal();

  static const MethodChannel _androidSmsChannel =
      MethodChannel('com.example.agri_rental/sms');

  /// Fast2SMS API Key (note: Fast2SMS Quick SMS route 'q' requires at least one INR 100+ recharge on the account)
  static const String fast2smsApiKey =
      '233WNdZTXAbynjhTFQy4AgRApfHK3k5iFqMsjfo2Jov9QRxqscIRESpz3edAaHCV1lCiYViCa1nmlz5s';

  /// Placeholder demo catalogue owner numbers that aren't real people
  static const Set<String> _demoPlaceholderPhones = {
    '9876543210',
    '9840123456',
    '9443012345',
  };

  /// Optional real owner numbers to notify when demo catalogue machines are booked
  /// (or to CC on bookings once provided).
  static const List<String> verifiedOwnerNumbers = [];

  /// Format phone to standard 10-digit Indian mobile
  static String cleanPhone(String raw) {
    String digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('91') && digits.length == 12) {
      digits = digits.substring(2);
    }
    return digits;
  }

  /// Resolve the target owner phone (maps placeholder demo numbers to verifiedOwnerNumbers if configured)
  static String resolveOwnerPhone(String rawOwnerPhone) {
    final cleaned = cleanPhone(rawOwnerPhone);
    if (_demoPlaceholderPhones.contains(cleaned) && verifiedOwnerNumbers.isNotEmpty) {
      return cleanPhone(verifiedOwnerNumbers.first);
    }
    return cleaned;
  }

  /// Generate Farmer SMS Text
  static String generateFarmerSms(BookingModel booking, String token) {
    return 'Your booking is confirmed! AgriRental: Thanks for booking ${booking.equipmentName}! '
        'Token: #$token. Duration: ${booking.days} Day(s). Total: Rs.${booking.totalAmount.toStringAsFixed(0)}. '
        'Owner: ${resolveOwnerPhone(booking.ownerPhone)}. Pay cash before taking machinery.';
  }

  /// Generate Owner SMS Text
  static String generateOwnerSms(BookingModel booking, String token) {
    return 'AgriRental Alert: Your ${booking.equipmentName} has been booked! '
        'Farmer: ${booking.farmerName} (+91 ${cleanPhone(booking.farmerPhone)}). '
        'Duration: ${booking.days} Day(s). Cash to collect: Rs.${booking.totalAmount.toStringAsFixed(0)}. '
        'Token: #$token.';
  }

  /// Internal helper: send SMS via Fast2SMS bulkV2 and return exact status + error message
  static Future<Map<String, dynamic>> _sendViaFast2Sms({
    required String phone10Digit,
    required String message,
  }) async {
    final cleaned = cleanPhone(phone10Digit);
    if (cleaned.length != 10) {
      return {'success': false, 'error': 'Invalid 10-digit phone number: $phone10Digit'};
    }

    try {
      final response = await http.post(
        Uri.parse('https://www.fast2sms.com/dev/bulkV2'),
        headers: {
          'authorization': fast2smsApiKey,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'route': 'q',
          'message': message,
          'language': 'english',
          'flash': '0',
          'numbers': cleaned,
        },
      ).timeout(const Duration(seconds: 6));

      debugPrint('📨 [Fast2SMS Response ($cleaned)]: ${response.body}');
      final data = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          (data['return'] == true || data['status_code'] == 200)) {
        return {'success': true, 'error': null};
      }
      final errMsg = data['message']?.toString() ?? 'Gateway status ${response.statusCode}';
      return {'success': false, 'error': 'Fast2SMS: $errMsg'};
    } catch (e) {
      debugPrint('⚠️ [Fast2SMS Gateway error ($cleaned)]: $e');
      return {'success': false, 'error': 'Gateway unreachable: $e'};
    }
  }

  /// Send SMS directly via Android SIM using SmsManager (only works on Android APK, not Web)
  static Future<bool> sendDirectAndroidSms(String phone, String message) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    final clean = cleanPhone(phone);
    if (clean.length != 10) return false;

    try {
      final sent = await _androidSmsChannel.invokeMethod<bool>(
        'sendDirectSms',
        {
          'phone': '+91$clean',
          'message': message,
        },
      );
      return sent == true;
    } catch (e) {
      debugPrint('⚠️ [Android Direct SMS error]: $e');
      return false;
    }
  }

  /// Dispatch booking SMS — ALWAYS prioritizes sending to the Equipment Owner's phone first
  static Future<Map<String, dynamic>> sendBookingSms({
    required BookingModel booking,
    required String token,
  }) async {
    final farmerPhone = cleanPhone(
        booking.smsAlertPhone.isNotEmpty ? booking.smsAlertPhone : booking.farmerPhone);
    final ownerPhone = resolveOwnerPhone(booking.ownerPhone);

    final farmerMsg = generateFarmerSms(booking, token);
    final ownerMsg = generateOwnerSms(booking, token);

    debugPrint('📨 [Owner SMS] Dispatching to Owner +91 $ownerPhone: $ownerMsg');
    debugPrint('📨 [Farmer SMS] Dispatching to Farmer +91 $farmerPhone: $farmerMsg');

    bool ownerDelivered = false;
    String ownerDeliveryMethod = 'Not Sent';
    String? ownerError;

    // 1. Send to Equipment Owner FIRST (even if ownerPhone == farmerPhone during testing)
    if (ownerPhone.length == 10) {
      final ownerRes = await _sendViaFast2Sms(
        phone10Digit: ownerPhone,
        message: ownerMsg,
      );
      if (ownerRes['success'] == true) {
        ownerDelivered = true;
        ownerDeliveryMethod = 'Fast2SMS Gateway';
      } else {
        ownerError = ownerRes['error'] as String?;
        // On Android phone, fall back to direct SIM SmsManager automatically
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          final simSent = await sendDirectAndroidSms(ownerPhone, ownerMsg);
          if (simSent) {
            ownerDelivered = true;
            ownerDeliveryMethod = 'Android SIM SMS';
            ownerError = null;
          }
        }
      }

      // Also notify any extra verifiedOwnerNumbers configured
      for (final extra in verifiedOwnerNumbers) {
        final cleanExtra = cleanPhone(extra);
        if (cleanExtra.length == 10 && cleanExtra != ownerPhone) {
          await _sendViaFast2Sms(phone10Digit: cleanExtra, message: ownerMsg);
        }
      }
    } else {
      ownerError = 'Owner phone number is invalid ($ownerPhone).';
    }

    // 2. Send confirmation SMS to Farmer
    bool farmerDelivered = false;
    String? farmerError;
    if (farmerPhone.length == 10) {
      final farmerRes = await _sendViaFast2Sms(
        phone10Digit: farmerPhone,
        message: farmerMsg,
      );
      if (farmerRes['success'] == true) {
        farmerDelivered = true;
      } else {
        farmerError = farmerRes['error'] as String?;
      }
    }

    return {
      'farmerPhone': farmerPhone,
      'ownerPhone': ownerPhone,
      'farmerMsg': farmerMsg,
      'ownerMsg': ownerMsg,
      'ownerDelivered': ownerDelivered,
      'ownerDeliveryMethod': ownerDeliveryMethod,
      'ownerError': ownerError,
      'farmerDelivered': farmerDelivered,
      'farmerError': farmerError,
      'gatewayDelivered': ownerDelivered || farmerDelivered,
    };
  }

  /// Launch native system SMS app with pre-filled message
  static Future<bool> launchNativeSms(String phone, String message) async {
    final clean = cleanPhone(phone);
    final uri = Uri(
      scheme: 'sms',
      path: '+91$clean',
      queryParameters: {'body': message},
    );

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return true;
      }
    } catch (_) {}

    // Fallback URL scheme
    try {
      final rawUri = Uri.parse('sms:+91$clean?body=${Uri.encodeComponent(message)}');
      await launchUrl(rawUri, mode: LaunchMode.externalApplication);
      return true;
    } catch (_) {}

    return false;
  }

  /// Launch WhatsApp with pre-filled message directly to user's phone
  static Future<bool> launchWhatsApp(String phone, String message) async {
    final clean = cleanPhone(phone);
    final encodedMsg = Uri.encodeComponent(message);
    final url = 'https://api.whatsapp.com/send?phone=91$clean&text=$encodedMsg';
    try {
      final uri = Uri.parse(url);
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (launched) return true;
    } catch (_) {}

    try {
      final fallbackUrl = 'https://wa.me/91$clean?text=$encodedMsg';
      return await launchUrl(
        Uri.parse(fallbackUrl),
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
    } catch (_) {
      return false;
    }
  }

  /// Trigger instant notification for owner on mobile SMS app if gateway wasn't able to deliver
  static Future<void> triggerInstantBookingNotification({
    required BookingModel booking,
    required String token,
  }) async {
    final ownerPhone = resolveOwnerPhone(booking.ownerPhone);
    final ownerMsg = generateOwnerSms(booking, token);

    debugPrint('⚡ [Instant Notification] Targeting Owner +91 $ownerPhone');

    if (!kIsWeb) {
      final smsSent = await launchNativeSms(ownerPhone, ownerMsg);
      if (smsSent) return;
    }
  }
}
