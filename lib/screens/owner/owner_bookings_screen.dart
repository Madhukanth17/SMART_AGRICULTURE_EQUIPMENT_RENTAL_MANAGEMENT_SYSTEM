import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/booking_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';

class OwnerBookingsScreen extends StatefulWidget {
  const OwnerBookingsScreen({Key? key}) : super(key: key);

  @override
  State<OwnerBookingsScreen> createState() => _OwnerBookingsScreenState();
}

class _OwnerBookingsScreenState extends State<OwnerBookingsScreen> {
  final _firestoreService = FirestoreService();

  Future<void> _handleCompleteBooking(BookingModel booking) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Confirm Cash Receipt & Return', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Equipment: ${booking.equipmentName}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('Farmer: ${booking.farmerName} (+91 ${booking.smsAlertPhone})'),
            const SizedBox(height: 6),
            Text('Rental Duration: ${booking.days} ${booking.days == 1 ? "Day" : "Days"}'),
            if (booking.needDriver) ...[
              const SizedBox(height: 6),
              Text('Driver / Operator: Provided (+₹${booking.driverCharge.toStringAsFixed(0)})', style: const TextStyle(color: Color(0xFFE65100), fontWeight: FontWeight.w600)),
            ],
            const Divider(height: 20),
            Text(
              'Cash to Collect: ₹${booking.totalAmount.toStringAsFixed(0)}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xFF1B5E20)),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF9A825).withOpacity(0.5)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: Color(0xFFF57F17)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pay cash before taking machinery. Please verify cash payment has been collected in full before closing.',
                      style: TextStyle(fontSize: 11.5, color: Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E20),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Confirm Cash Collected'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _firestoreService.completeBooking(booking.id, booking.equipmentId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Cash payment of ₹${booking.totalAmount.toStringAsFixed(0)} verified and equipment returned!'),
          backgroundColor: const Color(0xFF2E7D32),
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = AuthService.currentUser;

    if (owner == null) {
      return const Center(child: Text('Please login to view rental requests.'));
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: StreamBuilder<List<BookingModel>>(
          stream: _firestoreService.getOwnerBookingsStream(owner.phone),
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
                    'Failed to load rental requests: ${snapshot.error}',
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
                        child: const Icon(Icons.assignment_outlined, size: 40, color: Color(0xFF1B5E20)),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'No Rental Requests Yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'When local farmers rent your agricultural machinery, requests will appear here with cash amounts and driver requirements.',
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
                        // Status Badge and Date
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: isConfirmed ? const Color(0xFFE8F5E9) : Colors.grey[200],
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isConfirmed ? const Color(0xFF2E7D32) : Colors.grey[400]!,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isConfirmed ? Icons.hourglass_top_rounded : Icons.check_circle_rounded,
                                    size: 13,
                                    color: isConfirmed ? const Color(0xFF2E7D32) : Colors.grey[700],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isConfirmed ? 'Active Rental (Machinery on Field)' : 'Completed & Returned',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isConfirmed ? const Color(0xFF2E7D32) : Colors.grey[700],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              dateStr,
                              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                            ),
                          ],
                        ),
                        const Divider(height: 18),

                        // Equipment Info Row
                        Row(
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
                                  // Driver Needed Badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: b.needDriver ? const Color(0xFFFFF8E1) : const Color(0xFFE8F5E9),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: b.needDriver ? const Color(0xFFF9A825) : const Color(0xFF2E7D32).withOpacity(0.4),
                                      ),
                                    ),
                                    child: Text(
                                      b.needDriver ? '🚜 Driver Operator Needed (+₹${b.driverCharge.toStringAsFixed(0)})' : '👨‍🌾 Self-Operated by Farmer',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: b.needDriver ? const Color(0xFFF57F17) : const Color(0xFF1B5E20),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Farmer Details Box
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9FBF8),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[200]!),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.person_rounded, size: 16, color: Color(0xFF2E7D32)),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Farmer: ${b.farmerName}',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(Icons.phone_rounded, size: 16, color: Color(0xFF0288D1)),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Contact / SMS: +91 ${b.smsAlertPhone}',
                                    style: TextStyle(fontSize: 13, color: Colors.grey[800], fontWeight: FontWeight.w500),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 20),

                        // Total Earnings & Action Button
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Pay cash before taking machinery',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFF57F17)),
                                ),
                                Text(
                                  '₹${b.totalAmount.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF1B5E20),
                                  ),
                                ),
                              ],
                            ),
                            if (isConfirmed)
                              ElevatedButton.icon(
                                onPressed: () => _handleCompleteBooking(b),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B5E20),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                ),
                                icon: const Icon(Icons.check_circle_outline, size: 16),
                                label: const Text(
                                  'Confirm Cash & Return',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ),
                          ],
                        ),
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
}
