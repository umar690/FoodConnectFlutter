/// Urdu translations, part 4: English text (exactly as written in the code) -> Urdu.
/// Covers lib/utils, lib/repositories and lib/models (messages, opening hours, relative times).
const Map<String, String> urPart4 = {
  // ---- Opening hours (utils/opening_hours.dart) ----
  'Open now': 'ابھی کھلا ہے',
  'Closes in {min} min': '{min} منٹ میں بند ہوگا',
  'Opens in {min} min': '{min} منٹ میں کھلے گا',
  'Closed · opens {time}': 'بند · {time} کھلے گا',
  'Open 24 hours': '24 گھنٹے کھلا ہے',

  // ---- Contact: WhatsApp messages and toasts (utils/contact.dart) ----
  'Assalam-o-Alaikum, I found your restaurant on City Food Cart. '
          'I would like to inquire about your menu. Please share availability and delivery details.':
      'السلام علیکم، مجھے آپ کا ریسٹورنٹ City Food Cart پر ملا۔ مجھے آپ کے مینو کے بارے میں معلومات چاہییں۔ '
          'براہِ کرم دستیابی اور ڈیلیوری کی تفصیل بتا دیں۔',
  'Assalam-o-Alaikum, I found your restaurant on City Food Cart. I would like to inquire about '
          '{item}. Please share availability and delivery details.':
      'السلام علیکم، مجھے آپ کا ریسٹورنٹ City Food Cart پر ملا۔ مجھے {item} کے بارے میں معلومات چاہییں۔ '
          'براہِ کرم دستیابی اور ڈیلیوری کی تفصیل بتا دیں۔',
  'Assalam-o-Alaikum, I found your contact on City Food Cart. I need food delivery service in {area}. '
          'Please let me know your availability and charges.':
      'السلام علیکم، مجھے آپ کا نمبر City Food Cart سے ملا ہے۔ مجھے {area} میں کھانے کی ڈیلیوری سروس چاہیے۔ '
          'براہ کرم اپنی دستیابی اور چارجز بتا دیں۔',
  'This phone number is not valid.': 'یہ فون نمبر درست نہیں۔',
  'No phone app found on this device.': 'اس ڈیوائس پر کوئی فون ایپ نہیں ملی۔',
  'WhatsApp is not available on this device.': 'اس ڈیوائس پر WhatsApp دستیاب نہیں۔',
  'No maps app or browser found on this device.': 'اس ڈیوائس پر کوئی نقشہ ایپ یا براؤزر نہیں ملا۔',

  // ---- Sharing (utils/share_text.dart) ----
  'Found on City Food Cart': 'City Food Cart پر ملا',
  'Share {name}': '{name} شیئر کریں',
  'Share rider {name}': 'رائیڈر {name} شیئر کریں',
  'No app to share with': 'شیئر کرنے کے لیے کوئی ایپ نہیں',

  // ---- What a rider delivers (utils/rider_online.dart) ----
  '🍔 Food from a restaurant': '🍔 ریسٹورنٹ سے کھانا',
  '🛒 Items from a store or shop': '🛒 اسٹور یا دکان سے سامان',
  '💊 Medicine from a pharmacy': '💊 فارمیسی سے دوائی',
  '📦 A parcel or something else': '📦 پارسل یا کوئی اور چیز',
  'food from a restaurant': 'ریسٹورنٹ سے کھانا',
  'items from a store': 'اسٹور سے سامان',
  'medicine from a pharmacy': 'فارمیسی سے دوائی',
  'a parcel': 'ایک پارسل',
  'Assalam-o-Alaikum, I found your contact on City Food Cart. I need delivery of {what} in {area}. '
          'Please let me know your availability and charges.':
      'السلام علیکم، مجھے آپ کا نمبر City Food Cart سے ملا ہے۔ مجھے {area} میں {what} کی ڈیلیوری چاہیے۔ '
          'براہ کرم اپنی دستیابی اور چارجز بتا دیں۔',

  // ---- Rider ratings (utils/rider_ratings.dart) ----
  '1 star: Poor': '1 ستارہ: بہت برا',
  '2 stars: Not good': '2 ستارے: اچھا نہیں',
  '3 stars: OK': '3 ستارے: ٹھیک',
  '4 stars: Good': '4 ستارے: اچھا',
  '5 stars: Excellent': '5 ستارے: بہترین',
  '★ {avg} ({n} rating)': '★ {avg} ({n} ریٹنگ)',
  '★ {avg} ({n} ratings)': '★ {avg} ({n} ریٹنگز)',
  '☆ No ratings yet · tap to rate': '☆ ابھی کوئی ریٹنگ نہیں · ریٹ کرنے کے لیے ٹیپ کریں',
  'Did {name} deliver for you? Rate them': 'کیا {name} نے آپ کو ڈیلیوری دی؟ ریٹ کریں',

  // ---- Account errors (repositories/account_repository.dart) ----
  'Password must be at least 6 characters': 'پاس ورڈ کم از کم 6 حروف کا ہونا چاہیے',
  'An account with this email already exists. Tap Log in instead.':
      'اس email کا اکاؤنٹ پہلے سے موجود ہے۔ اس کے بجائے لاگ ان دبائیں۔',
  'That code isn’t right. Please check the SMS and try again.':
      'یہ کوڈ درست نہیں۔ براہ کرم SMS چیک کر کے دوبارہ کوشش کریں۔',
  'Enter a valid Pakistani number, e.g. 0300‑1234567': 'درست پاکستانی نمبر لکھیں، مثلاً 0300‑1234567',
  'Wrong email or password.': 'email یا پاس ورڈ غلط ہے۔',
  'This way of logging in isn’t switched on yet. Please use another one.':
      'لاگ ان کا یہ طریقہ ابھی آن نہیں۔ براہ کرم کوئی اور طریقہ استعمال کریں۔',
  'No internet connection. Please try again.': 'انٹرنیٹ کنکشن نہیں۔ دوبارہ کوشش کریں۔',
  'Too many tries. Please wait a few minutes and try again.':
      'بہت زیادہ کوششیں۔ چند منٹ انتظار کر کے دوبارہ کوشش کریں۔',
  'This build of the app isn’t connected to Firebase, so you can’t log in.':
      'ایپ کا یہ ورژن Firebase سے منسلک نہیں، اس لیے لاگ ان نہیں ہو سکتا۔',
  'Couldn’t save: {error}': 'محفوظ نہیں ہو سکا: {error}',
  'Sign in again to finish deleting the account': 'اکاؤنٹ ڈیلیٹ کرنا مکمل کرنے کے لیے دوبارہ لاگ ان کریں',
  'Please log in first': 'براہ کرم پہلے لاگ ان کریں',

  // ---- Administrator, registration, map, backend errors ----
  'This account isn’t an administrator.': 'یہ اکاؤنٹ ایڈمنسٹریٹر کا نہیں ہے۔',
  '{n} registered restaurant(s) are in this city': 'اس شہر میں {n} رجسٹرڈ ریسٹورنٹ موجود ہیں',
  'Photo upload failed: {error}': 'تصویر اپ لوڈ نہیں ہو سکی: {error}',
  'Already registered as a rider': 'رائیڈر کے طور پر پہلے سے رجسٹرڈ ہیں',
  'The map service is busy. Please try again in a minute.':
      'نقشہ سروس مصروف ہے۔ براہ کرم ایک منٹ بعد دوبارہ کوشش کریں۔',
  'Map service error {code}': 'نقشہ سروس میں خرابی {code}',
  'Map service unavailable': 'نقشہ سروس دستیاب نہیں',
  'No restaurants are mapped near this city yet.': 'اس شہر کے قریب ابھی نقشے پر کوئی ریسٹورنٹ نہیں ملا۔',
  'Couldn\'t find "{name}" on the map. Add its centre location and try again.':
      'نقشے پر "{name}" نہیں ملا۔ اس کا مرکزی مقام شامل کر کے دوبارہ کوشش کریں۔',
  'Firebase is not configured': 'Firebase سیٹ اپ نہیں ہے',

  // ---- Last order card (repositories/last_order.dart) ----
  'sent just now': 'ابھی بھیجا گیا',
  'sent {n} min ago': '{n} منٹ پہلے بھیجا',
  'sent at {time}': '{time} پر بھیجا گیا',
  '1 item': '1 آئٹم',
  '{n} items': '{n} آئٹمز',
  'Assalam-o-Alaikum, I sent an order on City Food Cart at {time}. '
          'Could you please confirm it and tell me the delivery time?':
      'السلام علیکم، میں نے {time} پر City Food Cart سے آرڈر بھیجا تھا۔ '
          'براہ کرم اسے کنفرم کر دیں اور ڈیلیوری کا وقت بتا دیں۔',

  // ---- WhatsApp order (repositories/order_cart.dart) ----
  'Assalam-o-Alaikum, I found your restaurant on City Food Cart. I would like to order:':
      'السلام علیکم، مجھے آپ کا ریسٹورنٹ City Food Cart پر ملا۔ مجھے یہ آرڈر کرنا ہے:',
  'Total: {total}': 'کل: {total}',
  '(estimated from the app\'s sample menu)': '(ایپ کے نمونہ مینو کے مطابق اندازاً)',
  'Delivery address / note: {note}': 'ڈیلیوری کا پتہ / نوٹ: {note}',
  'Name: {name}': 'نام: {name}',
  'Please confirm availability, final price and delivery time.':
      'براہ کرم دستیابی، حتمی قیمت اور ڈیلیوری کا وقت کنفرم کر دیں۔',

  // ---- News times (models/news_post.dart) ----
  'Just now': 'ابھی ابھی',
  '{n} min ago': '{n} منٹ پہلے',
  '1 hour ago': '1 گھنٹہ پہلے',
  '{n} hours ago': '{n} گھنٹے پہلے',
  'Yesterday': 'کل',
  '{n} days ago': '{n} دن پہلے',
  'All cities': 'تمام شہر',
  'Jan': 'جنوری',
  'Feb': 'فروری',
  'Mar': 'مارچ',
  'Apr': 'اپریل',
  'May': 'مئی',
  'Jun': 'جون',
  'Jul': 'جولائی',
  'Aug': 'اگست',
  'Sep': 'ستمبر',
  'Oct': 'اکتوبر',
  'Nov': 'نومبر',
  'Dec': 'دسمبر',

  // Rider identity as per CNIC
  'Identity (as per CNIC)': 'شناخت (شناختی کارڈ کے مطابق)',
  'Kept private: only the City Food Cart team sees this, to verify you. It is never shown to customers.':
      'یہ معلومات خفیہ رہیں گی: صرف City Food Cart ٹیم آپ کی تصدیق کے لیے دیکھے گی۔ گاہکوں کو کبھی نہیں دکھائی جائیں گی۔',
  'Father’s name': 'والد کا نام',
  'CNIC number': 'شناختی کارڈ نمبر',
  'Complete address (as per CNIC)': 'مکمل پتہ (شناختی کارڈ کے مطابق)',
  'House no., street, area, city: exactly as written on your CNIC':
      'مکان نمبر، گلی، علاقہ، شہر: بالکل ویسا جیسا شناختی کارڈ پر لکھا ہے',
  'Enter your father’s name (at least 3 letters)': 'والد کا نام لکھیں (کم از کم 3 حروف)',
  'Enter your 13-digit CNIC number, e.g. 12345-1234567-1': '13 ہندسوں کا شناختی کارڈ نمبر لکھیں، مثلاً 12345-1234567-1',
  'Enter your complete address as written on your CNIC': 'شناختی کارڈ پر لکھا ہوا مکمل پتہ درج کریں',
  'View CNIC details': 'شناختی کارڈ کی تفصیلات دیکھیں',
  'No CNIC details: this rider registered before they were asked for. Ask them on WhatsApp before verifying.':
      'شناختی کارڈ کی تفصیلات نہیں: اس رائیڈر نے یہ سوال شامل ہونے سے پہلے رجسٹریشن کی تھی۔ تصدیق سے پہلے واٹس ایپ پر پوچھ لیں۔',
  'Name: {name}\nFather’s name: {father}\nCNIC: {cnic}\n\nAddress (as per CNIC):\n{address}':
      'نام: {name}\nوالد کا نام: {father}\nشناختی کارڈ: {cnic}\n\nپتہ (شناختی کارڈ کے مطابق):\n{address}',

  // ---- Rider safety: tips, reports, trust details, reviews, pickup code, ID photos ----
  'Stay safe with riders': 'رائیڈرز کے ساتھ محفوظ رہیں',
  '• Pay only when your food or parcel arrives (cash on delivery).\n'
          '• Never send JazzCash, Easypaisa or bank money in advance.\n'
          '• Check that the rider’s name, photo and bike number match the app.\n'
          '• Give the restaurant’s pickup code only to the rider you chose.\n'
          '• Something wrong? Tap the flag on the rider’s card to report them.\n\n'
          'City Food Cart lists independent riders checked by our team. We don’t employ riders or take any payments.':
      '• پیسے صرف کھانا یا پارسل ملنے پر دیں (کیش آن ڈیلیوری)۔\n'
          '• جاز کیش، ایزی پیسہ یا بینک سے کبھی پیشگی رقم نہ بھیجیں۔\n'
          '• دیکھ لیں کہ رائیڈر کا نام، تصویر اور بائیک نمبر ایپ سے ملتا ہے۔\n'
          '• ریسٹورنٹ کا پک اپ کوڈ صرف اپنے منتخب رائیڈر کو بتائیں۔\n'
          '• کوئی مسئلہ ہو؟ رائیڈر کے کارڈ پر جھنڈے کا نشان دبا کر رپورٹ کریں۔\n\n'
          'City Food Cart ہماری ٹیم کے جانچے ہوئے آزاد رائیڈرز دکھاتا ہے۔ ہم رائیڈرز کو ملازم نہیں رکھتے اور کوئی ادائیگی نہیں لیتے۔',
  'I understand': 'میں سمجھ گیا',
  'Safety tips': 'حفاظتی ہدایات',
  'Report rider': 'رائیڈر کی رپورٹ کریں',
  'Report {name}': '{name} کی رپورٹ کریں',
  'Asked for money in advance': 'پیشگی رقم مانگی',
  'Took the order but didn’t deliver': 'آرڈر لیا مگر ڈیلیور نہیں کیا',
  'Fake profile or a different person came': 'جعلی پروفائل یا کوئی اور شخص آیا',
  'Charged more than agreed': 'طے شدہ سے زیادہ پیسے لیے',
  'Rude or unsafe behaviour': 'بدتمیزی یا غیر محفوظ رویہ',
  'Something else': 'کچھ اور',
  'What happened? (optional)': 'کیا ہوا؟ (اختیاری)',
  'Send report': 'رپورٹ بھیجیں',
  'Choose what happened': 'بتائیں کیا ہوا',
  'Thank you. Our team will check this rider.': 'شکریہ۔ ہماری ٹیم اس رائیڈر کو چیک کرے گی۔',
  'You’ve already reported this rider. Our team is checking.':
      'آپ اس رائیڈر کی پہلے ہی رپورٹ کر چکے ہیں۔ ہماری ٹیم چیک کر رہی ہے۔',
  'You can’t report your own profile.': 'آپ اپنی پروفائل کی رپورٹ نہیں کر سکتے۔',
  'Bike number plate': 'بائیک کی نمبر پلیٹ',
  'As on your bike, e.g. LEB-1234. Customers see it to check it’s you.':
      'جیسا آپ کی بائیک پر لکھا ہے، مثلاً LEB-1234۔ گاہک اسے دیکھ کر آپ کی پہچان کرتے ہیں۔',
  'Enter your bike’s number plate, e.g. LEB-1234': 'بائیک کی نمبر پلیٹ لکھیں، مثلاً LEB-1234',
  '✔ Verified by City Food Cart since {date}': '✔ {date} سے City Food Cart سے تصدیق شدہ',
  '✔ Verified by City Food Cart': '✔ City Food Cart سے تصدیق شدہ',
  '🪪 ID checked': '🪪 شناخت چیک شدہ',
  'Reviews of {name}': '{name} کے بارے میں رائے',
  'No written reviews yet.': 'ابھی کوئی تحریری رائے نہیں۔',
  'Write a short review (optional)': 'مختصر رائے لکھیں (اختیاری)',
  'Pickup code: {code} · tell it only to your rider': 'پک اپ کوڈ: {code} · صرف اپنے رائیڈر کو بتائیں',
  'Pickup code: {code} (please give the food only to the rider who tells you this code)':
      'پک اپ کوڈ: {code} (براہِ کرم کھانا صرف اسی رائیڈر کو دیں جو یہ کوڈ بتائے)',
  '\n\nMy order from {restaurant}: pickup code {code} '
          '(the restaurant gives the food only to the rider who tells this code).':
      '\n\n{restaurant} سے میرا آرڈر: پک اپ کوڈ {code} (ریسٹورنٹ کھانا صرف اسی رائیڈر کو دے گا جو یہ کوڈ بتائے)۔',
  'the restaurant': 'ریسٹورنٹ',
  'View reports ({n})': 'رپورٹس دیکھیں ({n})',
  'Reports about {name}': '{name} کے بارے میں رپورٹس',
  'No reports about this rider.': 'اس رائیڈر کے بارے میں کوئی رپورٹ نہیں۔',
  'Clear reports': 'رپورٹس صاف کریں',
  'Reported {n}×': '{n} بار رپورٹ ہوا',
  'Mark ID checked': 'شناخت چیک شدہ لگائیں',
  'Remove ID checked': 'شناخت چیک شدہ ہٹائیں',
  'CNIC front': 'شناختی کارڈ سامنے',
  'CNIC back': 'شناختی کارڈ پیچھے',
  'Selfie': 'سیلفی',
  'Speed up verification (optional)': 'جلد تصدیق کروائیں (اختیاری)',
  'Add clear photos of your CNIC (front and back) and a selfie. Only our team sees them, and they '
          'get you the 🪪 ID checked badge.':
      'اپنے شناختی کارڈ (سامنے اور پیچھے) کی صاف تصاویر اور ایک سیلفی شامل کریں۔ انہیں صرف ہماری ٹیم دیکھے گی، '
          'اور آپ کو 🪪 شناخت چیک شدہ کا نشان ملے گا۔',
  'Your ID photos couldn’t be uploaded, so your registration was sent without them. '
          'Our team may ask for them on WhatsApp.':
      'آپ کی شناختی تصاویر اپ لوڈ نہیں ہو سکیں، اس لیے رجسٹریشن ان کے بغیر بھیج دی گئی۔ ہماری ٹیم واٹس ایپ پر مانگ سکتی ہے۔',
};
