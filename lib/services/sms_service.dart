import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/booking_model.dart';
import 'web_fetch_stub.dart' if (dart.library.js_interop) 'web_fetch_web.dart';

class SmsService {
  static final SmsService _instance = SmsService._internal();
  factory SmsService() => _instance;
  SmsService._internal();

  static const MethodChannel _androidSmsChannel =
      MethodChannel('com.example.agri_rental/sms');

  static CollectionReference get _smsQueueCol =>
      FirebaseFirestore.instance.collection('SmsQueue');

  static CollectionReference get _usersCol =>
      FirebaseFirestore.instance.collection('Users');

  static StreamSubscription<QuerySnapshot>? _relaySubscription;
  static final Set<String> _processingQueueIds = {};
  static bool _isRelayActive = false;
  static bool get isRelayActive => _isRelayActive;

  /// Optional Fast2SMS API Key (auto-used if account has API route enabled)
  static const String fast2smsApiKey =
      '233WNdZTXAbynjhTFQy4AgRApfHK3k5iFqMsjfo2Jov9QRxqscIRESpz3edAaHCV1lCiYViCa1nmlz5s';

  /// Optional hardcoded owner CallMeBot WhatsApp API keys: {'10digitPhone': 'callmebotApiKey'}
  /// Owners can also save their API key directly in Owner Profile -> Instant WhatsApp Alerts.
  static const Map<String, String> ownerWhatsAppKeys = {};

  /// Optional Meta WhatsApp Cloud API credentials (if configured)
  static const String metaPhoneNumberId = '';
  static const String metaAccessToken = '';

  /// Placeholder demo catalogue owner numbers
  static const Set<String> _demoPlaceholderPhones = {
    '9876543210',
    '9840123456',
    '9443012345',
  };

  /// Verified presentation owner phone number (Madhukanth)
  static const String presentationOwnerPhone = '8610647099';

  static const List<String> verifiedOwnerNumbers = [
    presentationOwnerPhone,
  ];

  /// Format phone to standard 10-digit Indian mobile
  static String cleanPhone(String raw) {
    String digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('91') && digits.length == 12) {
      digits = digits.substring(2);
    }
    return digits;
  }

  /// Resolve the target owner phone
  static String resolveOwnerPhone(String rawOwnerPhone) {
    final cleaned = cleanPhone(rawOwnerPhone);
    if ((cleaned.length != 10 || _demoPlaceholderPhones.contains(cleaned)) &&
        verifiedOwnerNumbers.isNotEmpty) {
      return cleanPhone(verifiedOwnerNumbers.first);
    }
    return cleaned;
  }

  /// Generate Farmer SMS/WhatsApp Text
  static String generateFarmerSms(BookingModel booking, String token) {
    return 'Your booking is confirmed! AgriRental: Thanks for booking ${booking.equipmentName}! '
        'Token: #$token. Duration: ${booking.days} Day(s). Total: Rs.${booking.totalAmount.toStringAsFixed(0)}. '
        'Owner: ${resolveOwnerPhone(booking.ownerPhone)}. Pay cash before taking machinery.';
  }

  /// Generate Owner WhatsApp/SMS Alert Text
  static String generateOwnerSms(BookingModel booking, String token) {
    return 'AgriRental Booking Alert! Your ${booking.equipmentName} has been booked! '
        'Farmer: ${booking.farmerName} (+91 ${cleanPhone(booking.farmerPhone)}). '
        'Duration: ${booking.days} Day(s). Cash to collect: Rs.${booking.totalAmount.toStringAsFixed(0)}. '
        'Token: #$token.';
  }

  /// Lookup owner's CallMeBot WhatsApp API key from Firestore Users/{ownerPhone} or fallback map
  static Future<String> getOwnerWhatsAppKey(String ownerPhone10) async {
    final clean = cleanPhone(ownerPhone10);
    if (ownerWhatsAppKeys.containsKey(clean) && ownerWhatsAppKeys[clean]!.trim().isNotEmpty) {
      return ownerWhatsAppKeys[clean]!.trim();
    }
    try {
      final doc = await _usersCol.doc(clean).get().timeout(const Duration(seconds: 5));
      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        final key = (data['whatsappApiKey'] ?? '').toString().trim();
        if (key.isNotEmpty) return key;
      }
    } catch (_) {}
    return '';
  }

  static List<String> get _localBridgeBaseUrls {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return const ['http://10.0.2.2:3005', 'http://localhost:3005'];
    }
    return const ['http://localhost:3005'];
  }

  /// Check whether the free local WhatsApp Bridge (whatsapp_bridge/server.js) is running & linked
  static Future<Map<String, dynamic>> checkLocalBridgeStatus() async {
    for (final baseUrl in _localBridgeBaseUrls) {
      try {
        final res = await http
            .get(Uri.parse('$baseUrl/health'))
            .timeout(const Duration(seconds: 2));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          return {
            'running': true,
            'connected': data['connected'] == true,
            'connectedPhone': (data['connectedPhone'] ?? '').toString(),
            'status': (data['status'] ?? '').toString(),
            'baseUrl': baseUrl,
          };
        }
      } catch (_) {}
    }
    return {'running': false, 'connected': false};
  }

  /// Send WhatsApp message SILENTLY in background (no browser tabs, no WhatsApp UI popup)
  /// 0. Local Free WhatsApp Bridge (whatsapp_bridge/server.js on localhost:3005) — instant, 0 fees!
  /// 1. Meta WhatsApp Cloud API (if configured)
  /// 2. CallMeBot Free WhatsApp API (if API key saved)
  static Future<Map<String, dynamic>> sendSilentOwnerWhatsApp({
    required String ownerPhone,
    required String message,
    String? overrideApiKey,
  }) async {
    final clean = cleanPhone(ownerPhone);
    if (clean.length != 10) {
      return {'success': false, 'error': 'Invalid 10-digit owner phone number'};
    }

    // 0. Try Local Free WhatsApp Bridge (instant, reliable, works offline from third-party bots)
    for (final baseUrl in _localBridgeBaseUrls) {
      try {
        final res = await http
            .post(
              Uri.parse('$baseUrl/send-whatsapp'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'phone': clean,
                'message': message,
              }),
            )
            .timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          if (data['success'] == true) {
            return {'success': true, 'method': 'WhatsApp Instant Bridge (Free Auto)'};
          }
        }
      } catch (_) {}
    }

    // 1. Try Meta WhatsApp Cloud API if configured (supports CORS on Web + Mobile)
    if (metaPhoneNumberId.isNotEmpty && metaAccessToken.isNotEmpty) {
      try {
        final res = await http.post(
          Uri.parse('https://graph.facebook.com/v21.0/$metaPhoneNumberId/messages'),
          headers: {
            'Authorization': 'Bearer $metaAccessToken',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'messaging_product': 'whatsapp',
            'to': '91$clean',
            'type': 'text',
            'text': {'body': message},
          }),
        ).timeout(const Duration(seconds: 6));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          return {'success': true, 'method': 'WhatsApp Cloud API (Auto)'};
        }
      } catch (_) {}
    }

    // 2. Try CallMeBot Free WhatsApp API (completely free, silent background GET)
    final apiKey = (overrideApiKey != null && overrideApiKey.trim().isNotEmpty)
        ? overrideApiKey.trim()
        : await getOwnerWhatsAppKey(clean);

    if (apiKey.isEmpty) {
      return {
        'success': false,
        'error': 'Run Start WhatsApp Bridge.bat (localhost:3005) & scan QR once, or save CallMeBot key.',
      };
    }

    final url = 'https://api.callmebot.com/whatsapp.php'
        '?phone=91$clean'
        '&text=${Uri.encodeComponent(message)}'
        '&apikey=${Uri.encodeComponent(apiKey)}';

    if (kIsWeb) {
      final ok = await sendSilentNoCorsGet(url);
      if (ok) {
        return {'success': true, 'method': 'WhatsApp Instant Alert (Free Auto)'};
      }
      return {'success': false, 'error': 'Browser could not reach WhatsApp alert API.'};
    }

    try {
      final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      debugPrint('💬 [CallMeBot Response ($clean)]: ${res.statusCode} ${res.body}');
      if ((res.statusCode == 200 || res.statusCode == 201) &&
          !res.body.toUpperCase().contains('ERROR')) {
        return {'success': true, 'method': 'WhatsApp Instant Alert (Free Auto)'};
      }
      return {'success': false, 'error': 'CallMeBot returned ${res.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': 'WhatsApp API unreachable: $e'};
    }
  }

  /// Optional Fast2SMS HTTP attempt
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

  /// Start Free Android SMS Relay listener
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

  /// Dispatch booking alert to Equipment Owner FIRST:
  /// 1. Silent background WhatsApp Alert (CallMeBot / Meta Cloud API) — ZERO popups/tabs!
  /// 2. Android Direct SIM SMS (on Android APK)
  /// 3. Fast2SMS (if recharged)
  static Future<Map<String, dynamic>> sendBookingSms({
    required BookingModel booking,
    required String token,
    String? bookingId,
  }) async {
    final farmerPhone = cleanPhone(
        booking.smsAlertPhone.isNotEmpty ? booking.smsAlertPhone : booking.farmerPhone);
    String ownerPhone = resolveOwnerPhone(booking.ownerPhone);

    final farmerMsg = generateFarmerSms(booking, token);
    final ownerMsg = generateOwnerSms(booking, token);

    bool ownerDelivered = false;
    String ownerDeliveryMethod = 'Pending WhatsApp Setup';
    String? ownerError;

    if (ownerPhone.length == 10) {
      // 1. Silent Background WhatsApp Delivery (no browser sites/tabs opened!)
      final waRes = await sendSilentOwnerWhatsApp(
        ownerPhone: ownerPhone,
        message: ownerMsg,
      );
      if (waRes['success'] == true) {
        ownerDelivered = true;
        ownerDeliveryMethod = (waRes['method'] as String?) ?? 'WhatsApp Instant Alert';
      } else {
        ownerError = waRes['error'] as String?;
      }

      // Presentation fallback: if another equipment owner has no WhatsApp key linked,
      // route the live demo alert silently to Madhukanth's verified owner number.
      if (!ownerDelivered && ownerPhone != presentationOwnerPhone) {
        final presWaRes = await sendSilentOwnerWhatsApp(
          ownerPhone: presentationOwnerPhone,
          message: ownerMsg,
        );
        if (presWaRes['success'] == true) {
          ownerDelivered = true;
          ownerPhone = presentationOwnerPhone;
          ownerDeliveryMethod =
              '${(presWaRes['method'] as String?) ?? 'WhatsApp Instant Alert'} (Demo Owner)';
          ownerError = null;
        }
      }

      // 2. On Android phone, also fall back to direct SIM SMS if WhatsApp wasn't linked
      if (!ownerDelivered && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final simSent = await sendDirectAndroidSms(ownerPhone, ownerMsg);
        if (simSent) {
          ownerDelivered = true;
          ownerDeliveryMethod = 'Android SIM SMS (Free)';
          ownerError = null;
        }
      }

      // 3. Optional Fast2SMS fallback
      if (!ownerDelivered) {
        final gwRes = await _tryFast2Sms(phone10Digit: ownerPhone, message: ownerMsg);
        if (gwRes['success'] == true) {
          ownerDelivered = true;
          ownerDeliveryMethod = 'SMS Gateway';
          ownerError = null;
        }
      }
    } else {
      ownerError = 'Invalid owner phone number ($ownerPhone).';
    }

    // Log in Firestore SmsQueue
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

    // Optional farmer receipt
    bool farmerDelivered = false;
    if (farmerPhone.length == 10 && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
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

    try {
      final rawUri = Uri.parse('sms:+91$clean?body=${Uri.encodeComponent(message)}');
      await launchUrl(rawUri, mode: LaunchMode.externalApplication);
      return true;
    } catch (_) {}

    return false;
  }

  /// Launch WhatsApp manually (only called when user explicitly clicks a WhatsApp button)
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

  static Future<void> triggerInstantBookingNotification({
    required BookingModel booking,
    required String token,
  }) async {
    // Silent dispatch is handled inside sendBookingSms without opening external sites.
  }
}
