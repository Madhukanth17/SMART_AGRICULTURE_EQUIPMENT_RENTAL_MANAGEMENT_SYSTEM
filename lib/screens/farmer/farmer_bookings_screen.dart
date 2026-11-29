import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/booking_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/sms_service.dart';

class FarmerBookingsScreen extends StatelessWidget {
  const FarmerBookingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final farmer = AuthService.currentUser;
    final firestoreService = FirestoreService();

    if (farmer == null) {
      return const Center(child: Text('Please login to view your bookings.'));
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: StreamBuilder<List<BookingModel>>(
          stream: firestoreService.getFarmerBookingsStream(farmer.phone),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: Color(0xFF1B5E20)),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Failed to load bookings: ${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              );
            }

            final bookings = snapshot.data ?? [];

            if (bookings.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.receipt_long_rounded, size: 40, color: Color(0xFF1B5E20)),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No Machinery Booked Yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Explore available tractors, rotavators, and harvesters on the Rentals tab to book equipment for your farm.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              itemCount: bookings.length,
              itemBuilder: (context, index) {
                final b = bookings[index];
                final dateStr = DateFormat('dd MMM yyyy, hh:mm a').format(b.bookingDate);
                final shortOrderId = b.id.length > 8 ? b.id.substring(0, 8).toUpperCase() : b.id.toUpperCase();
                final isConfirmed = b.isConfirmed;

                return Card(
                  elevation: 2.5,
                  margin: const EdgeInsets.only(bottom: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Row: Order ID & Status Badge
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Booking #$shortOrderId',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey[700],
                                letterSpacing: 0.5,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isConfirmed
                                    ? const Color(0xFFE8F5E9)
                                    : (b.isCancelled ? const Color(0xFFFFEBEE) : Colors.grey[200]),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isConfirmed
                                      ? const Color(0xFF2E7D32)
                                      : (b.isCancelled ? Colors.red[300]! : Colors.grey[400]!),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isConfirmed
                                        ? Icons.check_circle_rounded
                                        : (b.isCancelled ? Icons.cancel_outlined : Icons.done_all_rounded),
                                    size: 13,
                                    color: isConfirmed
                                        ? const Color(0xFF2E7D32)
                                        : (b.isCancelled ? Colors.red[700] : Colors.grey[700]),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    b.status,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isConfirmed
                                        ? const Color(0xFF2E7D32)
                                        : (b.isCancelled ? Colors.red[700] : Colors.grey[700]),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),

                        // Equipment Photo & Info Row
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 75,
                                height: 75,
                                child: Image.network(
                                  b.equipmentImage,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: Colors.grey[200],
                                    child: const Icon(Icons.agriculture, color: Color(0xFF1B5E20)),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    b.equipmentName,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1B5E20),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Duration: ${b.days} ${b.days == 1 ? "Day" : "Days"}',
                                    style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                                  ),
                                  const SizedBox(height: 4),
                                  // Driver Status Pill
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: b.needDriver ? const Color(0xFFFFF8E1) : const Color(0xFFE8F5E9),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: b.needDriver ? const Color(0xFFF9A825) : const Color(0xFF2E7D32).withOpacity(0.4),
                                      ),
                                    ),
                                    child: Text(
                                      b.needDriver ? '🚜 Driver Operator: Included (+₹${b.driverCharge.toStringAsFixed(0)})' : '👨‍🌾 Self-Operated by Farmer',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: b.needDriver ? const Color(0xFFF57F17) : const Color(0xFF1B5E20),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      const Icon(Icons.sms_outlined, size: 14, color: Color(0xFF2E7D32)),
                                      const SizedBox(width: 4),
                                      Text(
                                        'SMS Alert: +91 ${b.smsAlertPhone}',
                                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 18),

                        // Payment Rule Notice Banner
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF8E1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFF9A825).withOpacity(0.5)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.payments_outlined, size: 15, color: Color(0xFFF57F17)),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Payment: Pay cash before taking machinery',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFF57F17),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Bottom Row: Date & Cash Total
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              dateStr,
                              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                            ),
                            Row(
                              children: [
                                const Text(
                                  'Cash Due: ',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '₹${b.totalAmount.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF1B5E20),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Handover Slip & Inspection Checklist Action
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _showHandoverSlipDialog(context, b, shortOrderId),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF1B5E20),
                              side: const BorderSide(color: Color(0xFF2E7D32)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            icon: const Icon(Icons.assignment_turned_in_outlined, size: 16),
                            label: const Text(
                              'View Digital Handover Slip & Inspection',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Direct SMS & WhatsApp Alert Action Buttons
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  final farmerMsg = SmsService.generateFarmerSms(b, shortOrderId);
                                  SmsService.launchNativeSms(b.smsAlertPhone.isNotEmpty ? b.smsAlertPhone : b.farmerPhone, farmerMsg);
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF1B5E20),
                                  side: BorderSide(color: Colors.grey[400]!),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                ),
                                icon: const Icon(Icons.sms_outlined, size: 14),
                                label: const Text('SMS Receipt', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  final farmerMsg = SmsService.generateFarmerSms(b, shortOrderId);
                                  SmsService.launchWhatsApp(b.smsAlertPhone.isNotEmpty ? b.smsAlertPhone : b.farmerPhone, farmerMsg);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF25D366),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                ),
                                icon: const Icon(Icons.chat, size: 14),
                                label: const Text('WhatsApp Alert', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ),
                          ],
                        ),

                        // Cancel Booking Button (for active confirmed bookings)
                        if (isConfirmed) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => _handleCancelBooking(context, b, shortOrderId, firestoreService),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red[700],
                                side: BorderSide(color: Colors.red[300]!),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                padding: const EdgeInsets.symmetric(vertical: 6),
                              ),
                              icon: const Icon(Icons.cancel_outlined, size: 15, color: Colors.red),
                              label: const Text(
                                'Cancel Booking',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.red),
                              ),
                            ),
                          ),
                        ] else if (b.isCancelled) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
                            decoration: BoxDecoration(
                              color: Colors.red[50],
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red[200]!),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.info_outline, size: 14, color: Colors.red[700]),
                                const SizedBox(width: 6),
                                Text(
                                  'This booking was cancelled. Machinery is available for others.',
                                  style: TextStyle(fontSize: 11, color: Colors.red[700], fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _handleCancelBooking(
    BuildContext context,
    BookingModel b,
    String shortOrderId,
    FirestoreService firestoreService,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red[50],
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.cancel_outlined, color: Colors.red[700], size: 24),
            ),
            const SizedBox(width: 12),
            const Text('Cancel Booking', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to cancel booking #$shortOrderId for ${b.equipmentName}?',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFE082)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFFF57F17), size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No cancellation fee. The machinery will be immediately released back to the rental catalogue.',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey[850]),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep Booking', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await firestoreService.cancelBooking(b.id, b.equipmentId);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Booking cancelled successfully. Machinery released to catalogue.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Failed to cancel: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[700],
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Yes, Cancel', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showHandoverSlipDialog(BuildContext context, BookingModel b, String shortOrderId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        contentPadding: const EdgeInsets.all(22),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Challan Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: Color(0xFFE8F5E9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.verified, color: Color(0xFF2E7D32), size: 22),
                      ),
                      const SizedBox(width: 8),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('AgriRental South India', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Color(0xFF1B5E20))),
                          Text('Machinery Handover Challan', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 20),

              // Token Badge
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFF9A825)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Rental Token ID:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    Text('#TN-VLR-2026-$shortOrderId', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFFE65100))),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Details List
              _buildChallanRow('Equipment', b.equipmentName),
              _buildChallanRow('Farmer Name', b.farmerName),
              _buildChallanRow('Farmer Phone', '+91 ${b.farmerPhone}'),
              _buildChallanRow('Rental Duration', '${b.days} Day(s)'),
              _buildChallanRow('Driver Service', b.needDriver ? 'Village Operator (+₹${b.driverCharge.toStringAsFixed(0)})' : 'Self-Operated'),
              _buildChallanRow('Cash Payment Term', 'Pay cash before taking machinery'),
              _buildChallanRow('Total Cash Due', '₹${b.totalAmount.toStringAsFixed(0)}'),
              const Divider(height: 20),

              // 5-Point Safety & Fitness Checklist
              const Text('5-Point Pre-Rental Fitness Checklist:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF1B5E20))),
              const SizedBox(height: 8),
              _buildCheckItem('Engine Oil & Radiator Coolant Levels Checked'),
              _buildCheckItem('Hydraulic 3-Point Linkage Lift Tested'),
              _buildCheckItem('Tire Pressure & Wetland Cage Wheels Ready'),
              _buildCheckItem('Diesel Fuel Tank Level Logged'),
              _buildCheckItem('Rotavator Blades & PTO Shaft Safety Guard Intact'),
              const Divider(height: 20),

              // Verification Seal
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.security_update_good, color: Color(0xFF2E7D32), size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Verified Pre-Rental Inspection & Field Dispatch Ready.',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B5E20),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Close Challan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChallanRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildCheckItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          const Icon(Icons.check_box_rounded, color: Color(0xFF2E7D32), size: 16),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 11, color: Colors.black87))),
        ],
      ),
    );
  }
}

