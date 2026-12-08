class AppText {
  static String lang = 'en';

  static final Map<String, Map<String, String>> _t = {
    'en': {
      'selectLanguage': 'Select Language',
      'continue': 'Continue',
      'permissions': 'Permissions Required',
      'mobile': 'Enter mobile number',
      'otp': 'Enter OTP',
      'gender': 'Select Gender',
      'dob': 'Date of Birth',
      'age18': 'I confirm I am 18+',
      'dashboard': 'Hello 24',
      'wallet': 'Wallet',
      'callHistory': 'Call History',
      'online': 'Online',
      'offline': 'Offline',
      'callNow': 'Call Now',
      'mute': 'Mute',
      'speaker': 'Speaker',
      'disconnect': 'Disconnect',
      'swipeNext': 'Swipe Next',
      'rateCall': 'Rate your call',
      'submit': 'Submit'
    },
    'hi': {
      'selectLanguage': 'भाषा चुनें',
      'continue': 'आगे बढ़ें',
      'permissions': 'अनुमति जरूरी है',
      'mobile': 'मोबाइल नंबर डालें',
      'otp': 'OTP डालें',
      'gender': 'Gender चुनें',
      'dob': 'जन्म तिथि',
      'age18': 'मैं 18+ हूँ',
      'dashboard': 'Hello 24',
      'wallet': 'वॉलेट',
      'callHistory': 'कॉल हिस्ट्री',
      'online': 'ऑनलाइन',
      'offline': 'ऑफलाइन',
      'callNow': 'कॉल करें',
      'mute': 'म्यूट',
      'speaker': 'स्पीकर',
      'disconnect': 'कॉल काटें',
      'swipeNext': 'अगला देखें',
      'rateCall': 'कॉल को रेट करें',
      'submit': 'सबमिट'
    }
  };

  static String get(String key) => _t[lang]?[key] ?? _t['en']![key] ?? key;
}
