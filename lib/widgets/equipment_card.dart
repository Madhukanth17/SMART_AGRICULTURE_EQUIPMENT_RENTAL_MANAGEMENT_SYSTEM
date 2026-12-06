import 'package:flutter/material.dart';
import '../models/equipment_model.dart';

class EquipmentCard extends StatelessWidget {
  final EquipmentModel equipment;
  final VoidCallback onTap;
  final VoidCallback? onBookNow;
  final double? distanceInKm;
  final bool isOwnerView;
  final Function(bool)? onToggleAvailability;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const EquipmentCard({
    Key? key,
    required this.equipment,
    required this.onTap,
    this.onBookNow,
    this.distanceInKm,
    this.isOwnerView = false,
    this.onToggleAvailability,
    this.onEdit,
    this.onDelete,
  }) : super(key: key);

  Color _getCategoryColor(String type) {
    switch (type) {
      case 'Tractor':
        return const Color(0xFFE65100); // Deep Orange
      case 'Harvester':
        return const Color(0xFFF57F17); // Golden Amber
      case 'Rotavator':
        return const Color(0xFF00796B); // Deep Teal
      case 'Cultivator':
        return const Color(0xFFC2185B); // Crimson Rose
      case 'Seed Drill':
        return const Color(0xFF2E7D32); // Forest Green
      case 'Pesticide Sprayer':
        return const Color(0xFF7B1FA2); // Purple
      case 'Water Pump':
        return const Color(0xFF0288D1); // Cyan Blue
      case 'Thresher':
        return const Color(0xFF6D4C41); // Earth Brown
      default:
        return const Color(0xFF1B5E20);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAvailable = equipment.isAvailable;
    final categoryColor = _getCategoryColor(equipment.type);

    // Crisp grayscale filter for unavailable items
    final ColorFilter? imageColorFilter = isAvailable
        ? null
        : const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0,      0,      0,      1, 0,
          ]);

    return Container(
      decoration: BoxDecoration(
        color: isAvailable ? Colors.white : Colors.grey[200],
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isAvailable ? categoryColor.withValues(alpha: 0.4) : Colors.grey[400]!,
          width: isAvailable ? 1.5 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isAvailable ? categoryColor.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Photo Banner with Overlays
              Expanded(
                flex: 12,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColorFiltered(
                        colorFilter: imageColorFilter ??
                            const ColorFilter.mode(Colors.transparent, BlendMode.multiply),
                        child: Image.network(
                          equipment.imageUrl.isNotEmpty
                              ? equipment.imageUrl
                              : EquipmentModel.getDefaultImage(equipment.type),
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return Container(
                              color: const Color(0xFFE8F5E9).withOpacity(0.4),
                              child: const Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(0xFF1B5E20),
                                ),
                              ),
                            );
                          },
                          errorBuilder: (_, __, ___) => Container(
                            color: Colors.grey[200],
                            child: const Icon(Icons.agriculture, size: 40, color: Color(0xFF1B5E20)),
                          ),
                        ),
                      ),
                    ),

                    if (!isAvailable)
                      Positioned.fill(
                        child: Container(color: Colors.grey[900]!.withValues(alpha: 0.38)),
                      ),

                    // Category Pill (Top-Left) with distinct theme color
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: isAvailable ? categoryColor : Colors.grey[800],
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                        ),
                        child: Text(
                          equipment.type,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    // Availability Indicator Dot / Badge (Top-Right)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isAvailable ? const Color(0xFF1B5E20) : const Color(0xFFC62828),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: isAvailable
                                  ? const Color(0xFF1B5E20).withValues(alpha: 0.3)
                                  : Colors.black26,
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isAvailable ? const Color(0xFF76FF03) : Colors.white,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isAvailable
                                  ? 'AVAILABLE'
                                  : (isOwnerView ? 'OFFLINE' : 'NOT AVAILABLE'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Distance Badge (Bottom-Right)
                    if (distanceInKm != null)
                      Positioned(
                        bottom: 6,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.95),
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.near_me, size: 10, color: Color(0xFF1B5E20)),
                              const SizedBox(width: 3),
                              Text(
                                distanceInKm! < 1
                                    ? '${(distanceInKm! * 1000).toStringAsFixed(0)} m'
                                    : '${distanceInKm!.toStringAsFixed(1)} km',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1B5E20),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // Rating Pill (Bottom-Left)
                    Positioned(
                      bottom: 6,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.75),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star, color: Color(0xFFF9A825), size: 11),
                            const SizedBox(width: 3),
                            Text(
                              equipment.rating.toString(),
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Compact Card Details
              Expanded(
                flex: isOwnerView ? 11 : 10,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            equipment.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(Icons.location_on, size: 11, color: Color(0xFF2E7D32)),
                              const SizedBox(width: 2),
                              Expanded(
                                child: Text(
                                  equipment.location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),

                          // Specs chips (Power, Fuel & Owner Price preview)
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: isAvailable ? const Color(0xFFE8F5E9) : Colors.grey[300],
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isAvailable
                                        ? const Color(0xFF2E7D32).withValues(alpha: 0.2)
                                        : Colors.grey[400]!,
                                  ),
                                ),
                                child: Text(
                                  equipment.powerHp,
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: isAvailable ? const Color(0xFF1B5E20) : Colors.grey[700],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: isAvailable ? Colors.orange[50] : Colors.grey[300],
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isAvailable ? Colors.orange[200]! : Colors.grey[400]!,
                                  ),
                                ),
                                child: Text(
                                  equipment.fuelType,
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: isAvailable ? Colors.orange[900] : Colors.grey[700],
                                  ),
                                ),
                              ),
                              if (isOwnerView) ...[
                                const Spacer(),
                                Text(
                                  '₹${equipment.pricePerDay.toStringAsFixed(0)}/d',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF1B5E20),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),

                      // Rate and Action Button Row
                      if (!isOwnerView)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAvailable ? 'Pay before taking' : 'Currently booked',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    color: isAvailable ? const Color(0xFFF57F17) : Colors.grey[600],
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '₹${equipment.pricePerDay.toStringAsFixed(0)}/d',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    color: isAvailable ? const Color(0xFF1B5E20) : Colors.grey[700],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(
                              height: 28,
                              child: ElevatedButton(
                                onPressed: isAvailable ? (onBookNow ?? onTap) : onTap,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isAvailable ? const Color(0xFF1B5E20) : Colors.grey[600],
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: Text(
                                  isAvailable ? 'Book' : 'Not Available',
                                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        // Owner Quick Controls on the card
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Text(
                                  isAvailable ? 'Active' : 'Off',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isAvailable ? const Color(0xFF2E7D32) : Colors.grey[600],
                                  ),
                                ),
                                Transform.scale(
                                  scale: 0.7,
                                  child: Switch(
                                    value: isAvailable,
                                    activeColor: const Color(0xFF1B5E20),
                                    onChanged: onToggleAvailability,
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (onEdit != null)
                                  InkWell(
                                    onTap: onEdit,
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE8F5E9),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: const Color(0xFF2E7D32).withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.edit_outlined, size: 13, color: Color(0xFF1B5E20)),
                                          SizedBox(width: 3),
                                          Text(
                                            'Edit',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF1B5E20),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                if (onEdit != null && onDelete != null) const SizedBox(width: 8),
                                if (onDelete != null)
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                    tooltip: 'Delete',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    onPressed: onDelete,
                                  ),
                              ],
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
