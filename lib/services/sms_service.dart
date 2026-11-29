import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/booking_model.dart';

class SmsService {
  static final SmsService _instance = SmsService._internal();
  factory SmsService() => _instance;
  SmsService._internal();

  static const String fast2smsApiKey =
      '233WNdZTXAbynjhTFQy4AgRApfHK3k5iFqMsjfo2Jov9QRxqscIRESpz3edAaHCV1lCiYViCa1nmlz5s';

  /// Format phone to standard 10-digit Indian mobile
  static String cleanPhone(String raw) {
    String digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('91') && digits.length == 12) {
      digits = digits.substring(2);
    }
    return digits;
  }

  /// Generate Farmer SMS Text
  static String generateFarmerSms(BookingModel booking, String token) {
    return 'Your booking is confirmed! AgriRental: Thanks for booking ${booking.equipmentName}! '
        'Token: #$token. Duration: ${booking.days} Day(s). Total: Rs.${booking.totalAmount.toStringAsFixed(0)}. '
        'Owner: ${booking.ownerPhone}. Pay cash before taking machinery.';
  }

  /// Generate Owner SMS Text
  static String generateOwnerSms(BookingModel booking, String token) {
    return 'AgriRental Alert: Your ${booking.equipmentName} has been booked! '
        'Farmer: ${booking.farmerName} (+91 ${booking.farmerPhone}). '
        'Duration: ${booking.days} Day(s). Cash to collect: Rs.${booking.totalAmount.toStringAsFixed(0)}. '
        'Token: #$token.';
  }

  /// Attempt sending real SMS via Fast2SMS Indian Telecom Gateway
  static Future<Map<String, dynamic>> sendBookingSms({
    required BookingModel booking,
    required String token,
  }) async {
    final farmerPhone = cleanPhone(
        booking.smsAlertPhone.isNotEmpty ? booking.smsAlertPhone : booking.farmerPhone);
    final ownerPhone = cleanPhone(booking.ownerPhone);

    final farmerMsg = generateFarmerSms(booking, token);
    final ownerMsg = generateOwnerSms(booking, token);

    debugPrint('📨 [Fast2SMS] Dispatching Farmer SMS to +91 $farmerPhone: $farmerMsg');
    debugPrint('📨 [Fast2SMS] Dispatching Owner SMS to +91 $ownerPhone: $ownerMsg');

    bool gatewayDelivered = false;

    // 1. Send HTTP request to Fast2SMS Indian SMS Gateway API
    try {
      final response = await http.post(
        Uri.parse('https://www.fast2sms.com/dev/bulkV2'),
        headers: {
          'authorization': fast2smsApiKey,
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'route': 'q',
          'message': farmerMsg,
          'language': 'english',
          'flash': '0',
          'numbers': farmerPhone,
        },
      ).timeout(const Duration(seconds: 5));

      debugPrint('📨 [Fast2SMS Response]: ${response.body}');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['return'] == true || data['status_code'] == 200) {
          gatewayDelivered = true;
          debugPrint('✅ [Fast2SMS Gateway] Delivered successfully to +91 $farmerPhone');
        }
      }
    } catch (e) {
      debugPrint('⚠️ [Fast2SMS Gateway error]: $e');
    }

    // 2. Also dispatch to equipment owner's phone
    if (ownerPhone.isNotEmpty && ownerPhone != farmerPhone) {
      try {
        await http.post(
          Uri.parse('https://www.fast2sms.com/dev/bulkV2'),
          headers: {
            'authorization': fast2smsApiKey,
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          body: {
            'route': 'q',
            'message': ownerMsg,
            'language': 'english',
            'flash': '0',
            'numbers': ownerPhone,
          },
        ).timeout(const Duration(seconds: 5));
      } catch (_) {}
    }

    return {
      'farmerPhone': farmerPhone,
      'ownerPhone': ownerPhone,
      'farmerMsg': farmerMsg,
      'ownerMsg': ownerMsg,
      'gatewayDelivered': gatewayDelivered,
    };
  }

  /// Launch native system SMS app with pre-filled message (No permission dialog needed!)
  static Future<bool> launchNativeSms(String phone, String message) async {
    final clean = cleanPhone(phone);
    final uri = Uri(
      scheme: 'sms',
      path: clean,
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
      final rawUri = Uri.parse('sms:$clean?body=${Uri.encodeComponent(message)}');
      await launchUrl(rawUri, mode: LaunchMode.externalApplication);
      return true;
    } catch (_) {}

    return false;
  }

  /// Launch WhatsApp with pre-filled message directly to user's phone
  static Future<bool> launchWhatsApp(String phone, String message) async {
    final clean = cleanPhone(phone);
    final encodedMsg = Uri.encodeComponent(message);
    // Universal WhatsApp API - works directly on Web, Windows Desktop WhatsApp app, and Mobile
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

  /// Automatically trigger instant SMS or WhatsApp notification directly upon booking success
  static Future<void> triggerInstantBookingNotification({
    required BookingModel booking,
    required String token,
  }) async {
    final farmerPhone = cleanPhone(
        booking.smsAlertPhone.isNotEmpty ? booking.smsAlertPhone : booking.farmerPhone);
    final farmerMsg = generateFarmerSms(booking, token);

    debugPrint('⚡ [Instant Notification] Auto-dispatching for Farmer +91 $farmerPhone');

    // On mobile devices, try native SMS intent first
    if (!kIsWeb) {
      final smsSent = await launchNativeSms(farmerPhone, farmerMsg);
      if (smsSent) return;
    }

    // On web (laptop) or if SMS unavailable, directly launch WhatsApp
    await launchWhatsApp(farmerPhone, farmerMsg);
  }
}
