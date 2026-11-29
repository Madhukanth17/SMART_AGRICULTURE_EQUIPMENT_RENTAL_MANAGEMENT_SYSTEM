import 'package:flutter/material.dart';

class CropAcreEstimatorScreen extends StatefulWidget {
  const CropAcreEstimatorScreen({super.key});

  @override
  State<CropAcreEstimatorScreen> createState() => _CropAcreEstimatorScreenState();
}

class _CropAcreEstimatorScreenState extends State<CropAcreEstimatorScreen> {
  double _acres = 2.0;
  String _selectedCrop = 'Paddy (Rice)';
  String _selectedSoil = 'Wetland Clay';
  String _selectedOperation = 'Puddling / Rotavator';
  bool _needDriver = true;

  final List<String> _crops = [
    'Paddy (Rice)',
    'Sugarcane',
    'Groundnut',
    'Banana',
    'Maize',
    'Cotton',
  ];

  final List<String> _soils = [
    'Wetland Clay',
    'Dryland Red Loam',
    'Black Cotton Soil',
    'Alluvial River Soil',
  ];

  final List<String> _operations = [
    'Puddling / Rotavator',
    'Deep Ploughing / Cultivator',
    'Sowing & Seed Drill',
    'Weeding / Inter-cultivation',
    'Harvest & Threshing',
  ];

  double get _hoursPerAcre {
    switch (_selectedOperation) {
      case 'Puddling / Rotavator':
        return _selectedSoil.contains('Wetland') ? 2.5 : 1.8;
      case 'Deep Ploughing / Cultivator':
        return _selectedSoil.contains('Black') ? 2.2 : 1.5;
      case 'Sowing & Seed Drill':
        return 1.2;
      case 'Weeding / Inter-cultivation':
        return 1.0;
      case 'Harvest & Threshing':
        return _selectedCrop.contains('Paddy') ? 1.5 : 2.0;
      default:
        return 2.0;
    }
  }

  double get _dieselPerHour => 4.2;
  double get _totalHours => _acres * _hoursPerAcre;
  double get _estimatedDieselLiters => _totalHours * _dieselPerHour;

  double get _hourlyRate {
    if (_selectedOperation.contains('Harvest')) return 1600.0;
    if (_selectedOperation.contains('Puddling')) return 950.0;
    return 800.0;
  }

  double get _machineryRentalCost => _totalHours * _hourlyRate;
  double get _driverBata => _needDriver ? (_acres <= 3 ? 400.0 : 800.0) : 0.0;
  double get _totalEstimatedCost => _machineryRentalCost + _driverBata;

  String get _recommendedEquipmentType {
    if (_selectedOperation.contains('Harvest')) return 'Harvester';
    if (_selectedOperation.contains('Rotavator')) return 'Rotavator';
    if (_selectedOperation.contains('Ploughing')) return 'Cultivator';
    if (_selectedOperation.contains('Sowing')) return 'Seed Drill';
    return 'Tractor';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      appBar: AppBar(
        title: const Text(
          'Crop & Acre Rental Estimator',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
        backgroundColor: const Color(0xFF1B5E20),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1B5E20).withValues(alpha: 0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.calculate_rounded, color: Color(0xFFF9A825), size: 28),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Acre & Diesel Rental Estimator',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Estimate operating hours, diesel consumption & cash needed before booking.',
                              style: TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Card 1: Crop, Field Size & Soil Inputs
                Card(
                  elevation: 1.5,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '1. Field & Crop Specifications',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1B5E20)),
                        ),
                        const Divider(height: 20),

                        // Field Size Slider (Acres & Cents)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Field Size:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFF2E7D32)),
                              ),
                              child: Text(
                                '${_acres.toStringAsFixed(1)} Acres (${(_acres * 100).toInt()} Cents)',
                                style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF1B5E20), fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          value: _acres,
                          min: 0.5,
                          max: 15.0,
                          divisions: 29,
                          activeColor: const Color(0xFF1B5E20),
                          inactiveColor: Colors.grey[300],
                          label: '${_acres.toStringAsFixed(1)} Acres',
                          onChanged: (val) => setState(() => _acres = val),
                        ),
                        const SizedBox(height: 10),

                        // Crop Selection
                        const Text('Crop Type:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[300]!),
                            color: const Color(0xFFF9FBF8),
                          ),
                          child: DropdownButton<String>(
                            value: _selectedCrop,
                            isExpanded: true,
                            underline: const SizedBox(),
                            items: _crops.map((c) => DropdownMenuItem(value: c, child: Text(c, style: const TextStyle(fontSize: 13)))).toList(),
                            onChanged: (val) => setState(() => _selectedCrop = val!),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Soil Condition
                        const Text('Soil Condition:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[300]!),
                            color: const Color(0xFFF9FBF8),
                          ),
                          child: DropdownButton<String>(
                            value: _selectedSoil,
                            isExpanded: true,
                            underline: const SizedBox(),
                            items: _soils.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 13)))).toList(),
                            onChanged: (val) => setState(() => _selectedSoil = val!),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Operation Type
                        const Text('Farm Operation:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[300]!),
                            color: const Color(0xFFF9FBF8),
                          ),
                          child: DropdownButton<String>(
                            value: _selectedOperation,
                            isExpanded: true,
                            underline: const SizedBox(),
                            items: _operations.map((o) => DropdownMenuItem(value: o, child: Text(o, style: const TextStyle(fontSize: 13)))).toList(),
                            onChanged: (val) => setState(() => _selectedOperation = val!),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Driver Bata Checkbox
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Include Professional Operator / Driver', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          subtitle: const Text('Trained driver bata (+₹400/day)', style: TextStyle(fontSize: 11)),
                          value: _needDriver,
                          activeColor: const Color(0xFF1B5E20),
                          onChanged: (val) => setState(() => _needDriver = val),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Card 2: Live Estimated Rental Breakdown (Output)
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFF9A825), width: 1.5),
                    ),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              '2. Estimated Cost & Hours',
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF1B5E20)),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3E0),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text('Live Calc', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFFE65100))),
                            ),
                          ],
                        ),
                        const Divider(height: 20),

                        _buildOutputRow(Icons.timer_outlined, 'Estimated Operating Time', '${_totalHours.toStringAsFixed(1)} Hours (~${_hoursPerAcre.toStringAsFixed(1)} hrs/acre)'),
                        const SizedBox(height: 10),
                        _buildOutputRow(Icons.local_gas_station_outlined, 'Estimated Diesel Consumption', '${_estimatedDieselLiters.toStringAsFixed(0)} Liters (~4.2 L/hr)'),
                        const SizedBox(height: 10),
                        _buildOutputRow(Icons.agriculture_outlined, 'Machinery Base Rental', '₹${_machineryRentalCost.toStringAsFixed(0)}'),
                        if (_needDriver) ...[
                          const SizedBox(height: 10),
                          _buildOutputRow(Icons.person_pin_circle_outlined, 'Driver Bata / Allowance', '₹${_driverBata.toStringAsFixed(0)}'),
                        ],
                        const Divider(height: 22),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Total Cash Required:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                Text('Pay cash before taking machinery', style: TextStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                            Text(
                              '₹${_totalEstimatedCost.toStringAsFixed(0)}',
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF1B5E20)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Recommendation & 1-Click Action
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.recommend, color: Color(0xFF2E7D32), size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Recommended Machinery: $_recommendedEquipmentType suitable for $_selectedCrop in $_selectedSoil.',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1B5E20)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1B5E20),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: const Icon(Icons.search, size: 18),
                            label: Text(
                              'Find Available $_recommendedEquipmentType',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOutputRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 17, color: const Color(0xFF2E7D32)),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(fontSize: 13, color: Colors.grey[700])),
        const Spacer(),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87)),
      ],
    );
  }
}
