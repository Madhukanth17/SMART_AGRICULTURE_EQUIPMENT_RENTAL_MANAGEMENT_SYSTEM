import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../../models/equipment_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/location_service.dart';

class AddEquipmentScreen extends StatefulWidget {
  final VoidCallback? onEquipmentAdded;

  const AddEquipmentScreen({
    Key? key,
    this.onEquipmentAdded,
  }) : super(key: key);

  @override
  State<AddEquipmentScreen> createState() => _AddEquipmentScreenState();
}

class _AddEquipmentScreenState extends State<AddEquipmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _hpController = TextEditingController(text: '45 HP');
  final _fuelController = TextEditingController(text: 'Diesel');
  final _manualAddressController = TextEditingController();

  final _firestoreService = FirestoreService();
  final _locationService = LocationService();
  final _imagePicker = ImagePicker();

  String _selectedType = EquipmentModel.categories.first;
  File? _pickedImageFile;
  Uint8List? _pickedImageBytes;
  bool _useDefaultPhoto = true;
  bool _useGpsLocation = true;
  bool _isFetchingLocation = false;
  bool _isSaving = false;

  String? _gpsCoordinates;
  double? _latitude;
  double? _longitude;

  @override
  void initState() {
    super.initState();
    _fetchGpsLocation();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    _hpController.dispose();
    _fuelController.dispose();
    _manualAddressController.dispose();
    super.dispose();
  }

  Future<void> _fetchGpsLocation() async {
    setState(() => _isFetchingLocation = true);
    try {
      final pos = await _locationService.getCurrentLocation();
      final placeName = await _locationService.getPlaceNameFromCoordinates(
        pos.latitude,
        pos.longitude,
      );
      if (!mounted) return;
      setState(() {
        _latitude = pos.latitude;
        _longitude = pos.longitude;
        _gpsCoordinates = placeName;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.orange[800],
        ),
      );
    } finally {
      if (mounted) setState(() => _isFetchingLocation = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _pickedImageBytes = bytes;
          if (!kIsWeb) {
            _pickedImageFile = File(picked.path);
          }
          _useDefaultPhoto = false;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to pick photo: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<String> _uploadImageIfNeeded() async {
    if (_useDefaultPhoto || (_pickedImageBytes == null && _pickedImageFile == null)) {
      return EquipmentModel.getDefaultImage(_selectedType);
    }

    try {
      if (kIsWeb && _pickedImageBytes != null) {
        return 'data:image/jpeg;base64,${base64Encode(_pickedImageBytes!)}';
      }

      if (_pickedImageFile != null) {
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('equipment_images')
            .child('${DateTime.now().millisecondsSinceEpoch}_${_selectedType.toLowerCase()}.jpg');

        final uploadTask = await storageRef.putFile(_pickedImageFile!);
        return await uploadTask.ref.getDownloadURL();
      }
      return EquipmentModel.getDefaultImage(_selectedType);
    } catch (e) {
      if (_pickedImageBytes != null) {
        return 'data:image/jpeg;base64,${base64Encode(_pickedImageBytes!)}';
      }
      return EquipmentModel.getDefaultImage(_selectedType);
    }
  }

  Future<void> _saveEquipment() async {
    if (!_formKey.currentState!.validate()) return;

    final owner = AuthService.currentUser;
    if (owner == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please login first.')),
      );
      return;
    }

    String finalLocation = '';
    if (_useGpsLocation) {
      if (_gpsCoordinates == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please click "Get Current GPS Location" or switch to manual address.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      finalLocation = _gpsCoordinates!;
    } else {
      finalLocation = _manualAddressController.text.trim();
      if (finalLocation.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter your village/town address.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      final imageUrl = await _uploadImageIfNeeded();

      final newEquipment = EquipmentModel(
        id: '',
        name: _nameController.text.trim(),
        type: _selectedType,
        pricePerDay: double.parse(_priceController.text.trim()),
        description: _descriptionController.text.trim(),
        imageUrl: imageUrl,
        ownerPhone: owner.phone,
        ownerName: owner.fullName,
        isAvailable: true,
        location: finalLocation,
        latitude: _latitude,
        longitude: _longitude,
        createdAt: DateTime.now(),
        powerHp: _hpController.text.trim().isNotEmpty ? _hpController.text.trim() : '45 HP',
        fuelType: _fuelController.text.trim().isNotEmpty ? _fuelController.text.trim() : 'Diesel',
      );

      await _firestoreService.addEquipment(newEquipment);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Equipment added successfully and listed for farmers!'),
          backgroundColor: Color(0xFF2E7D32),
        ),
      );

      // Reset form
      _nameController.clear();
      _priceController.clear();
      _descriptionController.clear();
      _manualAddressController.clear();
      setState(() {
        _pickedImageFile = null;
        _pickedImageBytes = null;
        _useDefaultPhoto = true;
      });

      widget.onEquipmentAdded?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red[700],
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Color _getCategoryColor(String type) {
    switch (type.toLowerCase()) {
      case 'tractor':
        return const Color(0xFFE65100);
      case 'harvester':
        return const Color(0xFFF57F17);
      case 'rotavator':
        return const Color(0xFF00796B);
      case 'cultivator':
        return const Color(0xFFC2185B);
      case 'seed drill':
        return const Color(0xFF2E7D32);
      case 'pesticide sprayer':
        return const Color(0xFF0288D1);
      case 'water pump':
        return const Color(0xFF303F9F);
      case 'thresher':
        return const Color(0xFF7B1FA2);
      default:
        return const Color(0xFF1B5E20);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catColor = _getCategoryColor(_selectedType);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Vibrant Header Banner
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [const Color(0xFF1B5E20), catColor.withOpacity(0.9)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.agriculture_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'List Farm Equipment',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Rent your machinery to local farmers • Pay cash before taking machinery',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withOpacity(0.9),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Card 1: Machine Basic Info
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.category_rounded, color: catColor, size: 20),
                            const SizedBox(width: 8),
                            const Text(
                              'Machine Classification & Details',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1B5E20)),
                            ),
                          ],
                        ),
                        const Divider(height: 20),

                        // Equipment Type Dropdown
                        const Text('Equipment Category', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: _selectedType,
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFFF9FBF8),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: catColor, width: 2),
                            ),
                          ),
                          items: EquipmentModel.categories.map((type) {
                            return DropdownMenuItem(
                              value: type,
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _getCategoryColor(type),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(type, style: const TextStyle(fontWeight: FontWeight.w600)),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedType = val);
                          },
                        ),
                        const SizedBox(height: 16),

                        // Equipment Title / Model
                        const Text('Machine Name & Model', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            hintText: 'e.g. Mahindra 575 DI 45 HP Tractor',
                            filled: true,
                            fillColor: const Color(0xFFF9FBF8),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return 'Please enter the equipment name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Power HP & Fuel Row
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Power / Capacity', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: _hpController,
                                    decoration: InputDecoration(
                                      hintText: 'e.g. 45 HP or 6-Foot',
                                      filled: true,
                                      fillColor: const Color(0xFFF9FBF8),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Fuel / Drive Type', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: _fuelController,
                                    decoration: InputDecoration(
                                      hintText: 'e.g. Diesel / PTO',
                                      filled: true,
                                      fillColor: const Color(0xFFF9FBF8),
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Daily Rent Rate
                        const Text('Rent Price per Day (₹)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _priceController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            prefixText: '₹ ',
                            prefixStyle: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF1B5E20)),
                            hintText: 'e.g. 1500',
                            filled: true,
                            fillColor: const Color(0xFFF9FBF8),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          validator: (val) {
                            if (val == null || double.tryParse(val.trim()) == null) {
                              return 'Please enter a valid daily rental rate';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Description
                        const Text('Features & Condition (Optional)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            hintText: 'e.g. Excellent condition with driver option, low diesel consumption.',
                            filled: true,
                            fillColor: const Color(0xFFF9FBF8),
                            contentPadding: const EdgeInsets.all(12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Card 2: Equipment Photo Section
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.photo_camera_rounded, color: Color(0xFF0288D1), size: 20),
                            const SizedBox(width: 8),
                            const Text(
                              'Equipment Photograph',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1B5E20)),
                            ),
                          ],
                        ),
                        const Divider(height: 20),

                        // Photo Preview (100% Web and Mobile Safe using Image.memory)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            height: 190,
                            width: double.infinity,
                            color: Colors.grey[200],
                            child: _pickedImageBytes != null
                                ? Image.memory(_pickedImageBytes!, fit: BoxFit.cover)
                                : Image.network(
                                    EquipmentModel.getDefaultImage(_selectedType),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      color: Colors.grey[300],
                                      child: const Icon(Icons.agriculture, size: 60, color: Color(0xFF1B5E20)),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Photo Options Buttons
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                onPressed: () => _pickImage(ImageSource.gallery),
                                icon: Icon(kIsWeb ? Icons.folder_open : Icons.photo_library, size: 16),
                                label: Text(
                                  kIsWeb ? 'Choose from File Manager' : 'Gallery',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B5E20),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                            if (!kIsWeb) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: OutlinedButton.icon(
                                  onPressed: () => _pickImage(ImageSource.camera),
                                  icon: const Icon(Icons.camera_alt, size: 16),
                                  label: const Text('Camera', style: TextStyle(fontSize: 12)),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 1,
                              child: OutlinedButton(
                                onPressed: () {
                                  setState(() {
                                    _pickedImageBytes = null;
                                    _pickedImageFile = null;
                                    _useDefaultPhoto = true;
                                  });
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: const Text('Default', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Card 3: Location Section
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.location_on_rounded, color: Color(0xFF7B1FA2), size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Equipment Location',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1B5E20)),
                            ),
                          ],
                        ),
                        const Divider(height: 20),

                        // Toggle Radio: GPS vs Manual
                        Row(
                          children: [
                            Radio<bool>(
                              value: true,
                              groupValue: _useGpsLocation,
                              activeColor: const Color(0xFF1B5E20),
                              onChanged: (val) {
                                if (val != null) setState(() => _useGpsLocation = val);
                              },
                            ),
                            const Text('Auto-detect GPS Location', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        Row(
                          children: [
                            Radio<bool>(
                              value: false,
                              groupValue: _useGpsLocation,
                              activeColor: const Color(0xFF1B5E20),
                              onChanged: (val) {
                                if (val != null) setState(() => _useGpsLocation = val);
                              },
                            ),
                            const Text('Enter Address Manually', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                        const SizedBox(height: 10),

                        if (_useGpsLocation) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF2E7D32).withOpacity(0.3)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.my_location, color: Color(0xFF2E7D32)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _gpsCoordinates ?? 'Fetching GPS coordinates...',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                                if (_isFetchingLocation)
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                else
                                  IconButton(
                                    icon: const Icon(Icons.refresh, size: 20, color: Color(0xFF1B5E20)),
                                    onPressed: _fetchGpsLocation,
                                    tooltip: 'Refresh GPS',
                                  ),
                              ],
                            ),
                          ),
                        ] else ...[
                          TextFormField(
                            controller: _manualAddressController,
                            maxLines: 2,
                            decoration: InputDecoration(
                              hintText: 'Enter Village, Mandal/Tehsil, District',
                              filled: true,
                              fillColor: const Color(0xFFF9FBF8),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Notice Banner: Pay cash before taking machinery
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFF9A825).withOpacity(0.5)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.payments_outlined, color: Color(0xFFF57F17), size: 22),
                      SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Payment Term: Pay cash before taking machinery',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFFF57F17)),
                            ),
                            Text(
                              'Farmers will pay in full cash directly to you when taking or receiving the machinery.',
                              style: TextStyle(fontSize: 11, color: Colors.black87),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Submit Button
                SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _saveEquipment,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 2,
                    ),
                    icon: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.add_task),
                    label: Text(
                      _isSaving ? 'Listing Equipment...' : 'Publish Equipment to Rentals',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
