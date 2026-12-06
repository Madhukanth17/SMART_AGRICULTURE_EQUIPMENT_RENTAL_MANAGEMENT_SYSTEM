import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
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

  static CollectionReference get _smsQueueCol =>
      FirebaseFirestore.instance.collection('SmsQueue');

  static StreamSubscription<QuerySnapshot>? _relaySubscription;
  static final Set<String> _processingQueueIds = {};
  static bool _isRelayActive = false;
  static bool get isRelayActive => _isRelayActive;

  /// Optional Fast2SMS API Key (auto-used if account has API route enabled)
  static const String fast2smsApiKey =
      '233WNdZTXAbynjhTFQy4AgRApfHK3k5iFqMsjfo2Jov9QRxqscIRESpz3edAaHCV1lCiYViCa1nmlz5s';

  /// Placeholder demo catalogue owner numbers that aren't real people
  static const Set<String> _demoPlaceholderPhones = {
    '9876543210',
    '9840123456',
    '9443012345',
  };

  /// Optional real owner numbers to notify when demo catalogue machines are booked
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

  /// Optional Fast2SMS HTTP attempt (silently skipped if account isn't recharged)
  static Future<Map<String, dynamic>> _tryFast2Sms({
    required String phone10Digit,
    required String message,
  }) async {
    final cleaned = cleanPhone(phone10Digit);
    if (cleaned.length != 10) {
      return {'success': false, 'error': 'Invalid 10-digit phone number'};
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
      ).timeout(const Duration(seconds: 4));

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 &&
          (data['return'] == true || data['status_code'] == 200)) {
        return {'success': true, 'error': null};
      }
      return {'success': false, 'error': 'Gateway inactive'};
    } catch (_) {
      return {'success': false, 'error': 'Gateway unreachable'};
    }
  }

  /// Check if Android SEND_SMS permission is already granted
  static Future<bool> hasAndroidSmsPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final granted = await _androidSmsChannel.invokeMethod<bool>('hasSmsPermission');
      return granted == true;
    } catch (_) {
      return false;
    }
  }

  /// Send SMS directly via Android SIM using SmsManager (100% Free on Android APK)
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

  /// Watch a single SmsQueue document for real-time Android SIM relay updates
  static Stream<DocumentSnapshot> watchSmsQueueDoc(String docId) {
    return _smsQueueCol.doc(docId).snapshots();
  }

  /// Start Free Android SMS Relay listener (for Android APK devices to dispatch Web bookings via SIM)
  static Future<void> startAndroidSmsRelay({
    void Function(String ownerPhone, String equipmentName, bool success)? onDispatched,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (_relaySubscription != null) return;

    _isRelayActive = true;
    _relaySubscription = _smsQueueCol
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen((snapshot) async {
      for (final doc in snapshot.docs) {
        if (_processingQueueIds.contains(doc.id)) continue;
        _processingQueueIds.add(doc.id);

        try {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final ownerPhone = cleanPhone((data['ownerPhone'] ?? '').toString());
          final message = (data['message'] ?? '').toString();
          final equipmentName = (data['equipmentName'] ?? 'Machinery').toString();

          if (ownerPhone.length == 10 && message.isNotEmpty) {
            final sent = await sendDirectAndroidSms(ownerPhone, message);
            if (sent) {
              await doc.reference.update({
                'status': 'sent',
                'deliveryMethod': 'Android SIM SMS (Free Relay)',
                'sentAt': FieldValue.serverTimestamp(),
              });
              onDispatched?.call(ownerPhone, equipmentName, true);
            } else {
              onDispatched?.call(ownerPhone, equipmentName, false);
            }
          }
        } catch (e) {
          debugPrint('⚠️ [SMS Relay Error]: $e');
        } finally {
          _processingQueueIds.remove(doc.id);
        }
      }
    });
  }

  static Future<void> stopAndroidSmsRelay() async {
    await _relaySubscription?.cancel();
    _relaySubscription = null;
    _isRelayActive = false;
  }

  /// Dispatch booking SMS — prioritizes Free Android SIM SMS / Free SMS Relay Queue + optional gateway
  static Future<Map<String, dynamic>> sendBookingSms({
    required BookingModel booking,
    required String token,
    String? bookingId,
  }) async {
    final farmerPhone = cleanPhone(
        booking.smsAlertPhone.isNotEmpty ? booking.smsAlertPhone : booking.farmerPhone);
    final ownerPhone = resolveOwnerPhone(booking.ownerPhone);

    final farmerMsg = generateFarmerSms(booking, token);
    final ownerMsg = generateOwnerSms(booking, token);

    bool ownerDelivered = false;
    String ownerDeliveryMethod = 'Pending Free Relay / Share';
    String? ownerError;

    // 1. On Android phone, send REAL free SIM SMS to Owner immediately
    if (ownerPhone.length == 10) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final simSent = await sendDirectAndroidSms(ownerPhone, ownerMsg);
        if (simSent) {
          ownerDelivered = true;
          ownerDeliveryMethod = 'Android SIM SMS (Free)';
        }
      }

      // 2. Also try Fast2SMS if account is unlocked/recharged
      if (!ownerDelivered) {
        final gwRes = await _tryFast2Sms(phone10Digit: ownerPhone, message: ownerMsg);
        if (gwRes['success'] == true) {
          ownerDelivered = true;
          ownerDeliveryMethod = 'SMS Gateway';
        }
      }

      // Notify any extra verifiedOwnerNumbers if configured
      for (final extra in verifiedOwnerNumbers) {
        final cleanExtra = cleanPhone(extra);
        if (cleanExtra.length == 10 && cleanExtra != ownerPhone) {
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
            await sendDirectAndroidSms(cleanExtra, ownerMsg);
          } else {
            await _tryFast2Sms(phone10Digit: cleanExtra, message: ownerMsg);
          }
        }
      }
    } else {
      ownerError = 'Invalid owner phone number ($ownerPhone).';
    }

    // 3. Log in Firestore SmsQueue (allows Android Relay device to auto-send SIM SMS for Web bookings!)
    String? smsQueueId;
    if (ownerPhone.length == 10) {
      try {
        final qRef = _smsQueueCol.doc();
        await qRef.set({
          'bookingId': bookingId ?? booking.id,
          'token': token,
          'equipmentName': booking.equipmentName,
          'farmerName': booking.farmerName,
          'farmerPhone': farmerPhone,
          'ownerPhone': ownerPhone,
          'message': ownerMsg,
          'status': ownerDelivered ? 'sent' : 'pending',
          'deliveryMethod': ownerDeliveryMethod,
          'createdAt': FieldValue.serverTimestamp(),
        });
        smsQueueId = qRef.id;
      } catch (e) {
        debugPrint('⚠️ [SmsQueue Write Error]: $e');
      }
    }

    if (!ownerDelivered && ownerError == null) {
      ownerError = kIsWeb
          ? 'Free mode: Tap SMS / WhatsApp Owner below, or enable Relay on Android app.'
          : 'Grant SMS permission or tap SMS / WhatsApp Owner below.';
    }

    // 4. Optional farmer SMS check
    bool farmerDelivered = false;
    if (farmerPhone.length == 10 && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // Avoid double-prompting if already failed permission on owner
      if (ownerDelivered) {
        farmerDelivered = await sendDirectAndroidSms(farmerPhone, farmerMsg);
      }
    } else if (farmerPhone.length == 10) {
      final fRes = await _tryFast2Sms(phone10Digit: farmerPhone, message: farmerMsg);
      farmerDelivered = fRes['success'] == true;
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
      'smsQueueId': smsQueueId,
      'gatewayDelivered': ownerDelivered || farmerDelivered,
    };
  }

  /// Launch native system SMS app with pre-filled message (Free)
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

    try {
      final rawUri = Uri.parse('sms:+91$clean?body=${Uri.encodeComponent(message)}');
      await launchUrl(rawUri, mode: LaunchMode.externalApplication);
      return true;
    } catch (_) {}

    return false;
  }

  /// Launch WhatsApp with pre-filled message directly to user's phone (Free)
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

  /// Trigger native SMS app on mobile if direct SIM SMS was not already sent
  static Future<void> triggerInstantBookingNotification({
    required BookingModel booking,
    required String token,
  }) async {
    final ownerPhone = resolveOwnerPhone(booking.ownerPhone);
    final ownerMsg = generateOwnerSms(booking, token);

    if (!kIsWeb) {
      await launchNativeSms(ownerPhone, ownerMsg);
    }
  }
}
