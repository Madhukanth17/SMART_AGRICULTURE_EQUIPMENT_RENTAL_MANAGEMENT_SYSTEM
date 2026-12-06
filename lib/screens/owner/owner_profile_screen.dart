import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/booking_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/language_service.dart';
import '../../services/sms_service.dart';
import '../auth/login_screen.dart';

class OwnerProfileScreen extends StatefulWidget {
  const OwnerProfileScreen({super.key});

  @override
  State<OwnerProfileScreen> createState() => _OwnerProfileScreenState();
}

class _OwnerProfileScreenState extends State<OwnerProfileScreen> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  final _imagePicker = ImagePicker();
  final _waKeyController = TextEditingController();
  bool _savingWaKey = false;
  bool _bridgeRunning = false;
  bool _bridgeConnected = false;
  String _bridgeConnectedPhone = '';

  @override
  void initState() {
    super.initState();
    _waKeyController.text = AuthService.currentUser?.whatsappApiKey ?? '';
    _loadSavedWhatsAppKey();
    _refreshBridgeStatus();
  }

  Future<void> _refreshBridgeStatus() async {
    final status = await SmsService.checkLocalBridgeStatus();
    if (!mounted) return;
    setState(() {
      _bridgeRunning = status['running'] == true;
      _bridgeConnected = status['connected'] == true;
      _bridgeConnectedPhone = (status['connectedPhone'] ?? '').toString();
    });
  }

  Future<void> _sendBridgeTestAlert() async {
    final owner = AuthService.currentUser;
    final phone = SmsService.cleanPhone(owner?.phone ?? SmsService.presentationOwnerPhone);
    setState(() => _savingWaKey = true);
    try {
      final res = await SmsService.sendSilentOwnerWhatsApp(
        ownerPhone: phone,
        message: 'AgriRental Test Alert! Instant silent WhatsApp notifications are active for +91 $phone.',
      );
      if (!mounted) return;
      final ok = res['success'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Test WhatsApp message delivered silently to +91 $phone!'
                : '${res['error']}',
          ),
          backgroundColor: ok ? const Color(0xFF2E7D32) : Colors.orange[800],
        ),
      );
      await _refreshBridgeStatus();
    } finally {
      if (mounted) setState(() => _savingWaKey = false);
    }
  }

  Future<void> _loadSavedWhatsAppKey() async {
    final owner = AuthService.currentUser;
    final phone = SmsService.cleanPhone(owner?.phone ?? SmsService.presentationOwnerPhone);
    if (_waKeyController.text.trim().isNotEmpty || phone.length != 10) return;
    final savedKey = await SmsService.getOwnerWhatsAppKey(phone);
    if (!mounted || savedKey.isEmpty) return;
    setState(() {
      _waKeyController.text = savedKey;
    });
    if (owner != null) {
      AuthService.currentUser = owner.copyWith(whatsappApiKey: savedKey);
    }
  }

  @override
  void dispose() {
    _waKeyController.dispose();
    super.dispose();
  }

  Future<void> _saveAndTestWhatsAppKey() async {
    final owner = AuthService.currentUser;
    if (owner == null) return;

    final key = _waKeyController.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your CallMeBot API key first.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _savingWaKey = true);
    try {
      await FirebaseFirestore.instance
          .collection('Users')
          .doc(owner.phone)
          .set({'whatsappApiKey': key}, SetOptions(merge: true));

      AuthService.currentUser = owner.copyWith(whatsappApiKey: key);

      final testRes = await SmsService.sendSilentOwnerWhatsApp(
        ownerPhone: owner.phone,
        overrideApiKey: key,
        message: 'AgriRental Connected! Instant silent WhatsApp booking alerts are now active for ${owner.fullName}.',
      );

      if (!mounted) return;
      final ok = testRes['success'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Saved! Test WhatsApp alert sent silently to +91 ${owner.phone}.'
                : 'Key saved, but test failed: ${testRes['error']}',
          ),
          backgroundColor: ok ? const Color(0xFF2E7D32) : Colors.orange[800],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save key: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _savingWaKey = false);
    }
  }

  void _handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(LanguageService.tr('logout'), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to log out of AgriRental?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(LanguageService.tr('cancel'))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B5E20),
              foregroundColor: Colors.white,
            ),
            child: Text(LanguageService.tr('logout')),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      await _authService.logout();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _showPhotoPickerActionSheet() {
    final currentPhoto = AuthService.currentUser?.profileImageUrl ?? '';

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      LanguageService.tr('profile_photo'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1B5E20),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(sheetCtx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                if (kIsWeb) ...[
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE8F5E9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.folder_open, color: Color(0xFF1B5E20), size: 24),
                    ),
                    title: Text(
                      LanguageService.tr('choose_file_manager'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    subtitle: const Text('Browse your computer files and upload photo', style: TextStyle(fontSize: 12)),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _pickAndSavePhoto(ImageSource.gallery);
                    },
                  ),
                ] else ...[
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE8F5E9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.photo_library, color: Color(0xFF1B5E20), size: 24),
                    ),
                    title: Text(
                      LanguageService.tr('choose_gallery'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    subtitle: const Text('Select photo from device photo gallery', style: TextStyle(fontSize: 12)),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _pickAndSavePhoto(ImageSource.gallery);
                    },
                  ),
                  const Divider(height: 12),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF3E0),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.camera_alt, color: Color(0xFFE65100), size: 24),
                    ),
                    title: Text(
                      LanguageService.tr('take_camera'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    subtitle: const Text('Take a new picture with device camera', style: TextStyle(fontSize: 12)),
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      _pickAndSavePhoto(ImageSource.camera);
                    },
                  ),
                ],

                if (currentPhoto.isNotEmpty) ...[
                  const Divider(height: 12),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red[50],
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.delete_outline, color: Colors.red, size: 24),
                    ),
                    title: Text(
                      LanguageService.tr('remove_photo'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.red),
                    ),
                    subtitle: const Text('Remove current profile photo', style: TextStyle(fontSize: 12)),
                    onTap: () async {
                      Navigator.pop(sheetCtx);
                      await _authService.updateProfile(
                        fullName: AuthService.currentUser?.fullName ?? 'MADHUKANTH',
                        profileImageUrl: '',
                        location: AuthService.currentUser?.location ?? '',
                      );
                      if (!mounted) return;
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('🗑️ Profile photo removed.'),
                          backgroundColor: Colors.grey,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickAndSavePhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );

      if (picked != null) {
        final bytes = await picked.readAsBytes();
        final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';

        await _authService.updateProfile(
          fullName: AuthService.currentUser?.fullName ?? 'MADHUKANTH',
          profileImageUrl: base64String,
          location: AuthService.currentUser?.location ?? '',
        );

        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Profile photo updated successfully!'),
            backgroundColor: Color(0xFF2E7D32),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to select image: $e'),
          backgroundColor: Colors.red[700],
        ),
      );
    }
  }

  Widget _buildAvatarWidget(String photoUrl, {double size = 72}) {
    if (photoUrl.isNotEmpty) {
      if (photoUrl.startsWith('data:image')) {
        try {
          final base64Part = photoUrl.split(',').last;
          final bytes = base64Decode(base64Part);
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: size,
            height: size,
          );
        } catch (_) {}
      } else if (photoUrl.startsWith('http')) {
        return Image.network(
          photoUrl,
          fit: BoxFit.cover,
          width: size,
          height: size,
          errorBuilder: (_, __, ___) => Icon(Icons.agriculture, color: Colors.white, size: size * 0.55),
        );
      }
    }
    return Icon(Icons.agriculture, color: Colors.white, size: size * 0.55);
  }

  void _showEditProfileDialog() {
    final user = AuthService.currentUser;
    final initialName = (user?.fullName != null && user!.fullName.trim().isNotEmpty)
        ? user.fullName
        : 'MADHUKANTH';
    final initialLoc = (user?.location != null && user!.location.trim().isNotEmpty)
        ? user.location
        : '';

    final nameCtrl = TextEditingController(text: initialName);
    final locationCtrl = TextEditingController(text: initialLoc);

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              const Icon(Icons.edit_note_rounded, color: Color(0xFF1B5E20), size: 26),
              const SizedBox(width: 8),
              Text(
                LanguageService.tr('edit_profile'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: () {
                            Navigator.pop(dialogCtx);
                            _showPhotoPickerActionSheet();
                          },
                          child: Stack(
                            children: [
                              Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: const Color(0xFF1B5E20), width: 3),
                                  color: const Color(0xFF1B5E20),
                                ),
                                child: ClipOval(
                                  child: _buildAvatarWidget(user?.profileImageUrl ?? '', size: 84),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFF9A825),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.camera_alt, size: 14, color: Color(0xFF1B5E20)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.pop(dialogCtx);
                            _showPhotoPickerActionSheet();
                          },
                          icon: const Icon(Icons.photo_camera, size: 16, color: Color(0xFF1B5E20)),
                          label: Text(
                            LanguageService.tr('change_photo'),
                            style: const TextStyle(color: Color(0xFF1B5E20), fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    LanguageService.tr('full_name'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      hintText: 'Enter owner or business name',
                      filled: true,
                      fillColor: const Color(0xFFF9FBF8),
                      prefixIcon: const Icon(Icons.business_outlined, color: Color(0xFF1B5E20)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    LanguageService.tr('location'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: locationCtrl,
                    decoration: InputDecoration(
                      hintText: 'e.g. Katpadi Village Hub',
                      filled: true,
                      fillColor: const Color(0xFFF9FBF8),
                      prefixIcon: const Icon(Icons.place_outlined, color: Color(0xFF1B5E20)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(LanguageService.tr('cancel')),
            ),
            ElevatedButton(
              onPressed: () async {
                final newName = nameCtrl.text.trim();
                final newLoc = locationCtrl.text.trim();
                if (newName.isEmpty) return;

                await _authService.updateProfile(
                  fullName: newName,
                  profileImageUrl: user?.profileImageUrl ?? '',
                  location: newLoc,
                );

                if (!mounted) return;
                Navigator.pop(dialogCtx);
                setState(() {});

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✅ Owner profile updated successfully!'),
                    backgroundColor: Color(0xFF2E7D32),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1B5E20),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(LanguageService.tr('save_changes')),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: LanguageService.currentLanguage,
      builder: (context, lang, _) {
        final owner = AuthService.currentUser;
        final rawName = owner?.fullName?.trim() ?? '';
        final ownerName = rawName.isNotEmpty ? rawName : 'MADHUKANTH';
        final ownerPhone = owner?.phone ?? SmsService.presentationOwnerPhone;
        final photoUrl = owner?.profileImageUrl ?? '';

        return Scaffold(
          backgroundColor: const Color(0xFFF7F9F6),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Owner Identity Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF1B5E20).withValues(alpha: 0.25),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: _showPhotoPickerActionSheet,
                            borderRadius: BorderRadius.circular(36),
                            child: Stack(
                              children: [
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: const Color(0xFFF9A825), width: 2),
                                  ),
                                  child: ClipOval(
                                    child: _buildAvatarWidget(photoUrl, size: 72),
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF9A825),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.camera_alt, size: 13, color: Color(0xFF1B5E20)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        ownerName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w900,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF9A825),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'OWNER',
                                        style: TextStyle(
                                          color: Color(0xFF1B5E20),
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '+91 $ownerPhone',
                                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    InkWell(
                                      onTap: _showEditProfileDialog,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: 0.22),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.edit, size: 13, color: Colors.white),
                                            const SizedBox(width: 4),
                                            Text(
                                              LanguageService.tr('edit_profile'),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: _showPhotoPickerActionSheet,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF9A825),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.photo_camera, size: 13, color: Color(0xFF1B5E20)),
                                            const SizedBox(width: 4),
                                            Text(
                                              LanguageService.tr('change_photo'),
                                              style: const TextStyle(
                                                color: Color(0xFF1B5E20),
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // REAL EARNINGS TALLY
                    const Text(
                      'Rental Cash Revenue & Records',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1B5E20)),
                    ),
                    const SizedBox(height: 8),

                    StreamBuilder<List<BookingModel>>(
                      stream: _firestoreService.getOwnerBookingsStream(ownerPhone),
                      builder: (context, snapshot) {
                        final bookings = snapshot.data ?? [];
                        final completedBookings = bookings.where((b) => b.isCompleted).toList();
                        final activeBookings = bookings.where((b) => b.isConfirmed).toList();

                        final double totalCollected = completedBookings.fold(0.0, (sum, b) => sum + b.totalAmount);
                        final double pendingCollection = activeBookings.fold(0.0, (sum, b) => sum + b.totalAmount);

                        return Column(
                          children: [
                            Card(
                              elevation: 1.5,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const Text('Total Cash Collected', style: TextStyle(fontSize: 12, color: Colors.grey)),
                                            const SizedBox(height: 4),
                                            Text(
                                              '₹${totalCollected.toStringAsFixed(0)}',
                                              style: const TextStyle(
                                                fontSize: 26,
                                                fontWeight: FontWeight.w900,
                                                color: Color(0xFF1B5E20),
                                              ),
                                            ),
                                            Text(
                                              'From ${completedBookings.length} completed rentals',
                                              style: const TextStyle(fontSize: 11, color: Colors.grey),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFE8F5E9),
                                            borderRadius: BorderRadius.circular(14),
                                          ),
                                          child: const Icon(Icons.payments, color: Color(0xFF1B5E20), size: 30),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 24),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(Icons.pending_actions, size: 16, color: Color(0xFFE65100)),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Active Rentals Awaiting Return: ${activeBookings.length}',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ),
                                        Text(
                                          '₹${pendingCollection.toStringAsFixed(0)} Due',
                                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFE65100)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            if (completedBookings.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.grey[100],
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.grey[300]!),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.info_outline, size: 20, color: Colors.grey[700]),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'No completed rentals yet. When you receive cash upon equipment return and click "Mark Completed", the payment records will appear here.',
                                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Completed Rental Payment Receipts',
                                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
                                  ),
                                  const SizedBox(height: 8),
                                  ...completedBookings.map((b) {
                                    final dateStr = DateFormat('dd MMM yyyy').format(b.bookingDate);
                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                      child: ListTile(
                                        leading: const Icon(Icons.check_circle, color: Color(0xFF2E7D32)),
                                        title: Text(b.equipmentName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        subtitle: Text(
                                          'Farmer: ${b.farmerName} • $dateStr\n${b.needDriver ? "Driver Provided (+₹${b.driverCharge.toStringAsFixed(0)})" : "Self-Operated"}',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                        trailing: Text(
                                          '₹${b.totalAmount.toStringAsFixed(0)}',
                                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF1B5E20)),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ],
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),

                    // Instant Free WhatsApp Booking Alerts Setup Card
                    const Text(
                      'Instant WhatsApp Booking Alerts (Free)',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1B5E20)),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      elevation: 1.5,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: const Color(0xFF25D366).withValues(alpha: 0.45)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.chat_bubble_rounded, color: Color(0xFF25D366), size: 18),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Receive booking details automatically on WhatsApp when a farmer books (no popups or sites opened)',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: _bridgeConnected ? const Color(0xFFE8F5E9) : const Color(0xFFF1F8E9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _bridgeConnected ? const Color(0xFF81C784) : const Color(0xFFC5E1A5),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        _bridgeConnected ? Icons.check_circle : Icons.qr_code_2_rounded,
                                        size: 16,
                                        color: const Color(0xFF1B5E20),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          _bridgeConnected
                                              ? 'Instant Local WhatsApp Bridge: CONNECTED (+$_bridgeConnectedPhone)'
                                              : (_bridgeRunning
                                                  ? 'Bridge Running — Scan QR at http://localhost:3005'
                                                  : 'Recommended: Local WhatsApp Bridge (100% Free & Instant)'),
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF1B5E20)),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Run whatsapp_bridge/Start WhatsApp Bridge.bat, open http://localhost:3005, and scan the QR once with WhatsApp -> Linked Devices.',
                                    style: TextStyle(fontSize: 11, color: Colors.black87, height: 1.35),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          launchUrl(Uri.parse('http://localhost:3005'), webOnlyWindowName: '_blank');
                                        },
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFF1B5E20),
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          minimumSize: Size.zero,
                                        ),
                                        icon: const Icon(Icons.qr_code, size: 14),
                                        label: const Text('Open QR Page', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton.icon(
                                        onPressed: _savingWaKey ? null : _sendBridgeTestAlert,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF25D366),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          minimumSize: Size.zero,
                                        ),
                                        icon: const Icon(Icons.send_rounded, size: 13),
                                        label: Text(
                                          'Test +91 $ownerPhone',
                                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Optional Backup: CallMeBot API Key (if CallMeBot bot replies)',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.black54),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _waKeyController,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                    decoration: InputDecoration(
                                      isDense: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      hintText: 'Enter CallMeBot API Key (optional)',
                                      hintStyle: const TextStyle(fontSize: 12),
                                      filled: true,
                                      fillColor: Colors.grey[50],
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 40,
                                  child: ElevatedButton(
                                    onPressed: _savingWaKey ? null : _saveAndTestWhatsAppKey,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF1B5E20),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    child: _savingWaKey
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                          )
                                        : const Text('Save & Test', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Service Area & Fleet Specifications
                    const Text(
                      'Equipment Fleet Details',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1B5E20)),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _buildInfoRow(
                              Icons.place,
                              'Operational Base',
                              (owner?.location != null && owner!.location.trim().isNotEmpty)
                                  ? '${owner.location} (Within 10 km)'
                                  : 'Local Service Area (Within 10 km)',
                            ),
                            const Divider(height: 18),
                            _buildInfoRow(Icons.airline_seat_recline_normal, 'Drivers / Operators', 'Available on request (+₹400/day)'),
                            const Divider(height: 18),
                            _buildInfoRow(Icons.payments_outlined, 'Payment Term', 'Pay cash before taking machinery'),
                            const Divider(height: 18),
                            _buildInfoRow(Icons.build_circle, 'Maintenance Check', 'All machinery serviced monthly'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Logout Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: _handleLogout,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red[700],
                          side: BorderSide(color: Colors.red[300]!),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.logout, size: 18),
                        label: Text(LanguageService.tr('logout'), style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Footer
                    Center(
                      child: Column(
                        children: [
                          Text(
                            'AgriRental v1.0.0',
                            style: TextStyle(fontSize: 11, color: Colors.grey[500], fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Agricultural Equipment Management & Rental System',
                            style: TextStyle(fontSize: 10, color: Colors.grey[400]),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF2E7D32)),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(fontSize: 13, color: Colors.grey[600])),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
        ),
      ],
    );
  }
}
