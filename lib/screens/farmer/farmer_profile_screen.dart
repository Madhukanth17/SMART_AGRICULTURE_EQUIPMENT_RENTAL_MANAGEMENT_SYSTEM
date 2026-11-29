import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/auth_service.dart';
import '../../services/language_service.dart';
import '../auth/login_screen.dart';

class FarmerProfileScreen extends StatefulWidget {
  const FarmerProfileScreen({super.key});

  @override
  State<FarmerProfileScreen> createState() => _FarmerProfileScreenState();
}

class _FarmerProfileScreenState extends State<FarmerProfileScreen> {
  final _authService = AuthService();
  final _imagePicker = ImagePicker();

  int _selectedRadius = 10;
  bool _smsAlertsEnabled = true;

  void _handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(LanguageService.tr('logout'), style: const TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to log out of AgriRental?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(LanguageService.tr('cancel')),
          ),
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

  // Adaptive Photo Picker: File Manager on Laptop/Web, Gallery/Camera on Mobile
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
                  // Laptop / Web: File Manager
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
                  // Mobile (Android / iOS): Gallery & Camera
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
                        location: AuthService.currentUser?.location ?? 'Katpadi, Vellore',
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
          location: AuthService.currentUser?.location ?? 'Katpadi, Vellore',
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

  Widget _buildAvatarWidget(String photoUrl, {double size = 76}) {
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
          errorBuilder: (_, __, ___) => Icon(Icons.person, color: Colors.white, size: size * 0.55),
        );
      }
    }
    return Icon(Icons.person, color: Colors.white, size: size * 0.55);
  }

  void _showEditProfileDialog() {
    final user = AuthService.currentUser;
    final rawInitialName = user?.fullName.trim() ?? '';
    final initialName = (rawInitialName.isNotEmpty && rawInitialName.toLowerCase() != 'kanth')
        ? rawInitialName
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
                  // Photo preview & Change photo affordance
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

                  // Full Name Field
                  Text(
                    LanguageService.tr('full_name'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      hintText: 'Enter your full name',
                      filled: true,
                      fillColor: const Color(0xFFF9FBF8),
                      prefixIcon: const Icon(Icons.person_outline, color: Color(0xFF1B5E20)),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Location Field
                  Text(
                    LanguageService.tr('location'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: locationCtrl,
                    decoration: InputDecoration(
                      hintText: 'e.g. Katpadi, Vellore',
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
                    content: Text('✅ Profile updated successfully!'),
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
        final user = AuthService.currentUser;
        final rawName = user?.fullName.trim() ?? '';
        final farmerName = (rawName.isNotEmpty && rawName.toLowerCase() != 'kanth')
            ? rawName
            : 'MADHUKANTH';
        final farmerPhone = user?.phone ?? '8610647099';
        final userLocation = (user?.location != null && user!.location.trim().isNotEmpty)
            ? user.location
            : 'Not set';
        final photoUrl = user?.profileImageUrl ?? '';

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
                    // User Profile Header Card with Photo and Direct Edit Affordances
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
                          // Avatar (tap to choose photo from File Manager on laptop, Gallery/Camera on mobile)
                          InkWell(
                            onTap: _showPhotoPickerActionSheet,
                            borderRadius: BorderRadius.circular(40),
                            child: Stack(
                              children: [
                                Container(
                                  width: 76,
                                  height: 76,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: const Color(0xFFF9A825), width: 2.5),
                                  ),
                                  child: ClipOval(
                                    child: _buildAvatarWidget(photoUrl, size: 76),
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
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        farmerName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 19,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF9A825),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        LanguageService.tr('user'),
                                        style: const TextStyle(
                                          color: Color(0xFF1B5E20),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '+91 $farmerPhone',
                                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    // Edit Profile Button
                                    InkWell(
                                      onTap: _showEditProfileDialog,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                                    // Change Photo Button
                                    InkWell(
                                      onTap: _showPhotoPickerActionSheet,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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

                    // Account & Profile Details
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          LanguageService.tr('profile_details'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1B5E20)),
                        ),
                        TextButton.icon(
                          onPressed: _showEditProfileDialog,
                          icon: const Icon(Icons.edit, size: 15, color: Color(0xFF1B5E20)),
                          label: Text(
                            LanguageService.tr('edit_profile'),
                            style: const TextStyle(color: Color(0xFF1B5E20), fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Card(
                      elevation: 1.5,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: InkWell(
                        onTap: _showEditProfileDialog,
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              _buildInfoRow(Icons.person_outline, LanguageService.tr('full_name'), farmerName),
                              const Divider(height: 18),
                              _buildInfoRow(Icons.phone_outlined, LanguageService.tr('mobile_number'), '+91 $farmerPhone'),
                              const Divider(height: 18),
                              _buildInfoRow(Icons.badge_outlined, LanguageService.tr('account_role'), LanguageService.tr('farmer_renter')),
                              const Divider(height: 18),
                              _buildInfoRow(Icons.place_outlined, LanguageService.tr('location'), userLocation),
                              const Divider(height: 18),
                              _buildInfoRow(Icons.payments_outlined, LanguageService.tr('payment_method'), LanguageService.tr('pay_cash_before')),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // App Settings & Preferences
                    Text(
                      LanguageService.tr('app_preferences'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF1B5E20)),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      elevation: 1.5,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            // Interactive Language Selector with Instant State Update
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.translate, size: 20, color: Color(0xFF1B5E20)),
                                    const SizedBox(width: 10),
                                    Text(
                                      LanguageService.tr('language'),
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[100],
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.grey[300]!),
                                  ),
                                  child: DropdownButton<String>(
                                    value: lang,
                                    underline: const SizedBox(),
                                    items: LanguageService.supportedLanguages.map((l) {
                                      String nativeLabel = l;
                                      if (l == 'Tamil') nativeLabel = 'தமிழ் (Tamil)';
                                      if (l == 'Hindi') nativeLabel = 'हिन्दी (Hindi)';
                                      if (l == 'Telugu') nativeLabel = 'తెలుగు (Telugu)';
                                      if (l == 'Kannada') nativeLabel = 'ಕನ್ನಡ (Kannada)';
                                      return DropdownMenuItem(
                                        value: l,
                                        child: Text(
                                          nativeLabel,
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (newLang) {
                                      if (newLang != null) {
                                        LanguageService.setLanguage(newLang);
                                        setState(() {});
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Language changed to $newLang'),
                                            backgroundColor: const Color(0xFF1B5E20),
                                            duration: const Duration(seconds: 1),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 18),

                            // Radius Selector
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.radar, size: 20, color: Color(0xFF1B5E20)),
                                    const SizedBox(width: 10),
                                    Text(
                                      LanguageService.tr('search_radius'),
                                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                    ),
                                  ],
                                ),
                                DropdownButton<int>(
                                  value: _selectedRadius,
                                  underline: const SizedBox(),
                                  items: const [
                                    DropdownMenuItem(value: 5, child: Text('5 km', style: TextStyle(fontSize: 13))),
                                    DropdownMenuItem(value: 10, child: Text('10 km', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold))),
                                    DropdownMenuItem(value: 20, child: Text('20 km', style: TextStyle(fontSize: 13))),
                                    DropdownMenuItem(value: 50, child: Text('50 km', style: TextStyle(fontSize: 13))),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) setState(() => _selectedRadius = val);
                                  },
                                ),
                              ],
                            ),
                            const Divider(height: 18),

                            // SMS Alert Toggle
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        LanguageService.tr('sms_receipts'),
                                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                      ),
                                      Text(
                                        LanguageService.tr('sms_receipts_desc'),
                                        style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: _smsAlertsEnabled,
                                  activeColor: const Color(0xFF1B5E20),
                                  onChanged: (val) => setState(() => _smsAlertsEnabled = val),
                                ),
                              ],
                            ),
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

                    // App Footer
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
