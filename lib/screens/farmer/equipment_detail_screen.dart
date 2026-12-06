import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../models/equipment_model.dart';
import '../../models/booking_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/sms_service.dart';
import '../../widgets/top_notification_banner.dart';

class EquipmentDetailScreen extends StatefulWidget {
  final EquipmentModel equipment;

  const EquipmentDetailScreen({
    Key? key,
    required this.equipment,
  }) : super(key: key);

  @override
  State<EquipmentDetailScreen> createState() => _EquipmentDetailScreenState();
}

class _EquipmentDetailScreenState extends State<EquipmentDetailScreen> {
  final _firestoreService = FirestoreService();
  final _smsPhoneController = TextEditingController();

  int _days = 1;
  bool _needDriver = false;
  bool _isBooking = false;

  static const double _driverRatePerDay = 400.0;

  @override
  void initState() {
    super.initState();
    final currentPhone = AuthService.currentUser?.phone ?? '';
    _smsPhoneController.text = currentPhone.isNotEmpty ? currentPhone : '8610647099';
  }

  @override
  void dispose() {
    _smsPhoneController.dispose();
    super.dispose();
  }

  double get _machineTotal => widget.equipment.pricePerDay * _days;
  double get _driverTotal => _needDriver ? (_driverRatePerDay * _days) : 0.0;
  double get _totalPrice => _machineTotal + _driverTotal;

  Future<void> _handleConfirmCashBooking() async {
    final smsPhone = _smsPhoneController.text.trim();
    if (smsPhone.length != 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid 10-digit mobile number for SMS alerts.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isBooking = true);

    try {
      final farmer = AuthService.currentUser;
      final booking = BookingModel(
        id: '',
        equipmentId: widget.equipment.id,
        equipmentName: widget.equipment.name,
        equipmentImage: widget.equipment.imageUrl.isNotEmpty
            ? widget.equipment.imageUrl
            : EquipmentModel.getDefaultImage(widget.equipment.type),
        farmerPhone: farmer?.phone ?? smsPhone,
        farmerName: farmer?.fullName ?? 'MADHUKANTH',
        ownerPhone: widget.equipment.ownerPhone,
        days: _days,
        pricePerDay: widget.equipment.pricePerDay,
        totalAmount: _totalPrice,
        smsAlertPhone: smsPhone,
        bookingDate: DateTime.now(),
        status: 'Confirmed',
        needDriver: _needDriver,
        driverCharge: _driverTotal,
      );

      String bookingId = 'BK-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      try {
        bookingId = await _firestoreService.createBooking(booking);
      } catch (_) {
        // Catalogue fallback
      }

      final token = bookingId.length > 8 ? bookingId.substring(0, 8).toUpperCase() : bookingId.toUpperCase();

      // 1. Dispatch SMS to Equipment Owner FIRST (Free Android SIM / SmsQueue Relay / Gateway)
      final smsResult = await SmsService.sendBookingSms(
        booking: booking,
        token: token,
        bookingId: bookingId,
      );
      final ownerPhone = (smsResult['ownerPhone'] as String?) ?? SmsService.resolveOwnerPhone(booking.ownerPhone);
      final ownerMsg = (smsResult['ownerMsg'] as String?) ?? SmsService.generateOwnerSms(booking, token);
      final initialOwnerDelivered = smsResult['ownerDelivered'] == true;
      final initialDeliveryMethod = (smsResult['ownerDeliveryMethod'] as String?) ?? 'Pending Free Relay / Share';
      final ownerError = smsResult['ownerError'] as String?;
      final smsQueueId = smsResult['smsQueueId'] as String?;

      final farmerPhone = (smsResult['farmerPhone'] as String?) ?? SmsService.cleanPhone(booking.smsAlertPhone);
      final farmerMsg = (smsResult['farmerMsg'] as String?) ?? SmsService.generateFarmerSms(booking, token);
      final farmerDelivered = smsResult['farmerDelivered'] == true;

      if (!initialOwnerDelivered) {
        SmsService.triggerInstantBookingNotification(booking: booking, token: token);
      }

      if (!mounted) return;

      // 2. Display Top Notification Bar sliding down from the status bar on screen
      TopNotificationBanner.show(
        context: context,
        title: initialOwnerDelivered ? 'Owner SMS Sent (+91 $ownerPhone)' : 'Booking Confirmed!',
        sender: 'AgriRental SMS',
        phone: ownerPhone,
        message: initialOwnerDelivered
            ? ownerMsg
            : 'Tap to send SMS alert to Owner (+91 $ownerPhone) for ${widget.equipment.name} (#$token).',
        onTap: () => SmsService.launchNativeSms(ownerPhone, ownerMsg),
      );

      // 3. Confirmation Receipt Dialog showing live Owner SMS Alert & Farmer Notification status
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          contentPadding: const EdgeInsets.all(16),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32), size: 42),
                const SizedBox(height: 8),
                const Text(
                  'Booking Confirmed!',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF1B5E20)),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFF9A825)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.payments_outlined, size: 13, color: Color(0xFFF57F17)),
                      SizedBox(width: 5),
                      Text(
                        'Pay cash before taking machinery',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFFF57F17)),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 16),
                _buildReceiptRow('Booking Token', '#$token'),
                _buildReceiptRow('Equipment', widget.equipment.name),
                _buildReceiptRow('Owner Contact', '+91 $ownerPhone'),
                _buildReceiptRow('Rental Duration', '$_days ${_days == 1 ? "Day" : "Days"}'),
                _buildReceiptRow(
                  'Driver / Operator',
                  _needDriver ? 'Included (+₹${_driverTotal.toStringAsFixed(0)})' : 'Self-Operated (₹0)',
                ),
                _buildReceiptRow('Total Cash Due', '₹${_totalPrice.toStringAsFixed(0)}', isBold: true),
                const Divider(height: 16),

                // Live Owner SMS Alert Card (auto-updates if Android Relay sends SIM SMS!)
                StreamBuilder<DocumentSnapshot>(
                  stream: smsQueueId != null ? SmsService.watchSmsQueueDoc(smsQueueId) : null,
                  builder: (context, qSnap) {
                    bool ownerDelivered = initialOwnerDelivered;
                    String deliveryMethod = initialDeliveryMethod;

                    if (qSnap.hasData && qSnap.data!.exists) {
                      final qData = qSnap.data!.data() as Map<String, dynamic>? ?? {};
                      if (qData['status'] == 'sent') {
                        ownerDelivered = true;
                        deliveryMethod = (qData['deliveryMethod'] ?? 'Android SIM SMS').toString();
                      }
                    }

                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ownerDelivered ? const Color(0xFFF1F8E9) : const Color(0xFFFFF8E1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: ownerDelivered ? const Color(0xFFA5D6A7) : const Color(0xFFFFCC80),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                ownerDelivered ? Icons.sms_rounded : Icons.notifications_active_outlined,
                                color: ownerDelivered ? const Color(0xFF1B5E20) : const Color(0xFFE65100),
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Owner SMS Alert: +91 $ownerPhone',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 11.5,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    Text(
                                      ownerDelivered
                                          ? 'Sent via $deliveryMethod'
                                          : (ownerError ?? 'Free mode: Tap SMS or WhatsApp Owner below'),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: ownerDelivered ? const Color(0xFF2E7D32) : const Color(0xFFBF360C),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: ownerDelivered ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  ownerDelivered ? 'SENT' : 'READY',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 9.5),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: Text(
                              ownerMsg,
                              style: TextStyle(fontSize: 10.5, color: Colors.grey[850], height: 1.3),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => SmsService.launchNativeSms(ownerPhone, ownerMsg),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF1B5E20),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 7),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                                  ),
                                  icon: const Icon(Icons.sms_rounded, size: 13),
                                  label: const Text('SMS Owner', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => SmsService.launchWhatsApp(ownerPhone, ownerMsg),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF25D366),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 7),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                                  ),
                                  icon: const Icon(Icons.chat_bubble_rounded, size: 13),
                                  label: const Text('WhatsApp Owner', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),

                // Farmer Receipt Status Row
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Farmer (+91 $farmerPhone): ${farmerDelivered ? "SMS Sent" : "Tap to share receipt"}',
                          style: TextStyle(fontSize: 10.5, color: Colors.grey[800], fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () => SmsService.launchNativeSms(farmerPhone, farmerMsg),
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: Size.zero),
                        child: const Text('SMS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                      ),
                      TextButton(
                        onPressed: () => SmsService.launchWhatsApp(farmerPhone, farmerMsg),
                        style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: Size.zero),
                        child: const Text('WhatsApp', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Done & View in My Bookings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red[700],
        ),
      );
    } finally {
      if (mounted) setState(() => _isBooking = false);
    }
  }

  Widget _buildReceiptRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: isBold ? const Color(0xFF1B5E20) : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eq = widget.equipment;
    final isAvailable = eq.isAvailable;

    final ColorFilter? imageColorFilter = isAvailable
        ? null
        : const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0,      0,      0,      1, 0,
          ]);

    final manualCostEstimate = 4500.0 * _days;
    final estimatedSavings = (manualCostEstimate - _totalPrice).clamp(1200.0, 15000.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      appBar: AppBar(
        title: Text(eq.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        toolbarHeight: 48,
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 780;
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWide ? 1020 : 600),
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 20 : 12,
                  vertical: isWide ? 16 : 10,
                ),
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 5,
                            child: _buildDetailsColumn(
                              eq: eq,
                              isAvailable: isAvailable,
                              imageColorFilter: imageColorFilter,
                              estimatedSavings: estimatedSavings,
                              imageHeight: 165,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 6,
                            child: _buildBookingPanel(eq, isAvailable),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildDetailsColumn(
                            eq: eq,
                            isAvailable: isAvailable,
                            imageColorFilter: imageColorFilter,
                            estimatedSavings: estimatedSavings,
                            imageHeight: 135,
                          ),
                          const SizedBox(height: 10),
                          _buildBookingPanel(eq, isAvailable),
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailsColumn({
    required EquipmentModel eq,
    required bool isAvailable,
    required ColorFilter? imageColorFilter,
    required double estimatedSavings,
    required double imageHeight,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Compact Hero Photo
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            children: [
              SizedBox(
                height: imageHeight,
                width: double.infinity,
                child: ColorFiltered(
                  colorFilter: imageColorFilter ??
                      const ColorFilter.mode(Colors.transparent, BlendMode.multiply),
                  child: Image.network(
                    eq.imageUrl.isNotEmpty ? eq.imageUrl : EquipmentModel.getDefaultImage(eq.type),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: Colors.grey[200],
                      child: const Icon(Icons.agriculture, size: 52, color: Color(0xFF1B5E20)),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 8,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    eq.type,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
              ),
              Positioned(
                bottom: 8,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isAvailable ? const Color(0xFF1B5E20) : Colors.grey[800],
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isAvailable ? const Color(0xFF76FF03) : Colors.grey[400],
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isAvailable ? 'AVAILABLE' : 'NOT AVAILABLE',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Compact Summary + Specs Card
        Card(
          elevation: 1,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        eq.name,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1B5E20),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '₹${eq.pricePerDay.toStringAsFixed(0)}/day',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1B5E20),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.location_on, color: Color(0xFF2E7D32), size: 15),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        eq.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.person, color: Color(0xFF2E7D32), size: 15),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${eq.ownerName} • +91 ${eq.ownerPhone}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey[800]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _buildSpecBadge(eq.powerHp, const Color(0xFFE8F5E9), const Color(0xFF1B5E20)),
                    _buildSpecBadge(eq.fuelType, const Color(0xFFFFF3E0), const Color(0xFFE65100)),
                    _buildSpecBadge(
                      'Save ~₹${estimatedSavings.toStringAsFixed(0)} vs manual',
                      const Color(0xFFE8F5E9),
                      const Color(0xFF2E7D32),
                    ),
                  ],
                ),
                if (eq.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    eq.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey[700], height: 1.35),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSpecBadge(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget _buildBookingPanel(EquipmentModel eq, bool isAvailable) {
    if (!isAvailable) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: Colors.grey[700], size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Currently unavailable or rented out. Check back once the owner marks it active.',
                style: TextStyle(color: Colors.grey[700], fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      elevation: 1.5,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFF1B5E20), width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header + Duration Stepper on single compact row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Book Equipment',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: Color(0xFF1B5E20)),
                ),
                Container(
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        icon: const Icon(Icons.remove, size: 16),
                        onPressed: _days > 1 ? () => setState(() => _days--) : null,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          '$_days ${_days == 1 ? "Day" : "Days"}',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1B5E20),
                          ),
                        ),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        icon: const Icon(Icons.add, size: 16),
                        onPressed: () => setState(() => _days++),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Side-by-side compact Driver/Operator selector
            const Text(
              'Driver / Operator',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _buildDriverOptionChip(
                    selected: !_needDriver,
                    title: 'Self-Operated',
                    subtitle: '₹0 extra',
                    onTap: () => setState(() => _needDriver = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildDriverOptionChip(
                    selected: _needDriver,
                    title: 'With Driver',
                    subtitle: '+₹400/day',
                    onTap: () => setState(() => _needDriver = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Compact SMS Phone Input
            const Text(
              'SMS Booking Mobile Number',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: _smsPhoneController,
              keyboardType: TextInputType.phone,
              maxLength: 10,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                counterText: '',
                prefixIcon: const Icon(Icons.phone, color: Color(0xFF2E7D32), size: 18),
                prefixText: '+91 ',
                prefixStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                hintText: '10-digit mobile number',
                filled: true,
                fillColor: Colors.grey[50],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 10),

            // Compact Payment Strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF9A825).withValues(alpha: 0.45)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.payments_outlined, color: Color(0xFFF57F17), size: 17),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pay cash before taking machinery • Zero advance',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5, color: Color(0xFFE65100)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Compact Price Breakdown & Total
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _needDriver
                      ? 'Rent ₹${_machineTotal.toStringAsFixed(0)} + Driver ₹${_driverTotal.toStringAsFixed(0)}'
                      : 'Machine Rent (${_days}d @ ₹${eq.pricePerDay.toStringAsFixed(0)})',
                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                ),
                Text(
                  'Total: ₹${_totalPrice.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1B5E20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Confirm Button
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                onPressed: _isBooking ? null : _handleConfirmCashBooking,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1B5E20),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 1.5,
                ),
                icon: _isBooking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.handshake_outlined, size: 18),
                label: Text(
                  _isBooking ? 'Confirming Rental...' : 'Confirm Rental (Pay Cash)',
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDriverOptionChip({
    required bool selected,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE8F5E9) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xFF2E7D32) : Colors.grey[300]!,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? const Color(0xFF1B5E20) : Colors.grey,
              size: 16,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 10.5, color: Colors.grey[700]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
