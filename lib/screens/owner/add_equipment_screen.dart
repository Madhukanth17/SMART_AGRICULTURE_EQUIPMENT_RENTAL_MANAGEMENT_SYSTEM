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
  final EquipmentModel? equipmentToEdit;

  const AddEquipmentScreen({
    Key? key,
    this.onEquipmentAdded,
    this.equipmentToEdit,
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

  static final List<String> _selectableCategories =
      EquipmentModel.categories.where((c) => c != 'All').toList();

  String _selectedType = _selectableCategories.first;
  File? _pickedImageFile;
  Uint8List? _pickedImageBytes;
  String? _existingImageUrl;
  bool _useDefaultPhoto = true;
  bool _useGpsLocation = true;
  bool _isFetchingLocation = false;
  bool _isSaving = false;

  String? _gpsCoordinates;
  double? _latitude;
  double? _longitude;

  bool get _isEditMode => widget.equipmentToEdit != null;

  @override
  void initState() {
    super.initState();
    final eq = widget.equipmentToEdit;
    if (eq != null) {
      _selectedType = _selectableCategories.contains(eq.type)
          ? eq.type
          : _selectableCategories.first;
      _nameController.text = eq.name;
      _priceController.text = eq.pricePerDay % 1 == 0
          ? eq.pricePerDay.toStringAsFixed(0)
          : eq.pricePerDay.toStringAsFixed(2);
      _hpController.text = eq.powerHp;
      _fuelController.text = eq.fuelType;
      _descriptionController.text = eq.description;
      _existingImageUrl = eq.imageUrl;
      _useDefaultPhoto = eq.imageUrl.trim().isEmpty;
      _latitude = eq.latitude;
      _longitude = eq.longitude;
      if (eq.location.trim().isNotEmpty) {
        _useGpsLocation = false;
        _manualAddressController.text = eq.location;
        _gpsCoordinates = eq.location;
      } else {
        _fetchGpsLocation();
      }
    } else {
      _fetchGpsLocation();
    }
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

  Future<void> _fetchGpsLocation({bool forceFresh = false}) async {
    setState(() => _isFetchingLocation = true);
    try {
      final pos = await _locationService.getCurrentLocation(forceFresh: forceFresh);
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
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 70,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        setState(() {
          _pickedImageBytes = bytes;
          if (!kIsWeb) {
            _pickedImageFile = File(picked.path);
          }
          _useDefaultPhoto = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to pick photo: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<String> _uploadImageIfNeeded() async {
    if (_useDefaultPhoto) {
      return EquipmentModel.getDefaultImage(_selectedType);
    }

    if (_pickedImageBytes == null && _pickedImageFile == null) {
      if (_existingImageUrl != null && _existingImageUrl!.isNotEmpty) {
        return _existingImageUrl!;
      }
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
      return _existingImageUrl ?? EquipmentModel.getDefaultImage(_selectedType);
    } catch (e) {
      if (_pickedImageBytes != null) {
        return 'data:image/jpeg;base64,${base64Encode(_pickedImageBytes!)}';
      }
      return _existingImageUrl ?? EquipmentModel.getDefaultImage(_selectedType);
    }
  }

  Future<void> _saveEquipment() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter Equipment Name and Rent / Day rate before publishing.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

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
      double? finalLat = _latitude;
      double? finalLon = _longitude;

      if (!_useGpsLocation) {
        final resolved = await _locationService.geocodeAddress(
          finalLocation,
          nearLat: _latitude,
          nearLon: _longitude,
        );
        if (resolved != null) {
          finalLat = resolved.latitude;
          finalLon = resolved.longitude;
        } else if (_isEditMode &&
            widget.equipmentToEdit?.location.trim().toLowerCase() !=
                finalLocation.toLowerCase()) {
          // Avoid carrying stale GPS coords when owner explicitly entered a different address
          finalLat = null;
          finalLon = null;
        }
      }

      final imageUrl = await _uploadImageIfNeeded();

      final cleanedPrice = _priceController.text.replaceAll(RegExp(r'[^0-9.]'), '');
      final parsedPrice = double.tryParse(cleanedPrice) ?? 0;

      if (_isEditMode) {
        final updatedEquipment = widget.equipmentToEdit!.copyWith(
          name: _nameController.text.trim(),
          type: _selectedType,
          pricePerDay: parsedPrice,
          description: _descriptionController.text.trim(),
          imageUrl: imageUrl,
          location: finalLocation,
          latitude: finalLat,
          longitude: finalLon,
          powerHp: _hpController.text.trim().isNotEmpty ? _hpController.text.trim() : '45 HP',
          fuelType: _fuelController.text.trim().isNotEmpty ? _fuelController.text.trim() : 'Diesel',
        );

        await _firestoreService.updateEquipment(
          updatedEquipment,
          ownerPhone: owner.phone,
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Equipment details updated successfully!'),
            backgroundColor: Color(0xFF2E7D32),
          ),
        );
        Navigator.pop(context, true);
        return;
      }

      final newEquipment = EquipmentModel(
        id: '',
        name: _nameController.text.trim(),
        type: _selectedType,
        pricePerDay: parsedPrice,
        description: _descriptionController.text.trim(),
        imageUrl: imageUrl,
        ownerPhone: owner.phone,
        ownerName: owner.fullName,
        isAvailable: true,
        location: finalLocation,
        latitude: finalLat,
        longitude: finalLon,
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

    final bodyContent = LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isWide ? 1020 : 580),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 20 : 12,
                vertical: isWide ? 14 : 10,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Compact Header Banner
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [const Color(0xFF1B5E20), catColor.withValues(alpha: 0.9)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _isEditMode ? Icons.edit_note_rounded : Icons.agriculture_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isEditMode ? 'Edit Farm Equipment' : 'List Farm Equipment',
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  _isEditMode
                                      ? 'Update rent price, photo, specifications or location'
                                      : 'Rent your machinery directly to local farmers',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    if (isWide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: _buildMachineDetailsCard(catColor)),
                          const SizedBox(width: 14),
                          Expanded(flex: 5, child: _buildMediaLocationSubmitColumn()),
                        ],
                      )
                    else ...[
                      _buildMachineDetailsCard(catColor),
                      const SizedBox(height: 10),
                      _buildMediaLocationSubmitColumn(),
                    ],
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    if (_isEditMode) {
      return Scaffold(
        backgroundColor: const Color(0xFFF7F9F6),
        appBar: AppBar(
          title: Text(
            'Edit: ${widget.equipmentToEdit!.name}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          backgroundColor: const Color(0xFF1B5E20),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: bodyContent,
      );
    }

    return bodyContent;
  }

  InputDecoration _denseFieldDecoration({
    String? hintText,
    String? prefixText,
    Color? focusedColor,
  }) {
    return InputDecoration(
      isDense: true,
      hintText: hintText,
      hintStyle: TextStyle(
        color: Colors.grey[400],
        fontWeight: FontWeight.normal,
        fontSize: 12.5,
      ),
      prefixText: prefixText,
      prefixStyle: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF1B5E20)),
      filled: true,
      fillColor: const Color(0xFFF9FBF8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: focusedColor ?? const Color(0xFF1B5E20), width: 1.6),
      ),
    );
  }

  Widget _buildMachineDetailsCard(Color catColor) {
    return Card(
      elevation: 1.5,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.category_rounded, color: catColor, size: 18),
                const SizedBox(width: 6),
                const Text(
                  'Machine Classification & Details',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1B5E20)),
                ),
              ],
            ),
            const Divider(height: 14),

            // Category + Name
            const Text('Equipment Category', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 4),
            DropdownButtonFormField<String>(
              initialValue: _selectedType,
              isExpanded: true,
              decoration: _denseFieldDecoration(focusedColor: catColor),
              items: _selectableCategories.map((type) {
                return DropdownMenuItem(
                  value: type,
                  child: Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _getCategoryColor(type),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(type, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedType = val);
              },
            ),
            const SizedBox(height: 10),

            const Text('Machine Name & Model', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 4),
            TextFormField(
              controller: _nameController,
              style: const TextStyle(fontSize: 13),
              decoration: _denseFieldDecoration(hintText: 'e.g. Mahindra 575 DI 45 HP Tractor'),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'Please enter the equipment name';
                }
                return null;
              },
            ),
            const SizedBox(height: 10),

            // Power, Fuel & Rent Price in one compact row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Power / Size', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      const SizedBox(height: 4),
                      TextFormField(
                        controller: _hpController,
                        style: const TextStyle(fontSize: 13),
                        decoration: _denseFieldDecoration(hintText: '45 HP'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Fuel Type', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      const SizedBox(height: 4),
                      TextFormField(
                        controller: _fuelController,
                        style: const TextStyle(fontSize: 13),
                        decoration: _denseFieldDecoration(hintText: 'Diesel'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Rent / Day (₹)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                      const SizedBox(height: 4),
                      TextFormField(
                        controller: _priceController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        decoration: _denseFieldDecoration(hintText: 'e.g. 1500', prefixText: '₹ '),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Enter rate';
                          }
                          final cleaned = val.replaceAll(RegExp(r'[^0-9.]'), '');
                          final parsed = double.tryParse(cleaned);
                          if (parsed == null || parsed <= 0) {
                            return 'Invalid rate';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            const Text('Features & Condition (Optional)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 4),
            TextFormField(
              controller: _descriptionController,
              maxLines: 2,
              style: const TextStyle(fontSize: 12.5),
              decoration: _denseFieldDecoration(
                hintText: 'e.g. Good condition with driver option, low diesel usage.',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaLocationSubmitColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Compact Photo + Location Card
        Card(
          elevation: 1.5,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.photo_camera_rounded, color: Color(0xFF0288D1), size: 18),
                    SizedBox(width: 6),
                    Text(
                      'Photo & Location',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF1B5E20)),
                    ),
                  ],
                ),
                const Divider(height: 14),

                // Compact Photo Row
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 96,
                        height: 74,
                        color: Colors.grey[200],
                        child: _pickedImageBytes != null
                            ? Image.memory(_pickedImageBytes!, fit: BoxFit.cover)
                            : Image.network(
                                (!_useDefaultPhoto && _existingImageUrl != null && _existingImageUrl!.isNotEmpty)
                                    ? _existingImageUrl!
                                    : EquipmentModel.getDefaultImage(_selectedType),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.agriculture,
                                  size: 36,
                                  color: Color(0xFF1B5E20),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => _pickImage(ImageSource.gallery),
                            icon: const Icon(kIsWeb ? Icons.folder_open : Icons.photo_library, size: 15),
                            label: Text(
                              kIsWeb ? 'Choose Photo' : 'Gallery',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1B5E20),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              minimumSize: const Size(0, 34),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              if (!kIsWeb) ...[
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _pickImage(ImageSource.camera),
                                    icon: const Icon(Icons.camera_alt, size: 14),
                                    label: const Text('Camera', style: TextStyle(fontSize: 11.5)),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 6),
                                      minimumSize: const Size(0, 32),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    setState(() {
                                      _pickedImageBytes = null;
                                      _pickedImageFile = null;
                                      _useDefaultPhoto = true;
                                    });
                                  },
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    minimumSize: const Size(0, 32),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  child: const Text('Use Default', style: TextStyle(fontSize: 11.5)),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Compact Location Toggle Chips
                Row(
                  children: [
                    Expanded(
                      child: _buildLocationModeChip(
                        selected: _useGpsLocation,
                        icon: Icons.my_location,
                        label: 'Auto GPS',
                        onTap: () => setState(() => _useGpsLocation = true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildLocationModeChip(
                        selected: !_useGpsLocation,
                        icon: Icons.edit_location_alt_outlined,
                        label: 'Manual Address',
                        onTap: () => setState(() => _useGpsLocation = false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                if (_useGpsLocation)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF2E7D32).withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.my_location, color: Color(0xFF2E7D32), size: 17),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _gpsCoordinates ?? 'Fetching GPS coordinates...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                          ),
                        ),
                        if (_isFetchingLocation)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          InkWell(
                            onTap: () => _fetchGpsLocation(forceFresh: true),
                            child: const Padding(
                              padding: EdgeInsets.all(2),
                              child: Icon(Icons.refresh, size: 18, color: Color(0xFF1B5E20)),
                            ),
                          ),
                      ],
                    ),
                  )
                else
                  TextFormField(
                    controller: _manualAddressController,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: _denseFieldDecoration(hintText: 'Enter Village, Taluk, District'),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Submit Button
        SizedBox(
          height: 44,
          child: ElevatedButton.icon(
            onPressed: _isSaving ? null : _saveEquipment,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E20),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 1.5,
            ),
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : Icon(_isEditMode ? Icons.save_rounded : Icons.add_task, size: 18),
            label: Text(
              _isSaving
                  ? (_isEditMode ? 'Saving Changes...' : 'Listing Equipment...')
                  : (_isEditMode ? 'Save Equipment Changes' : 'Publish Equipment to Rentals'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLocationModeChip({
    required bool selected,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE8F5E9) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xFF2E7D32) : Colors.grey[300]!,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: selected ? const Color(0xFF1B5E20) : Colors.grey[700]),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? const Color(0xFF1B5E20) : Colors.grey[800],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
