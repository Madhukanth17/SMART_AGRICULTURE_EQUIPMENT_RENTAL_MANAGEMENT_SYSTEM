import 'package:flutter/foundation.dart';

class LanguageService {
  static final LanguageService _instance = LanguageService._internal();
  factory LanguageService() => _instance;
  LanguageService._internal();

  static final ValueNotifier<String> currentLanguage = ValueNotifier<String>('English');

  static const List<String> supportedLanguages = [
    'English',
    'Tamil',
    'Hindi',
    'Telugu',
    'Kannada',
  ];

  static void setLanguage(String lang) {
    if (supportedLanguages.contains(lang)) {
      currentLanguage.value = lang;
    }
  }

  static final Map<String, Map<String, String>> _localizedStrings = {
    'home': {
      'English': 'Home',
      'Tamil': 'Home (முகப்பு)',
      'Hindi': 'Home (होम)',
      'Telugu': 'Home (హోమ్)',
      'Kannada': 'Home (ಮುಖಪುಟ)',
    },
    'rentals': {
      'English': 'Rentals',
      'Tamil': 'வாடகை இயந்திரங்கள்',
      'Hindi': 'किराए की मशीनें',
      'Telugu': 'అద్దె యంత్రాలు',
      'Kannada': 'ಬಾಡಿಗೆ ಯಂತ್ರಗಳು',
    },
    'ai_advisor': {
      'English': 'AI Advisor',
      'Tamil': 'AI ஆலோசகர்',
      'Hindi': 'AI सलाहकार',
      'Telugu': 'AI సలహాదారు',
      'Kannada': 'AI ಸಲಹೆಗಾರ',
    },
    'my_bookings': {
      'English': 'My Bookings',
      'Tamil': 'முன்பதிவுகள்',
      'Hindi': 'मेरी बुकिंग',
      'Telugu': 'నా బుకింగ్‌లు',
      'Kannada': 'ನನ್ನ ಬುಕಿಂಗ್‌ಗಳು',
    },
    'profile': {
      'English': 'Profile',
      'Tamil': 'Profile (சுயவிவரம்)',
      'Hindi': 'Profile (प्रोफ़ाइल)',
      'Telugu': 'Profile (ప్రొఫైల్)',
      'Kannada': 'Profile (ಪ್ರೊಫೈಲ್)',
    },
    'pay_cash_before': {
      'English': 'Pay cash before taking machinery',
      'Tamil': 'இயந்திரத்தை எடுப்பதற்கு முன் பணத்தை செலுத்தவும்',
      'Hindi': 'मशीन लेने से पहले नकद भुगतान करें',
      'Telugu': 'యంత్రం తీసుకునే ముందు నగదు చెల్లించండి',
      'Kannada': 'ಯಂತ್ರವನ್ನು ತೆಗೆದುಕೊಳ್ಳುವ ಮೊದಲು ಹಣ ಪಾವತಿಸಿ',
    },
    'search_hint': {
      'English': 'Search tractors, rotavators, harvesters...',
      'Tamil': 'டிராக்டர், ரோட்டாவேட்டர் தேடுங்கள்...',
      'Hindi': 'ट्रैक्टर, रोटावेटर, हार्वेस्टर खोजें...',
      'Telugu': 'ట్రాక్టర్లు, రోటవేటర్లను శోధించండి...',
      'Kannada': 'ಟ್ರಾಕ್ಟರ್, ರೋಟಾವೇಟರ್ ಹುಡುಕಿ...',
    },
    'available_machinery': {
      'English': 'Available Farm Machinery',
      'Tamil': 'கிடைக்கும் விவசாய இயந்திரங்கள்',
      'Hindi': 'उपलब्ध कृषि मशीनरी',
      'Telugu': 'అందుబాటులో ఉన్న వ్యవసాయ యంత్రాలు',
      'Kannada': 'ಲಭ್ಯವಿರುವ ಕೃಷಿ ಯಂತ್ರೋಪಕರಣಗಳು',
    },
    'within_10km': {
      'English': 'Within 10 km',
      'Tamil': '10 கி.மீக்குள்',
      'Hindi': '10 किमी के भीतर',
      'Telugu': '10 కి.మీ పరిధిలో',
      'Kannada': '10 ಕಿ.ಮೀ ವ್ಯಾಪ್ತಿಯಲ್ಲಿ',
    },
    'units': {
      'English': 'Units',
      'Tamil': 'இயந்திரங்கள்',
      'Hindi': 'इकाइयाँ',
      'Telugu': 'యూనిట్లు',
      'Kannada': 'ಘಟಕಗಳು',
    },
    'color_live': {
      'English': 'Color: Live',
      'Tamil': 'நிறம்: தயார்',
      'Hindi': 'रंग: तैयार',
      'Telugu': 'రంగు: సిద్ధం',
      'Kannada': 'ಬಣ್ಣ: ಸಿದ್ಧ',
    },
    'bw_standby': {
      'English': 'B&W: Standby',
      'Tamil': 'கருப்பு/வெள்ளை: ஆஃப்லைன்',
      'Hindi': 'अश्वेत: स्टैंडबाय',
      'Telugu': 'నలుపు/తెలుపు: స్టాండ్‌బై',
      'Kannada': 'ಕಪ್ಪು/ಬಿಳಿ: ಸ್ಟ್ಯಾಂಡ್‌ಬೈ',
    },
    'profile_details': {
      'English': 'Profile Details',
      'Tamil': 'சுயவிவர விவரங்கள்',
      'Hindi': 'प्रोफ़ाइल विवरण',
      'Telugu': 'ప్రొఫైల్ వివరాలు',
      'Kannada': 'ಪ್ರೊಫೈಲ್ ವಿವರಗಳು',
    },
    'full_name': {
      'English': 'Full Name',
      'Tamil': 'முழு பெயர்',
      'Hindi': 'पूरा नाम',
      'Telugu': 'పూర్తి పేరు',
      'Kannada': 'ಪೂರ್ಣ ಹೆಸರು',
    },
    'mobile_number': {
      'English': 'Mobile Number',
      'Tamil': 'கைபேசி எண்',
      'Hindi': 'मोबाइल नंबर',
      'Telugu': 'మొబైల్ సంఖ్య',
      'Kannada': 'ಮೊಬೈಲ್ ಸಂಖ್ಯೆ',
    },
    'account_role': {
      'English': 'Account Role',
      'Tamil': 'கணக்கு பங்கு',
      'Hindi': 'खाता भूमिका',
      'Telugu': 'ఖాతా పాత్ర',
      'Kannada': 'ಖಾತೆ ಪಾತ್ರ',
    },
    'farmer_renter': {
      'English': 'Farmer / Equipment Renter',
      'Tamil': 'விவசாயி / வாடகை எடுப்பவர்',
      'Hindi': 'किसान / उपकरण किराएदार',
      'Telugu': 'రైతు / పరికరాల అద్దెదారు',
      'Kannada': 'ರೈತ / ಉಪಕರಣ ಬಾಡಿಗೆದಾರ',
    },
    'location': {
      'English': 'Location',
      'Tamil': 'இருப்பிடம்',
      'Hindi': 'स्थान',
      'Telugu': 'స్థానం',
      'Kannada': 'ಸ್ಥಳ',
    },
    'payment_method': {
      'English': 'Payment Method',
      'Tamil': 'பணம் செலுத்தும் முறை',
      'Hindi': 'भुगतान विधि',
      'Telugu': 'చెల్లింపు పద్ధతి',
      'Kannada': 'ಪಾವತಿ ವಿಧಾನ',
    },
    'app_preferences': {
      'English': 'App Preferences',
      'Tamil': 'பயன்பாட்டு அமைப்புகள்',
      'Hindi': 'ऐप प्राथमिकताएं',
      'Telugu': 'యాప్ ప్రాధాన్యతలు',
      'Kannada': 'ಅಪ್ಲಿಕೇಶನ್ ಆದ್ಯತೆಗಳು',
    },
    'language': {
      'English': 'Language',
      'Tamil': 'மொழி',
      'Hindi': 'भाषा',
      'Telugu': 'భాష',
      'Kannada': 'ಭಾಷೆ',
    },
    'search_radius': {
      'English': 'Machinery Search Radius',
      'Tamil': 'தேடல் ஆரம்',
      'Hindi': 'खोज दायरा',
      'Telugu': 'శోధన పరిధి',
      'Kannada': 'ಹುಡುಕಾಟದ ತ್ರಿಜ್ಯ',
    },
    'sms_receipts': {
      'English': 'SMS Booking Receipts',
      'Tamil': 'SMS ரசீதுகள்',
      'Hindi': 'एसएमएस रसीदें',
      'Telugu': 'SMS రసీదులు',
      'Kannada': 'SMS ರಸೀದಿಗಳು',
    },
    'sms_receipts_desc': {
      'English': 'Receive text messages when booking equipment',
      'Tamil': 'உபகரணங்களை முன்பதிவு செய்யும் போது SMS அறிவிப்புகளைப் பெறுங்கள்',
      'Hindi': 'उपकरण बुक करते समय एसएमएस सूचनाएं प्राप्त करें',
      'Telugu': 'పరికరాలను బుక్ చేసేటప్పుడు SMS నోటిఫికేషన్‌లను పొందండి',
      'Kannada': 'ಉಪಕರಣಗಳನ್ನು ಬುಕ್ ಮಾಡುವಾಗ SMS ಅಧಿಸೂಚನೆಗಳನ್ನು ಪಡೆಯಿರಿ',
    },
    'logout': {
      'English': 'Logout',
      'Tamil': 'வெளியேறு (Logout)',
      'Hindi': 'लॉग आउट (Logout)',
      'Telugu': 'లాగ్ అవుట్ (Logout)',
      'Kannada': 'ಲಾಗ್ ಔಟ್ (Logout)',
    },
    'edit_profile': {
      'English': 'Edit Profile',
      'Tamil': 'சுயவிவரத்தைத் திருத்து',
      'Hindi': 'प्रोफ़ाइल संपादित करें',
      'Telugu': 'ప్రొఫైల్ ఎడిట్ చేయండి',
      'Kannada': 'ಪ್ರೊಫೈಲ್ ಸಂಪಾದಿಸಿ',
    },
    'save_changes': {
      'English': 'Save Changes',
      'Tamil': 'சேமிக்கவும்',
      'Hindi': 'सहेजें',
      'Telugu': 'సేవ్ చేయండి',
      'Kannada': 'ಉಳಿಸಿ',
    },
    'change_photo': {
      'English': 'Change Photo',
      'Tamil': 'புகைப்படம் மாற்றவும்',
      'Hindi': 'फोटो बदलें',
      'Telugu': 'ఫోటో మార్చండి',
      'Kannada': 'ಫೋಟೋ ಬದಲಾಯಿಸಿ',
    },
    'profile_photo': {
      'English': 'Profile Photo',
      'Tamil': 'சுயவிவரப் புகைப்படம்',
      'Hindi': 'प्रोफ़ाइल फोटो',
      'Telugu': 'ప్రొఫైల్ ఫోటో',
      'Kannada': 'ಪ್ರೊಫೈಲ್ ಫೋಟೋ',
    },
    'choose_file_manager': {
      'English': 'Choose from File Manager',
      'Tamil': 'கோப்பு மேலாளரிலிருந்து தேர்வு செய்க',
      'Hindi': 'फ़ाइल मैनेजर से चुनें',
      'Telugu': 'ఫైల్ మేనేజర్ నుండి ఎంచుకోండి',
      'Kannada': 'ಫೈಲ್ ಮ್ಯಾನೇಜರ್‌ನಿಂದ ಆಯ್ಕೆಮಾಡಿ',
    },
    'choose_gallery': {
      'English': 'Choose from Gallery',
      'Tamil': 'கேலரியில் இருந்து தேர்வு செய்க',
      'Hindi': 'गैलरी से चुनें',
      'Telugu': 'గ్యాలరీ నుండి ఎంచుకోండి',
      'Kannada': 'ಗ್ಯಾಲರಿಯಿಂದ ಆಯ್ಕೆಮಾಡಿ',
    },
    'take_camera': {
      'English': 'Take Photo with Camera',
      'Tamil': 'கேமராவில் படம் எடுக்கவும்',
      'Hindi': 'कैमरे से फोटो लें',
      'Telugu': 'కెమెరాతో ఫోటో తీయండి',
      'Kannada': 'ಕ್ಯಾಮೆರಾದೊಂದಿಗೆ ಫೋಟೋ ತೆಗೆಯಿರಿ',
    },
    'remove_photo': {
      'English': 'Remove Photo',
      'Tamil': 'புகைப்படத்தை நீக்கு',
      'Hindi': 'फोटो हटाएं',
      'Telugu': 'ఫోటోను తొలగించండి',
      'Kannada': 'ಫೋಟೋ ತೆಗೆದುಹಾಕಿ',
    },
    'cancel': {
      'English': 'Cancel',
      'Tamil': 'ரத்து',
      'Hindi': 'रद्द करें',
      'Telugu': 'రద్దు చేయండి',
      'Kannada': 'ರದ್ದುಮಾಡಿ',
    },
    'user': {
      'English': 'USER',
      'Tamil': 'பயனர்',
      'Hindi': 'उपयोगकर्ता',
      'Telugu': 'వినియోగదారు',
      'Kannada': 'ಬಳಕೆದಾರ',
    },
    'owner_view': {
      'English': 'Owner View',
      'Tamil': 'உரிமையாளர் பக்கம்',
      'Hindi': 'मालिक दृश्य',
      'Telugu': 'యజమాని వీక్షణ',
      'Kannada': 'ಮಾಲೀಕರ ವೀಕ್ಷಣೆ',
    },
  };

  static String tr(String key) {
    final lang = currentLanguage.value;
    final dict = _localizedStrings[key];
    if (dict == null) return key;
    return dict[lang] ?? dict['English'] ?? key;
  }
}
