/// Urdu translations, part 2: English text (exactly as written in the code) -> Urdu.
/// Riders tab, rider profile / registration / dialogs, account, profile, orders and favourites.
const Map<String, String> urPart2 = {
  // ---- Shared buttons and messages ----
  'Cancel': 'منسوخ',
  'Continue': 'جاری رکھیں',
  'OK': 'OK',
  'Close': 'بند کریں',
  'Delete': 'ڈیلیٹ',
  'Save': 'محفوظ کریں',
  'Share': 'شیئر',
  'Back': 'واپس',
  'Remove': 'ہٹائیں',
  'Try again': 'دوبارہ کوشش کریں',
  'Call': 'کال کریں',
  'Saved': 'محفوظ ہو گیا',
  'Saved.': 'محفوظ ہو گیا۔',
  'Couldn’t save: {error}': 'محفوظ نہیں ہو سکا: {error}',
  'Couldn’t delete: {error}': 'ڈیلیٹ نہیں ہو سکا: {error}',
  'Couldn’t load: {error}': 'لوڈ نہیں ہو سکا: {error}',
  'Please check your internet connection and try again.': 'اپنا انٹرنیٹ کنکشن چیک کریں اور دوبارہ کوشش کریں۔',
  'This entry no longer exists.': 'یہ اندراج اب موجود نہیں۔',
  'Finding your location…': 'آپ کی لوکیشن تلاش کی جا رہی ہے…',
  'All Cities': 'تمام شہر',
  'Please fix the highlighted fields.': 'براہ کرم نمایاں خانے درست کریں۔',
  'Enter a valid Pakistani number, e.g. 0300-1234567': 'درست پاکستانی نمبر لکھیں، مثلاً 0300-1234567',
  'Enter a valid Pakistani number, e.g. 0300‑1234567': 'درست پاکستانی نمبر لکھیں، مثلاً 0300‑1234567',

  // ---- Riders tab ----
  'Find Food Delivery Riders': 'فوڈ ڈیلیوری رائیڈرز تلاش کریں',
  'Riders deliver food and also things from stores, pharmacies or parcels in your city. '
          'They have verified their profile and agreed to show their contact details. '
          'City Food Cart does not assign riders or take bookings — you contact the rider and agree on '
          'delivery directly.':
      'رائیڈرز آپ کے شہر میں کھانا، اور دکانوں یا فارمیسی سے سامان یا پارسل بھی پہنچاتے ہیں۔ انہوں نے اپنی پروفائل '
          'کی تصدیق کروائی ہے اور اپنا رابطہ نمبر دکھانے پر رضامندی دی ہے۔ City Food Cart رائیڈر مقرر نہیں کرتا اور '
          'نہ ہی بکنگ لیتا ہے — آپ خود رائیڈر سے رابطہ کر کے ڈیلیوری طے کریں۔',
  'What can riders do? ›': 'رائیڈرز کیا کر سکتے ہیں؟ ›',
  'The rider directory needs the Firebase connection. Riders appear here once they register and are verified.':
      'رائیڈر ڈائریکٹری کے لیے Firebase کنکشن ضروری ہے۔ رائیڈرز رجسٹر اور تصدیق ہونے کے بعد یہاں نظر آئیں گے۔',
  'All riders': 'تمام رائیڈرز',
  '🟢 Online today ({n})': '🟢 آج آن لائن ({n})',
  'No riders in {city} have gone online today yet. Tap All riders to call someone anyway.':
      '{city} میں آج ابھی تک کوئی رائیڈر آن لائن نہیں ہوا۔ پھر بھی کسی کو کال کرنے کے لیے تمام رائیڈرز پر ٹیپ کریں۔',
  'No verified riders listed in {city} yet.': '{city} میں ابھی کوئی تصدیق شدہ رائیڈر موجود نہیں۔',
  'Register as a rider': 'بطور رائیڈر رجسٹر ہوں',
  'My rider profile': 'میری رائیڈر پروفائل',
  'Did {name} deliver for you? Rate them': 'کیا {name} نے آپ کو ڈیلیوری دی؟ ریٹ کریں',
  'Rate this rider': 'اس رائیڈر کو ریٹ کریں',

  // ---- Rider card ----
  '🏍 Motorcycle': '🏍 موٹر سائیکل',
  '🚲 Bicycle': '🚲 سائیکل',
  'Other': 'دیگر',
  'Where do you need delivery?': 'ڈیلیوری کہاں چاہیے؟',
  'Another area…': 'کوئی اور علاقہ…',
  'Your area': 'آپ کا علاقہ',
  'e.g. Model Town': 'مثلاً ماڈل ٹاؤن',
  'Ask about delivery charges': 'ڈیلیوری چارجز پوچھیں',
  'Delivery charges: {amount}': 'ڈیلیوری چارجز: {amount}',
  'Available for deliveries': 'ڈیلیوری کے لیے دستیاب',
  'New': 'نیا',
  '☆ No ratings yet · tap to rate': '☆ ابھی کوئی ریٹنگ نہیں · ریٹ کرنے کے لیے ٹیپ کریں',
  '★ {avg} (1 rating)': '★ {avg} (1 ریٹنگ)',
  '★ {avg} ({n} ratings)': '★ {avg} ({n} ریٹنگز)',
  'Areas: {areas}': 'علاقے: {areas}',
  'Call Rider': 'رائیڈر کو کال کریں',

  // ---- Rider dialogs ----
  '● Online today': '● آج آن لائن',
  'Riders deliver more than food': 'رائیڈرز صرف کھانا ہی نہیں لاتے',
  'Local riders in your city can pick up and drop off almost anything. Ask the rider what they can do.':
      'آپ کے شہر کے مقامی رائیڈرز تقریباً کچھ بھی لا اور پہنچا سکتے ہیں۔ رائیڈر سے پوچھیں کہ وہ کیا کر سکتا ہے۔',
  'Food from any restaurant': 'کسی بھی ریسٹورنٹ سے کھانا',
  'Order from a restaurant and ask a rider to bring it to you.':
      'ریسٹورنٹ سے آرڈر کریں اور رائیڈر سے کہیں کہ آپ تک لے آئے۔',
  'Shopping from stores': 'دکانوں سے خریداری',
  'Groceries, bakery items or anything from a shop in the city.':
      'راشن، بیکری کی چیزیں یا شہر کی کسی بھی دکان سے کچھ بھی۔',
  'Medicines and parcels': 'دوائیں اور پارسل',
  'Pharmacy items, documents or a parcel from one place to another.':
      'فارمیسی کی چیزیں، کاغذات یا ایک جگہ سے دوسری جگہ پارسل۔',
  'Call or WhatsApp the rider': 'رائیڈر کو کال یا WhatsApp کریں',
  'Tell them what to pick up and where, and agree on the charges directly with the rider.':
      'انہیں بتائیں کہ کیا اور کہاں سے اٹھانا ہے، اور کرایہ رائیڈر سے خود طے کریں۔',
  'New riders join often': 'نئے رائیڈرز اکثر شامل ہوتے ہیں',
  'Riders who registered recently are marked “New”.': 'حال ہی میں رجسٹر ہونے والے رائیڈرز پر “نیا” لکھا ہوتا ہے۔',
  'Find a rider': 'رائیڈر تلاش کریں',
  'I’m a rider: register': 'میں رائیڈر ہوں: رجسٹر کریں',
  'What do you need delivered?': 'آپ کو کیا منگوانا ہے؟',
  '🍔 Food from a restaurant': '🍔 ریسٹورنٹ سے کھانا',
  '🛒 Items from a store or shop': '🛒 اسٹور یا دکان سے سامان',
  '💊 Medicine from a pharmacy': '💊 فارمیسی سے دوائی',
  '📦 A parcel or something else': '📦 پارسل یا کوئی اور چیز',
  'You can’t rate your own profile.': 'آپ اپنی پروفائل کو ریٹ نہیں کر سکتے۔',
  'Thanks for rating!': 'ریٹنگ کا شکریہ!',
  'Tap the stars': 'ستاروں پر ٹیپ کریں',
  'Your rating: {rating}': 'آپ کی ریٹنگ: {rating}',
  'Pick 1 to 5 stars first': 'پہلے 1 سے 5 ستارے منتخب کریں',
  'Rate {name}': '{name} کو ریٹ کریں',
  '1 star: Poor': '1 ستارہ: خراب',
  '2 stars: Not good': '2 ستارے: اچھا نہیں',
  '3 stars: OK': '3 ستارے: ٹھیک',
  '4 stars: Good': '4 ستارے: اچھا',
  '5 stars: Excellent': '5 ستارے: بہترین',

  // ---- My Rider Profile ----
  'My Rider Profile': 'میری رائیڈر پروفائل',
  'No customer ratings yet.': 'ابھی تک کسٹمرز کی کوئی ریٹنگ نہیں۔',
  'Your rating from customers: {rating}': 'کسٹمرز کی طرف سے آپ کی ریٹنگ: {rating}',
  'You’re online until midnight': 'آپ آدھی رات تک آن لائن ہیں',
  'You’re offline now': 'آپ اب آف لائن ہیں',
  'Waiting for approval': 'منظوری کا انتظار',
  'You’re online today': 'آپ آج آن لائن ہیں',
  'You’re offline': 'آپ آف لائن ہیں',
  'You can go online once the administrator verifies your profile.':
      'ایڈمنسٹریٹر کے آپ کی پروفائل کی تصدیق کے بعد آپ آن لائن ہو سکتے ہیں۔',
  'Customers see a green Online badge on your card and you’re listed first. It switches off by itself at midnight.':
      'کسٹمرز آپ کے کارڈ پر سبز آن لائن بیج دیکھتے ہیں اور آپ سب سے اوپر نظر آتے ہیں۔ یہ آدھی رات کو خود بند ہو جاتا ہے۔',
  'Tap Go online when you’re ready to take deliveries today, so customers know they can call you.':
      'جب آج ڈیلیوری کے لیے تیار ہوں تو آن لائن ہوں پر ٹیپ کریں، تاکہ کسٹمرز کو پتا چلے کہ وہ آپ کو کال کر سکتے ہیں۔',
  'Go offline': 'آف لائن ہوں',
  'Go online for today': 'آج کے لیے آن لائن ہوں',
  'Delete your rider profile?': 'رائیڈر پروفائل ڈیلیٹ کریں؟',
  'Your profile and photo will be permanently removed from City Food Cart. This can’t be undone.':
      'آپ کی پروفائل اور تصویر City Food Cart سے ہمیشہ کے لیے ہٹا دی جائے گی۔ یہ واپس نہیں ہو سکتا۔',
  'Your rider profile was deleted.': 'آپ کی رائیڈر پروفائل ڈیلیٹ ہو گئی۔',
  'Turned off by City Food Cart — customers can’t see you.': 'City Food Cart نے بند کر دی — کسٹمر آپ کو نہیں دیکھ سکتے۔',
  'Waiting for verification — not shown to customers yet.': 'تصدیق کا انتظار — ابھی کسٹمرز کو نظر نہیں آتی۔',
  'Verified — {status}': 'تصدیق شدہ — {status}',
  'Customers can see and contact you.': 'کسٹمر آپ کو دیکھ اور رابطہ کر سکتے ہیں۔',
  'Hidden — customers can’t see you.': 'چھپی ہوئی — کسٹمر آپ کو نہیں دیکھ سکتے۔',
  'This profile no longer exists. It may have been deleted.': 'یہ پروفائل اب موجود نہیں۔ شاید ڈیلیٹ ہو چکی ہے۔',
  'Phone: {phone}': 'فون: {phone}',
  'Show my contact details publicly': 'میری رابطہ تفصیلات سب کو دکھائیں',
  'Edit my details': 'میری تفصیلات میں ترمیم',
  'Delete my profile': 'میری پروفائل ڈیلیٹ کریں',

  // ---- Rider registration ----
  'You already have a rider profile. Each rider registers once — edit it here.':
      'آپ کی رائیڈر پروفائل پہلے سے موجود ہے۔ ہر رائیڈر ایک ہی بار رجسٹر ہوتا ہے — یہاں ترمیم کریں۔',
  'Verify again?': 'دوبارہ تصدیق؟',
  'You changed your name, phone or WhatsApp number. Customers won’t see your profile '
          'until City Food Cart verifies the new details. Save anyway?':
      'آپ نے اپنا نام، فون یا WhatsApp نمبر بدلا ہے۔ City Food Cart کی نئی تفصیلات کی تصدیق تک کسٹمر آپ کی '
          'پروفائل نہیں دیکھ سکیں گے۔ پھر بھی محفوظ کریں؟',
  'Save and verify again': 'محفوظ کریں اور دوبارہ تصدیق کروائیں',
  'Saved. Your profile is hidden until City Food Cart verifies your new details.':
      'محفوظ ہو گیا۔ City Food Cart کی نئی تفصیلات کی تصدیق تک آپ کی پروفائل چھپی رہے گی۔',
  'Your details are updated': 'آپ کی تفصیلات اپ ڈیٹ ہو گئیں',
  'Registration submitted': 'رجسٹریشن بھیج دی گئی',
  'Thank you! Your profile will appear in the rider directory after City Food Cart '
          'verifies it. You can hide or delete it any time from Account → My Rider Profile.':
      'شکریہ! City Food Cart کی تصدیق کے بعد آپ کی پروفائل رائیڈر ڈائریکٹری میں نظر آئے گی۔ آپ اسے کبھی بھی '
          'اکاؤنٹ → میری رائیڈر پروفائل سے چھپا یا ڈیلیٹ کر سکتے ہیں۔',
  'Edit rider': 'رائیڈر میں تبدیلی',
  'Rider Registration': 'رائیڈر رجسٹریشن',
  'Update your areas, hours, vehicle and charges any time. Changing your name, phone or WhatsApp '
          'number needs City Food Cart to verify you again.':
      'اپنے علاقے، اوقات، سواری اور چارجز کبھی بھی بدلیں۔ نام، فون یا WhatsApp نمبر بدلنے پر City Food Cart '
          'دوبارہ تصدیق کرے گا۔',
  'Edit the rider’s information. Their photo and their consent to show contact details stay as '
          'the rider set them.':
      'رائیڈر کی معلومات بدلیں۔ ان کی تصویر اور رابطہ تفصیلات دکھانے کی رضامندی ویسی ہی رہے گی جیسی رائیڈر نے رکھی ہے۔',
  'Your profile is checked by City Food Cart before it is shown. Customers '
          'contact you directly; the app never assigns orders to you.':
      'آپ کی پروفائل دکھانے سے پہلے City Food Cart اسے چیک کرتا ہے۔ کسٹمر آپ سے براہ راست رابطہ کرتے ہیں؛ '
          'ایپ آپ کو کبھی آرڈر نہیں دیتی۔',
  'Profile photo (optional)': 'پروفائل تصویر (اختیاری)',
  'Add photo': 'تصویر لگائیں',
  'Change photo': 'تصویر بدلیں',
  'Your details': 'آپ کی تفصیلات',
  'Full name': 'پورا نام',
  'Enter your full name': 'اپنا پورا نام لکھیں',
  'Contact number': 'رابطہ نمبر',
  'WhatsApp is on the same number': 'WhatsApp اسی نمبر پر ہے',
  'WhatsApp number': 'WhatsApp نمبر',
  'Where and when you deliver': 'آپ کہاں اور کب ڈیلیوری کرتے ہیں',
  'City': 'شہر',
  'Choose your city': 'اپنا شہر منتخب کریں',
  'Delivery areas': 'ڈیلیوری کے علاقے',
  'Separate areas with commas, e.g. Model Town, Main Bazaar': 'علاقے کوما سے الگ کریں، مثلاً ماڈل ٹاؤن، مین بازار',
  'Enter 1 to 15 areas, separated by commas': '1 سے 15 علاقے لکھیں، کوما سے الگ کر کے',
  'Vehicle type': 'سواری کی قسم',
  'Motorcycle': 'موٹر سائیکل',
  'Bicycle': 'سائیکل',
  'Choose your vehicle type': 'اپنی سواری کی قسم منتخب کریں',
  'Working hours': 'کام کے اوقات',
  'e.g. 11:00 AM – 11:00 PM, every day': 'مثلاً 11:00 AM – 11:00 PM، روزانہ',
  'Enter your working hours': 'اپنے کام کے اوقات لکھیں',
  'Delivery charges (Rs., optional)': 'ڈیلیوری چارجز (Rs.، اختیاری)',
  'Enter an amount from 0 to 5000, or leave empty': '0 سے 5000 تک رقم لکھیں، یا خالی چھوڑ دیں',
  'Consent': 'رضامندی',
  'I agree that my name, photo, phone and WhatsApp numbers, areas, hours and charges are shown '
          'publicly in City Food Cart after verification. I can hide or delete my profile at any time.':
      'میں متفق ہوں کہ تصدیق کے بعد میرا نام، تصویر، فون اور WhatsApp نمبر، علاقے، اوقات اور چارجز City Food Cart '
          'میں سب کو دکھائے جائیں۔ میں کسی بھی وقت اپنی پروفائل چھپا یا ڈیلیٹ کر سکتا ہوں۔',
  'Please agree to show your details publicly': 'براہ کرم اپنی تفصیلات دکھانے پر رضامندی دیں',
  'Saving…': 'محفوظ کیا جا رہا ہے…',
  'Submitting…': 'بھیجا جا رہا ہے…',
  'Save changes': 'تبدیلیاں محفوظ کریں',
  'Save rider': 'رائیڈر محفوظ کریں',
  'Submit for verification': 'تصدیق کے لیے بھیجیں',

  // ---- Account ----
  'Can’t log in yet': 'ابھی لاگ ان نہیں ہو سکتا',
  'This build of the app isn’t connected to Firebase, so you can’t log in.':
      'ایپ کا یہ ورژن Firebase سے منسلک نہیں، اس لیے آپ لاگ ان نہیں کر سکتے۔',
  'Enter a valid email address': 'درست email ایڈریس درج کریں',
  'Password must be at least 6 characters': 'پاس ورڈ کم از کم 6 حروف کا ہونا چاہیے',
  'Account created. Check your email to confirm it.': 'اکاؤنٹ بن گیا۔ تصدیق کے لیے اپنی email دیکھیں۔',
  'You’re logged in': 'آپ لاگ ان ہو گئے',
  'Type your email above first': 'پہلے اوپر اپنی email لکھیں',
  'If {email} has a login, a password reset link has been sent to it.':
      'اگر {email} کا لاگ ان موجود ہے تو اس پر پاس ورڈ ری سیٹ کا لنک بھیج دیا گیا ہے۔',
  'Confirmation email sent': 'تصدیقی email بھیج دی گئی',
  'Continue with phone': 'فون نمبر سے جاری رکھیں',
  'We’ll send a 6-digit code by SMS to this number.': 'ہم اس نمبر پر SMS کے ذریعے 6 ہندسوں کا کوڈ بھیجیں گے۔',
  'Send code': 'کوڈ بھیجیں',
  'Enter the code': 'کوڈ درج کریں',
  'Type the 6-digit code sent to {phone}.': '{phone} پر بھیجا گیا 6 ہندسوں کا کوڈ لکھیں۔',
  '6-digit code': '6 ہندسوں کا کوڈ',
  'Resend': 'دوبارہ بھیجیں',
  'Verify': 'تصدیق کریں',
  'That code isn’t right. Please check the SMS and try again.': 'یہ کوڈ درست نہیں۔ براہ کرم SMS چیک کر کے دوبارہ کوشش کریں۔',
  'An account with this email already exists. Tap Log in instead.':
      'اس email کا اکاؤنٹ پہلے سے موجود ہے۔ اس کے بجائے لاگ ان دبائیں۔',
  'Wrong email or password.': 'email یا پاس ورڈ غلط ہے۔',
  'This way of logging in isn’t switched on yet. Please use another one.':
      'لاگ ان کا یہ طریقہ ابھی آن نہیں۔ براہ کرم کوئی اور طریقہ استعمال کریں۔',
  'No internet connection. Please try again.': 'انٹرنیٹ کنکشن نہیں۔ دوبارہ کوشش کریں۔',
  'Too many tries. Please wait a few minutes and try again.': 'بہت زیادہ کوششیں۔ چند منٹ انتظار کر کے دوبارہ کوشش کریں۔',
  'Couldn’t load your details. Check your internet and try again.':
      'آپ کی تفصیل لوڈ نہیں ہو سکی۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔',
  'Details saved': 'تفصیل محفوظ ہو گئی',
  'Log out': 'لاگ آؤٹ',
  'Log out of your account on this phone? Your favourites and orders stay saved in your account.':
      'اس فون پر اپنے اکاؤنٹ سے لاگ آؤٹ کریں؟ آپ کی پسندیدہ چیزیں اور آرڈرز اکاؤنٹ میں محفوظ رہیں گے۔',
  'My account': 'میرا اکاؤنٹ',
  'Log in or sign up': 'لاگ ان یا سائن اپ کریں',
  'Browsing needs no account. Log in to save favourite restaurants and riders, keep your delivery '
          'address for WhatsApp orders, and see the orders you sent.':
      'دیکھنے کے لیے اکاؤنٹ ضروری نہیں۔ پسندیدہ ریسٹورنٹس اور رائیڈرز محفوظ کرنے، WhatsApp آرڈرز کے لیے ڈیلیوری '
          'ایڈریس رکھنے اور اپنے بھیجے گئے آرڈرز دیکھنے کے لیے لاگ ان کریں۔',
  'You registered a rider or restaurant on this phone. Sign up for a new account to keep managing it '
          'from here; logging in to a different account that already exists won’t include it.':
      'آپ نے اس فون پر رائیڈر یا ریسٹورنٹ رجسٹر کیا ہے۔ اسے یہیں سے چلاتے رہنے کے لیے نیا اکاؤنٹ بنائیں؛ '
          'کسی پہلے سے موجود دوسرے اکاؤنٹ میں لاگ ان کرنے سے یہ اس میں شامل نہیں ہوگا۔',
  'or use your email': 'یا اپنی email استعمال کریں',
  'Email': 'Email',
  'Log in': 'لاگ ان',
  'Sign up': 'سائن اپ',
  'Forgot password?': 'پاس ورڈ بھول گئے؟',
  'Logged in as {name}': 'بطور {name} لاگ ان',
  'Please confirm your email (we sent you a link).': 'براہ کرم اپنی email کی تصدیق کریں (ہم نے آپ کو لنک بھیجا ہے)۔',
  'My favourites': 'میری پسندیدہ',
  'Restaurants and riders you saved': 'آپ کے محفوظ کردہ ریسٹورنٹس اور رائیڈرز',
  'My orders': 'میرے آرڈرز',
  'Orders you sent on WhatsApp': 'WhatsApp پر بھیجے گئے آرڈرز',
  'Delivery details': 'ڈیلیوری کی تفصیل',
  'Filled in for you when you order on WhatsApp.': 'WhatsApp پر آرڈر کرتے وقت خود بخود بھر دی جاتی ہے۔',
  'Your name': 'آپ کا نام',
  'Phone number': 'فون نمبر',
  'Area (e.g. Model Town)': 'علاقہ (مثلاً ماڈل ٹاؤن)',
  'House / street address': 'مکان / گلی کا پتہ',
  'Save details': 'تفصیل محفوظ کریں',

  // ---- Profile tab ----
  'Delete my account': 'میرا اکاؤنٹ ڈیلیٹ کریں',
  'This permanently deletes your account: your profile, photo, delivery details, favourites, orders, '
          'ratings and reviews, and your rider profile. An order no restaurant has accepted yet is cancelled. '
          'It can\'t be undone.\n\nRestaurant listings aren\'t removed; owners can ask us to remove one.':
      'اس سے آپ کا اکاؤنٹ ہمیشہ کے لیے ڈیلیٹ ہو جائے گا: پروفائل، تصویر، ڈیلیوری کی تفصیل، پسندیدہ، آرڈرز، '
          'ریٹنگز اور ریویوز، اور آپ کا رائیڈر پروفائل۔ جو آرڈر ابھی کسی ریسٹورنٹ نے قبول نہیں کیا وہ منسوخ ہو جائے گا۔ '
          'یہ واپس نہیں ہو سکتا۔\n\nریسٹورنٹ لسٹنگز نہیں ہٹیں گی؛ مالکان ہٹانے کے لیے ہم سے کہہ سکتے ہیں۔',
  'The restaurant': 'ریسٹورنٹ',
  'Your order isn\'t finished yet': 'آپ کا آرڈر ابھی مکمل نہیں ہوا',
  '{restaurant} is still working on your order, so nothing was deleted. Try again when it has been '
          'delivered.\n\nAlready got it? Ask the restaurant to mark it as delivered, or try again tomorrow.':
      '{restaurant} ابھی آپ کے آرڈر پر کام کر رہا ہے، اس لیے کچھ ڈیلیٹ نہیں کیا گیا۔ آرڈر ڈیلیور ہونے کے بعد دوبارہ '
          'کوشش کریں۔\n\nآرڈر مل چکا ہے؟ ریسٹورنٹ سے کہیں کہ اسے ڈیلیورڈ مارک کرے، یا کل دوبارہ کوشش کریں۔',
  'Delete forever': 'ہمیشہ کے لیے ڈیلیٹ کریں',
  'Deleting your account…': 'آپ کا اکاؤنٹ ڈیلیٹ ہو رہا ہے…',
  'Your account and its data were deleted.': 'آپ کا اکاؤنٹ اور اس کا ڈیٹا ڈیلیٹ ہو گیا۔',
  'Log in again to finish': 'مکمل کرنے کے لیے دوبارہ لاگ ان کریں',
  'Your data was deleted. For safety, removing the login itself needs a recent sign-in: log in again, '
          'then tap Delete my account once more.':
      'آپ کا ڈیٹا ڈیلیٹ ہو گیا۔ حفاظت کے لیے لاگ ان ہٹانے کو حالیہ سائن ان ضروری ہے: دوبارہ لاگ ان کریں، پھر ایک بار '
          'اور “میرا اکاؤنٹ ڈیلیٹ کریں” دبائیں۔',
  'Couldn\'t delete the account. Check your internet and try again.':
      'اکاؤنٹ ڈیلیٹ نہیں ہو سکا۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔',
  'Welcome': 'خوش آمدید',
  'Log in to save your favourites': 'پسندیدہ چیزیں محفوظ کرنے کے لیے لاگ ان کریں',
  'Your account': 'آپ کا اکاؤنٹ',
  'Edit profile': 'پروفائل میں تبدیلی',
  'Favourites': 'پسندیدہ',
  'Orders': 'آرڈرز',
  'Interests': 'پسند',
  'Hide, pause or delete your rider profile': 'اپنی رائیڈر پروفائل چھپائیں، روکیں یا ڈیلیٹ کریں',
  'Log in or create an account': 'لاگ ان کریں یا اکاؤنٹ بنائیں',
  '• Save favourite restaurants and riders\n• Keep your delivery address for WhatsApp orders\n'
          '• See the orders you sent\n\nBrowsing and ordering work without an account too.':
      '• پسندیدہ ریسٹورنٹس اور رائیڈرز محفوظ کریں\n• WhatsApp آرڈرز کے لیے اپنا ڈیلیوری ایڈریس محفوظ رکھیں\n'
          '• اپنے بھیجے گئے آرڈرز دیکھیں\n\nبغیر اکاؤنٹ کے بھی دیکھنا اور آرڈر کرنا ممکن ہے۔',
  'Log in / Sign up': 'لاگ ان / سائن اپ',
  'Add food interests': 'کھانے کی پسند شامل کریں',
  'Restaurants': 'ریسٹورنٹس',
  'Bakeries': 'بیکریاں',
  'Riders': 'رائیڈرز',
  'No favourite bakeries yet': 'ابھی کوئی پسندیدہ بیکری نہیں',
  'No favourite riders yet': 'ابھی کوئی پسندیدہ رائیڈر نہیں',
  'No favourite restaurants yet': 'ابھی کوئی پسندیدہ ریسٹورنٹ نہیں',
  'Tap the ♡ on a restaurant, bakery or rider to show it here.':
      'کسی ریسٹورنٹ، بیکری یا رائیڈر پر ♡ دبائیں تاکہ وہ یہاں نظر آئے۔',

  // ---- Edit profile ----
  'That picture is too big. Please choose it again.': 'یہ تصویر بہت بڑی ہے۔ براہ کرم دوبارہ منتخب کریں۔',
  'Couldn’t use that picture. Try another one.': 'یہ تصویر استعمال نہیں ہو سکی۔ کوئی اور آزمائیں۔',
  'Interests are full ({max} max)': 'پسند کی حد پوری (زیادہ سے زیادہ {max})',
  'Profile saved': 'پروفائل محفوظ ہو گیا',
  'Bio': 'تعارف',
  'Biryani lover from Bahawalpur 🍛': 'بہاولپور کا بریانی کا شوقین 🍛',
  'Food interests': 'کھانے کی پسند',
  'Pick what you love: {count} of {max}': 'اپنی پسند چنیں: {max} میں سے {count}',
  'Save profile': 'پروفائل محفوظ کریں',

  // ---- My orders ----
  'Just now': 'ابھی ابھی',
  '{n} min ago': '{n} منٹ پہلے',
  '1 hour ago': '1 گھنٹہ پہلے',
  '{n} hours ago': '{n} گھنٹے پہلے',
  '1 day ago': '1 دن پہلے',
  '{n} days ago': '{n} دن پہلے',
  'Total: {amount}': 'کل: {amount}',
  'Order again': 'دوبارہ آرڈر کریں',
  'Couldn’t load your orders': 'آپ کے آرڈرز لوڈ نہیں ہو سکے',
  'No orders yet': 'ابھی کوئی آرڈر نہیں',
  'Orders you send to a restaurant on WhatsApp while logged in will appear here.':
      'لاگ ان ہوتے ہوئے WhatsApp پر ریسٹورنٹ کو بھیجے گئے آرڈرز یہاں نظر آئیں گے۔',

  // ---- Favourites ----
  'Log in first': 'پہلے لاگ ان کریں',
  'This rider isn’t available right now.': 'یہ رائیڈر ابھی دستیاب نہیں۔',
  'Rider': 'رائیڈر',
  'Restaurant': 'ریسٹورنٹ',
  'Delivers in: {areas}': 'ڈیلیوری کے علاقے: {areas}',
  'Hours: {hours}': 'اوقات: {hours}',
  'Couldn’t load your favourites': 'آپ کی پسندیدہ چیزیں لوڈ نہیں ہو سکیں',
  'No favourites yet': 'ابھی کوئی پسندیدہ نہیں',
  'Tap the heart on a restaurant page or a rider to save it here.':
      'کسی ریسٹورنٹ کے صفحے یا رائیڈر پر دل کا نشان دبائیں تاکہ وہ یہاں محفوظ ہو۔',
  'Remove from favourites': 'پسندیدہ سے ہٹائیں',
  'Save to favourites': 'پسندیدہ میں شامل کریں',
  'Log in or sign up to save favourites, so they’re kept even if you change phones.':
      'پسندیدہ محفوظ کرنے کے لیے لاگ ان یا سائن اپ کریں، تاکہ فون بدلنے پر بھی محفوظ رہیں۔',
  'Saved to favourites': 'پسندیدہ میں شامل ہو گیا',
  'Removed from favourites': 'پسندیدہ سے ہٹا دیا',
};
