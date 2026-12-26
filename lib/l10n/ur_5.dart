/// Urdu translations, part 5: English text (exactly as written in the code) -> Urdu.
/// Covers the restaurant owner's app (orders, riders, taking orders) and the customer's details
/// and order steps.
const Map<String, String> urPart5 = {
  // ---- Order sheet: your details (ui/order_sheet.dart) ----
  'Please type your name': 'براہ کرم اپنا نام لکھیں',
  'Please type a phone number the restaurant can call, like 0300 1234567':
      'براہ کرم ایسا فون نمبر لکھیں جس پر ریسٹورنٹ کال کر سکے، جیسے 0300 1234567',
  'Delivery address (optional)': 'ڈیلیوری کا پتہ (اختیاری)',
  'House, street, area, nearby landmark. Leave empty to pick up.':
      'مکان، گلی، علاقہ، قریبی نشانی۔ خود لینے کے لیے خالی چھوڑ دیں۔',
  'Note for the restaurant (optional)': 'ریسٹورنٹ کے لیے نوٹ (اختیاری)',
  '🔒 Your name, phone, address and location go only to this restaurant and the rider who brings your order. They are saved on this phone for your next order; the location only if you save it with an address.':
      '🔒 آپ کا نام، فون، پتہ اور لوکیشن صرف اس ریسٹورنٹ اور آپ کا آرڈر لانے والے رائیڈر کو جاتے ہیں۔ یہ اگلے آرڈر کے لیے اس فون پر محفوظ رہتے ہیں؛ لوکیشن صرف تب جب آپ اسے پتے کے ساتھ محفوظ کریں۔',

  // ---- WhatsApp order message (repositories/order_cart.dart) ----
  'Delivery address: {address}': 'ڈیلیوری کا پتہ: {address}',
  'Note: {note}': 'نوٹ: {note}',

  // ---- Menu: not taking orders (ui/menu_screen.dart) ----
  '🔴 {restaurant} isn’t taking orders right now. You can still see the menu or call them.':
      '🔴 {restaurant} اس وقت آرڈر نہیں لے رہا۔ آپ مینو دیکھ سکتے ہیں یا انہیں کال کر سکتے ہیں۔',

  // ---- Customer's order card (ui/home_tab.dart) ----
  '👨‍🍳 Preparing': '👨‍🍳 تیار ہو رہا ہے',
  '🛍️ Ready': '🛍️ تیار ہے',
  '✓ Delivered': '✓ پہنچ گیا',
  '{restaurant} says your order is ready.': '{restaurant} کے مطابق آپ کا آرڈر تیار ہے۔',
  '{restaurant} says your order is ready. {rider} is bringing it.':
      '{restaurant} کے مطابق آپ کا آرڈر تیار ہے۔ {rider} اسے لا رہے ہیں۔',
  '🎉 Delivered. Enjoy your meal from {restaurant}!': '🎉 پہنچ گیا۔ {restaurant} کے کھانے کا لطف اٹھائیں!',
  '🛵 Your rider: {rider}': '🛵 آپ کا رائیڈر: {rider}',
  'Call rider': 'رائیڈر کو کال کریں',

  // ---- Order notifications (notifications/order_alerts.dart) ----
  '🛵 {rider} is bringing your order': '🛵 {rider} آپ کا آرڈر لا رہے ہیں',
  'The rider from {restaurant}{plate}. Open the app to call them.':
      '{restaurant} کا رائیڈر{plate}۔ کال کرنے کے لیے ایپ کھولیں۔',
  '🛍️ Your order from {restaurant} is ready': '🛍️ {restaurant} سے آپ کا آرڈر تیار ہے',
  'Rider {rider} is bringing it.': 'رائیڈر {rider} اسے لا رہے ہیں۔',
  'It’s on its way soon. Open the app to see it.': 'یہ جلد روانہ ہوگا۔ دیکھنے کے لیے ایپ کھولیں۔',
  '✅ Order from {restaurant} delivered': '✅ {restaurant} کا آرڈر پہنچ گیا',
  'Enjoy your meal! You can rate your rider in Riders.':
      'کھانے کا لطف اٹھائیں! آپ رائیڈرز میں اپنے رائیڈر کو ریٹ کر سکتے ہیں۔',

  // ---- Owner screen (ui/owner_screen.dart) ----
  'Log out?': 'لاگ آؤٹ کریں؟',
  'The app goes back to the customer screens. Log in again to see your orders.':
      'ایپ کسٹمر والی اسکرینز پر واپس چلی جائے گی۔ اپنے آرڈرز دیکھنے کے لیے دوبارہ لاگ اِن کریں۔',
  'Open City Food Cart': 'سٹی فوڈ کارٹ کھولیں',

  // ---- Owner app tabs and the switch animation (ui/owner_home.dart, ui/mode_switch.dart) ----
  'Switching to your restaurant': 'آپ کے ریسٹورنٹ پر جا رہے ہیں',
  'Back to City Food Cart': 'سٹی فوڈ کارٹ پر واپس',
  'Find food near you': 'اپنے قریب کھانا تلاش کریں',
  'Add your menu': 'اپنا مینو شامل کریں',
  'Edit info and photos': 'معلومات اور تصاویر میں ترمیم',
  'Your restaurants': 'آپ کے ریسٹورنٹس',
  'Orders, 1 new': 'آرڈرز، 1 نیا',
  'Orders, {n} new': 'آرڈرز، {n} نئے',
  'No verified riders in your city yet. Pull down to check again.':
      'آپ کے شہر میں ابھی کوئی تصدیق شدہ رائیڈر نہیں۔ دوبارہ دیکھنے کے لیے نیچے کھینچیں۔',
  'Orders start here once City Food Cart approves your restaurant. Meanwhile, add your menu and '
          'details so customers see everything on day one.':
      'سٹی فوڈ کارٹ کی منظوری کے بعد آرڈرز یہاں آنا شروع ہوں گے۔ تب تک اپنا مینو اور تفصیلات شامل کریں '
      'تاکہ کسٹمرز پہلے دن سے سب کچھ دیکھ سکیں۔',
  '🛵 {n} verified riders in {city}. To send one with an order, open Orders and tap Pick rider: '
          'the customer then sees who is coming.':
      '🛵 {city} میں {n} تصدیق شدہ رائیڈرز۔ آرڈر کے ساتھ کسی کو بھیجنے کے لیے آرڈرز کھولیں اور رائیڈر چنیں '
      'دبائیں: پھر کسٹمر دیکھ سکتا ہے کہ کون آ رہا ہے۔',

  // ---- Owner dashboard (ui/owner_dashboard.dart) ----
  '🟢 Taking orders': '🟢 آرڈر لے رہے ہیں',
  '🔴 Not taking orders': '🔴 آرڈر نہیں لے رہے',
  'Customers can send you orders now. Turn off when you close or get too busy.':
      'کسٹمر ابھی آپ کو آرڈر بھیج سکتے ہیں۔ بند ہونے یا زیادہ مصروف ہونے پر بند کر دیں۔',
  'Customers see you’re not taking orders and can’t send any. Turn on when you’re ready.':
      'کسٹمرز کو نظر آتا ہے کہ آپ آرڈر نہیں لے رہے اور وہ آرڈر نہیں بھیج سکتے۔ تیار ہونے پر آن کر دیں۔',
  'You’re taking orders again.': 'آپ دوبارہ آرڈر لے رہے ہیں۔',
  'Paused. Customers can’t send orders until you turn it back on.':
      'روک دیا گیا۔ دوبارہ آن کرنے تک کسٹمر آرڈر نہیں بھیج سکتے۔',
  'Today': 'آج',
  'Sales': 'فروخت',
  'Waiting': 'منتظر',
  'Preparing': 'تیار ہو رہا ہے',
  'Ready': 'تیار ہے',
  'Delivered': 'پہنچ گیا',
  'Declined': 'منع کر دیا',
  'No answer': 'جواب نہیں دیا',
  'Order {code}': 'آرڈر {code}',
  'ready by {time}': '{time} تک تیار',
  '👤 Customer details are in the WhatsApp message': '👤 کسٹمر کی تفصیلات واٹس ایپ پیغام میں ہیں',
  'Assalam-o-Alaikum, this is {restaurant} about your order {code} from City Food Cart.':
      'السلام علیکم، میں {restaurant} سے سٹی فوڈ کارٹ پر آپ کے آرڈر {code} کے بارے میں بات کر رہا ہوں۔',
  '🛵 Rider: {rider}': '🛵 رائیڈر: {rider}',
  'Pick rider': 'رائیڈر چنیں',
  'Change rider': 'رائیڈر بدلیں',
  'Mark ready': 'تیار کر دیں',
  'Mark delivered': 'پہنچا دیا',
  'Marked ready. The customer can see it.': 'تیار کر دیا گیا۔ کسٹمر یہ دیکھ سکتا ہے۔',
  'Delivered. It’s in Done now.': 'پہنچ گیا۔ اب یہ مکمل میں ہے۔',
  'Order {code} delivered?': 'آرڈر {code} پہنچ گیا؟',
  'Mark it delivered once the customer has the food. This ends the order.':
      'کسٹمر کو کھانا ملنے کے بعد پہنچا دیا کریں۔ اس سے آرڈر ختم ہو جائے گا۔',
  'Couldn’t load riders: {error}': 'رائیڈرز لوڈ نہیں ہو سکے: {error}',
  'No riders available': 'کوئی رائیڈر دستیاب نہیں',
  'No verified riders are taking orders in {city} right now. Deliver it yourself, or try again in a few minutes.':
      '{city} میں اس وقت کوئی تصدیق شدہ رائیڈر آرڈر نہیں لے رہا۔ خود ڈیلیور کریں یا چند منٹ بعد دوبارہ کوشش کریں۔',
  'Rider for order {code}': 'آرڈر {code} کے لیے رائیڈر',
  '{rider} is your rider': '{rider} آپ کے رائیڈر ہیں',
  'WhatsApp opens with order {code}, the map links and the dishes written for the rider. Tap send there. Give the food only to this rider.':
      'واٹس ایپ میں رائیڈر کے لیے آرڈر {code}، نقشے کے لنک اور ڈشز لکھی ہوئی کھلیں گی۔ وہاں بھیجیں پر ٹیپ کریں۔ کھانا صرف اسی رائیڈر کو دیں۔',
  'Marked ready. Tap send in WhatsApp to tell the rider.': 'تیار کر دیا گیا۔ رائیڈر کو بتانے کے لیے واٹس ایپ میں بھیجیں پر ٹیپ کریں۔',
  'Marked ready. Now pick the rider.': 'تیار کر دیا گیا۔ اب رائیڈر چنیں۔',
  '🛵 New delivery for you!': '🛵 آپ کے لیے نئی ڈیلیوری!',
  'From {restaurant}. Open the app to answer.': '{restaurant} سے۔ جواب دینے کے لیے ایپ کھولیں۔',
  '✅ {rider} accepted your delivery': '✅ {rider} نے آپ کی ڈیلیوری قبول کر لی',
  '✅ Accepted your delivery': '✅ آپ کی ڈیلیوری قبول کر لی',
  'Can’t come. The restaurant will pick another rider.': 'نہیں آ سکتے۔ ریسٹورنٹ دوسرا رائیڈر چنے گا۔',
  '✅ Accepted, coming for the order': '✅ قبول کر لیا، آرڈر لینے آ رہے ہیں',
  '❌ Can’t take it. Pick another rider.': '❌ نہیں لے جا سکتے۔ دوسرا رائیڈر چنیں۔',
  '⏳ No answer in the app yet': '⏳ ابھی ایپ میں جواب نہیں آیا',
  '✅ {rider} accepted order {code}': '✅ {rider} نے آرڈر {code} قبول کر لیا',
  '❌ {rider} can’t take order {code}': '❌ {rider} آرڈر {code} نہیں لے جا سکتے',
  'They’re coming to collect it.': 'وہ اسے لینے آ رہے ہیں۔',
  'Open Orders and pick another rider.': 'آرڈرز کھولیں اور دوسرا رائیڈر چنیں۔',
  'Order {code} from {restaurant}': '{restaurant} سے آرڈر {code}',
  '✅ Ready to collect now': '✅ ابھی لے جانے کے لیے تیار',
  '⏳ Being prepared': '⏳ تیار ہو رہا ہے',
  'I’m available': 'میں دستیاب ہوں',
  '✅ Accepted. The restaurant and customer can see you’re coming.': '✅ قبول ہو گیا۔ ریسٹورنٹ اور کسٹمر دیکھ سکتے ہیں کہ آپ آ رہے ہیں۔',
  'The restaurant knows you can’t take it.': 'ریسٹورنٹ کو معلوم ہو گیا کہ آپ نہیں لے جا سکتے۔',
  'This order isn’t waiting for you anymore.': 'یہ آرڈر اب آپ کا انتظار نہیں کر رہا۔',
  'Couldn’t send your answer. Check your internet and try again.': 'آپ کا جواب نہیں بھیجا جا سکا۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔',
  'The restaurant and the customer see your answer.': 'آپ کا جواب ریسٹورنٹ اور کسٹمر دونوں دیکھتے ہیں۔',
  'Send again': 'دوبارہ بھیجیں',
  '✅ The food is ready. Please collect it now.': '✅ کھانا تیار ہے۔ براہ کرم ابھی لے جائیں۔',
  '⏳ The food will be ready by {time}.': '⏳ کھانا {time} تک تیار ہو جائے گا۔',
  '⏳ The food is being prepared.': '⏳ کھانا تیار ہو رہا ہے۔',
  'COLLECT FROM': 'یہاں سے لیں',
  'DELIVER TO': 'یہاں پہنچائیں',
  'ORDER': 'آرڈر',
  '📍 No address given. Ask the restaurant or call the customer.': '📍 پتہ نہیں دیا گیا۔ ریسٹورنٹ سے پوچھیں یا کسٹمر کو کال کریں۔',
  'Nothing being prepared. Confirmed orders show here until they’re delivered.':
      'ابھی کچھ تیار نہیں ہو رہا۔ کنفرم آرڈرز پہنچنے تک یہاں نظر آتے ہیں۔',
  'Delivered, declined and cancelled orders from the last 7 days show here.':
      'پچھلے 7 دنوں کے پہنچے ہوئے، منع کیے گئے اور منسوخ آرڈرز یہاں نظر آتے ہیں۔',
  '💡 Orders customers send you from the app show here with their name, phone and address. Confirm '
          'and pick a ready time, pick a rider, then mark it ready and delivered. The customer sees every '
          'step. Keep this screen open at busy times: new orders appear with a sound.':
      '💡 کسٹمرز کے ایپ سے بھیجے گئے آرڈرز ان کے نام، فون اور پتے کے ساتھ یہاں نظر آتے ہیں۔ کنفرم کر کے '
      'تیاری کا وقت چنیں، رائیڈر چنیں، پھر تیار اور پہنچا دیا کریں۔ کسٹمر ہر مرحلہ دیکھتا ہے۔ مصروف اوقات میں '
      'یہ اسکرین کھلی رکھیں: نئے آرڈر آواز کے ساتھ آتے ہیں۔',
  'Verified riders deliver food, shopping, medicines and parcels in your city. '
          'Call or WhatsApp a rider and agree on the delivery and charges directly.':
      'تصدیق شدہ رائیڈرز آپ کے شہر میں کھانا، خریداری، دوائیں اور پارسل پہنچاتے ہیں۔ '
      'رائیڈر کو کال یا واٹس ایپ کریں اور ڈیلیوری اور چارجز براہِ راست طے کریں۔',
  'What riders do': 'رائیڈرز کیا کرتے ہیں',
  'Switching to Administrator': 'ایڈمنسٹریٹر پر جا رہے ہیں',
  'Restaurants, riders, cities and news': 'ریسٹورنٹس، رائیڈرز، شہر اور خبریں',
  'Log out of the administrator account on this phone?': 'اس فون پر ایڈمنسٹریٹر اکاؤنٹ سے لاگ آؤٹ کریں؟',
  'Nothing waiting. All caught up!': 'کچھ بھی زیرِ التوا نہیں۔ سب مکمل!',
  '1 restaurant waiting for approval': '1 ریسٹورنٹ منظوری کا منتظر',
  '{n} restaurants waiting for approval': '{n} ریسٹورنٹس منظوری کے منتظر',
  '1 rider waiting for approval': '1 رائیڈر منظوری کا منتظر',
  '{n} riders waiting for approval': '{n} رائیڈرز منظوری کے منتظر',
  'How was the food and service? Your stars help other customers choose.':
      'کھانا اور سروس کیسی رہی؟ آپ کے ستارے دوسرے کسٹمرز کو انتخاب میں مدد دیتے ہیں۔',
  'Ratings & reviews': 'ریٹنگز اور ریویوز',
  'No ratings yet. Customers can rate a restaurant after it delivers their order.':
      'ابھی کوئی ریٹنگ نہیں۔ آرڈر ڈیلیور ہونے کے بعد کسٹمرز ریسٹورنٹ کو ریٹ کر سکتے ہیں۔',
  '1 rating': '1 ریٹنگ',
  '{n} ratings': '{n} ریٹنگز',
  'Last 7 days': 'پچھلے 7 دن',
  'Per day': 'روزانہ',
  '🏆 Best sellers': '🏆 سب سے زیادہ بکنے والے',
  'Your best-selling dishes show here once you confirm some orders.':
      'کچھ آرڈرز کنفرم کرنے کے بعد آپ کی سب سے زیادہ بکنے والی ڈشز یہاں نظر آئیں گی۔',
  'Send details': 'تفصیلات بھیجیں',
  '🛵 Delivery for order {code} from {restaurant}': '🛵 {restaurant} سے آرڈر {code} کی ڈیلیوری',
  'Good morning': 'صبح بخیر',
  'Good afternoon': 'سہ پہر بخیر',
  'Good evening': 'شام بخیر',
  'Welcome back, {name}!': 'خوش آمدید، {name}!',
  'chef': 'شیف',
  'Welcome, Administrator': 'خوش آمدید، ایڈمنسٹریٹر',
  'Hungry? The best food in your city is a few taps away.': 'بھوک لگی ہے؟ آپ کے شہر کا بہترین کھانا بس چند ٹیپ دور ہے۔',
  'Your kitchen is open for business. Let’s get cooking!': 'آپ کا کچن کاروبار کے لیے تیار ہے۔ چلیں کھانا بنائیں!',
  'Everything in City Food Cart, in your hands.': 'سٹی فوڈ کارٹ کا سب کچھ، آپ کے ہاتھ میں۔',
  'Menus and prices from restaurants near you': 'قریبی ریسٹورنٹس کے مینو اور قیمتیں',
  'Order and follow it live, step by step': 'آرڈر کریں اور ہر قدم لائیو دیکھیں',
  'Rate your favourites after delivery': 'ڈیلیوری کے بعد اپنے پسندیدہ کو ریٹ کریں',
  'New orders arrive with a sound': 'نئے آرڈرز آواز کے ساتھ آتے ہیں',
  'Pick a rider and send details in one tap': 'ایک ٹیپ میں رائیڈر چنیں اور تفصیلات بھیجیں',
  'See your sales and best sellers': 'اپنی سیلز اور سب سے زیادہ بکنے والی ڈشز دیکھیں',
  'Approve restaurants and riders': 'ریسٹورنٹس اور رائیڈرز کی منظوری دیں',
  'Manage cities and categories': 'شہر اور کیٹیگریز سنبھالیں',
  'Post news for everyone': 'سب کے لیے خبریں پوسٹ کریں',
  'Let’s eat!': 'چلیں کھائیں!',
  'Open my kitchen': 'میرا کچن کھولیں',
  'Let’s go': 'چلیں',
  'Sent': 'بھیج دیا',
  '🔔 {n} new orders': '🔔 {n} نئے آرڈرز',
  '🔔 New order!': '🔔 نیا آرڈر!',
  'Open Orders to confirm it.': 'تصدیق کے لیے آرڈرز کھولیں۔',
  '✅ Order sent to {restaurant}': '✅ آرڈر {restaurant} کو بھیج دیا گیا',
  'We’ll tell you when they confirm it.': 'جب وہ تصدیق کریں گے ہم آپ کو بتائیں گے۔',
  'Order sounds': 'آرڈر کی آوازیں',
  '⚠️ {restaurant} didn’t get your order in the app': '⚠️ {restaurant} کو ایپ میں آپ کا آرڈر نہیں ملا',
  'Check your internet, then call or WhatsApp them to confirm.':
      'اپنا انٹرنیٹ چیک کریں، پھر تصدیق کے لیے انہیں کال یا واٹس ایپ کریں۔',
  'New orders (restaurant)': 'نئے آرڈر (ریسٹورنٹ)',
  'New order alerts': 'نئے آرڈر کی اطلاع',
  'Phone settings': 'فون کی سیٹنگز',
  '✅ Notifications are allowed on this phone.': '✅ اس فون پر نوٹیفکیشن کی اجازت ہے۔',
  '⚠️ Notifications are off on this phone. Turn them on, or you’ll miss orders.':
      '⚠️ اس فون پر نوٹیفکیشن بند ہیں۔ انہیں آن کریں، ورنہ آرڈر رہ جائیں گے۔',
  'On iPhone, keep the app open at busy times: alerts can come late while it’s closed.':
      'آئی فون پر مصروف اوقات میں ایپ کھلی رکھیں: بند ہونے پر اطلاع دیر سے آ سکتی ہے۔',
  'Some phones (Xiaomi, Redmi, Oppo, Vivo, Realme, Infinix, Tecno) stop closed apps. In the phone’s settings for City Food Cart, turn on Autostart and set Battery to “No restrictions”.': 'کچھ فون (Xiaomi، Redmi، Oppo، Vivo، Realme، Infinix، Tecno) بند ایپس کو روک دیتے ہیں۔ فون کی سیٹنگز میں City Food Cart کے لیے Autostart آن کریں اور Battery کو “No restrictions” پر رکھیں۔',
  'Every order also comes to you on WhatsApp.': 'ہر آرڈر آپ کو واٹس ایپ پر بھی آتا ہے۔',
  'Exact location: {link}': 'درست مقام: {link}',
  '📌 Exact location shared by the customer:': '📌 کسٹمر کا بھیجا ہوا درست مقام:',
  '📌 Exact location shared': '📌 درست مقام بھیجا گیا ہے',
  '📌 Exact location added': '📌 درست مقام شامل ہو گیا',
  'Within about {n} m': 'تقریباً {n} میٹر کے اندر',
  'Share my exact location': 'میرا درست مقام بھیجیں',
  'Finding you…': 'آپ کا مقام تلاش ہو رہا ہے…',
  'Helps the rider find you. Use it only if you’re at the delivery place now.':
      'رائیڈر کو آپ تک پہنچنے میں مدد دیتا ہے۔ صرف تب استعمال کریں جب آپ ابھی ڈیلیوری کی جگہ پر ہوں۔',
  'Couldn’t get your location. Turn on location and try again, or just type your address.':
      'آپ کا مقام نہیں مل سکا۔ لوکیشن آن کر کے دوبارہ کوشش کریں، یا صرف اپنا پتہ لکھیں۔',
  'Your phone only gave a rough location. Turn on precise location and try again, or just type your address.':
      'فون نے صرف اندازاً مقام دیا۔ درست لوکیشن آن کر کے دوبارہ کوشش کریں، یا صرف اپنا پتہ لکھیں۔',
  '🛵 {rider} has your order and is on the way': '🛵 {rider} آپ کا آرڈر لے کر راستے میں ہے',
  '🛍️ Has your food, on the way to you': '🛍️ آپ کا کھانا لے لیا، راستے میں ہے',
  '{rider} collected your order from {restaurant}. Keep your phone near you.':
      '{rider} نے {restaurant} سے آپ کا آرڈر لے لیا۔ اپنا فون پاس رکھیں۔',
  '🛍️ Picked up, on the way to the customer': '🛍️ آرڈر لے لیا، کسٹمر کی طرف جا رہا ہے',
  '🛍️ {rider} picked up order {code}': '🛍️ {rider} نے آرڈر {code} لے لیا',
  'It’s on the way to the customer.': 'یہ کسٹمر کی طرف راستے میں ہے۔',
  'My deliveries': 'میری ڈیلیوریز',
  'My deliveries ({n})': 'میری ڈیلیوریز ({n})',
  'Couldn’t load your deliveries': 'آپ کی ڈیلیوریز لوڈ نہیں ہو سکیں',
  'No deliveries right now': 'ابھی کوئی ڈیلیوری نہیں',
  'When a restaurant picks you and you tap “I’m available”, the order shows here until it’s delivered.':
      'جب کوئی ریسٹورنٹ آپ کو چنے اور آپ “میں دستیاب ہوں” دبائیں تو آرڈر پہنچنے تک یہاں نظر آتا ہے۔',
  'Do you have order {code}?': 'کیا آرڈر {code} آپ کے پاس ہے؟',
  'The restaurant and the customer will see that you’re on the way.':
      'ریسٹورنٹ اور کسٹمر دیکھیں گے کہ آپ راستے میں ہیں۔',
  'Not yet': 'ابھی نہیں',
  'Yes, picked up': 'جی، لے لیا',
  'Picked up': 'آرڈر لے لیا',
  '🛵 On the way! The restaurant and customer can see it.': '🛵 راستے میں! ریسٹورنٹ اور کسٹمر دیکھ سکتے ہیں۔',
  'This order isn’t yours anymore. Ask the restaurant.': 'یہ آرڈر اب آپ کا نہیں رہا۔ ریسٹورنٹ سے پوچھیں۔',
  'Couldn’t save it. Check your internet and try again.': 'محفوظ نہیں ہو سکا۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔',
  '🛵 You have the food. Take it to the customer.': '🛵 کھانا آپ کے پاس ہے۔ کسٹمر تک پہنچائیں۔',
  'Assalam-o-Alaikum, I’m your rider for order {code} from {restaurant}.':
      'السلام علیکم، میں {restaurant} سے آپ کے آرڈر {code} کا رائیڈر ہوں۔',
  'When the customer has the food, tell the restaurant so they can mark it delivered.':
      'جب کسٹمر کو کھانا مل جائے تو ریسٹورنٹ کو بتائیں تاکہ وہ اسے ڈیلیور شدہ کر دیں۔',
  'Loading…': 'لوڈ ہو رہا ہے…',

  // ---- The new look: Home, welcome, location, restaurant page, cart ----
  'Account': 'اکاؤنٹ',
  'All carts': 'تمام کارٹس',
  'Deliver in: {city}': 'ڈیلیوری: {city}',
  'Hungry?': 'بھوک لگی ہے؟',
  'You haven’t added anything to your cart!': 'آپ نے ابھی کارٹ میں کچھ شامل نہیں کیا!',
  'Browse': 'دیکھیں',
  'Play': 'چلائیں',
  'Pause': 'روکیں',
  'Showing restaurants in this city': 'اس شہر کے ریسٹورنٹ دکھائے جا رہے ہیں',
  'Use my current location': 'میری موجودہ لوکیشن استعمال کریں',
  'Read more': 'مزید پڑھیں',
  'Order now': 'ابھی آرڈر کریں',
  'Hungry? Order from restaurants near you': 'بھوک لگی ہے؟ قریبی ریسٹورنٹس سے آرڈر کریں',
  'Need a rider? Find one in your city': 'رائیڈر چاہیے؟ اپنے شہر میں تلاش کریں',
  'Own a restaurant? List your menu for free': 'ریسٹورنٹ کے مالک ہیں؟ اپنا مینو مفت شامل کریں',
  'Deals from restaurants': 'ریسٹورنٹس کی ڈیلز',
  'Allow location access on the next screen for:': 'اگلی اسکرین پر لوکیشن کی اجازت دیں تاکہ:',
  'Finding the restaurants in your city': 'آپ کے شہر کے ریسٹورنٹ مل سکیں',
  'Helping the rider reach you, when you add your location to an order':
      'جب آپ آرڈر میں لوکیشن شامل کریں تو رائیڈر آپ تک پہنچ سکے',
  'Skip': 'چھوڑیں',
  'Your favourite food, from restaurants near you!': 'آپ کا پسندیدہ کھانا، قریبی ریسٹورنٹس سے!',
  'Sign up or log in': 'اکاؤنٹ بنائیں یا لاگ اِن کریں',
  'Save your favourites, your address and your orders': 'اپنے پسندیدہ، پتہ اور آرڈر محفوظ رکھیں',
  'Continue with email': 'ای میل سے جاری رکھیں',
  'Browsing and ordering work without an account too.': 'دیکھنا اور آرڈر کرنا اکاؤنٹ کے بغیر بھی ہو سکتا ہے۔',
  'By signing up you agree to our Privacy policy': 'اکاؤنٹ بنا کر آپ ہماری پرائیویسی پالیسی سے اتفاق کرتے ہیں',
  'Details, map and reviews': 'تفصیلات، نقشہ اور ریویوز',
  'Details': 'تفصیلات',
  'You can collect your order': 'آپ اپنا آرڈر خود لے سکتے ہیں',
  'Search menu': 'مینو میں تلاش کریں',
  'No dish matches “{text}”.': '“{text}” سے ملتا کوئی کھانا نہیں ملا۔',
  'View your cart': 'اپنا کارٹ دیکھیں',
  'Estimated price': 'اندازاً قیمت',
  'Ask about this dish': 'اس کھانے کے بارے میں پوچھیں',
  'Add something more?': 'کچھ اور شامل کریں؟',
  'Optional': 'اختیاری',
  'No ratings yet': 'ابھی کوئی ریٹنگ نہیں',
  'Other dishes from this restaurant': 'اسی ریسٹورنٹ کے دوسرے کھانے',
  'Remove from cart': 'کارٹ سے نکالیں',
  'Update cart': 'کارٹ اپ ڈیٹ کریں',
  'Add to cart': 'کارٹ میں شامل کریں',
  'You collect the food from the restaurant.': 'آپ کھانا ریسٹورنٹ سے خود لیں گے۔',
  'Add more items': 'مزید چیزیں شامل کریں',
  'Subtotal': 'ذیلی کل',
  'Pick-up': 'خود لیں',
  'The restaurant tells you the delivery time.': 'ڈیلیوری کا وقت ریسٹورنٹ آپ کو بتائے گا۔',
  'This restaurant says it doesn’t deliver. Choose pick-up, or ask them.':
      'یہ ریسٹورنٹ ڈیلیوری نہیں کرتا۔ خود لینے کا انتخاب کریں یا ان سے پوچھیں۔',
  'Ask the restaurant': 'ریسٹورنٹ سے پوچھیں',
  'Free': 'مفت',
  '(without delivery)': '(ڈیلیوری کے بغیر)',
  'Delivery address': 'ڈیلیوری کا پتہ',
  'House, street, area, nearby landmark': 'مکان، گلی، علاقہ، قریبی نشانی',
  'Type your address, or share your exact location': 'اپنا پتہ لکھیں یا اپنی درست لوکیشن شیئر کریں',
  // Account checks, and locking a restaurant login after 5 wrong passwords
  'Did you mean {email}?': 'کیا آپ کا مطلب {email} ہے؟',
  'The password can’t start or end with a space': 'پاس ورڈ خالی جگہ سے شروع یا ختم نہیں ہو سکتا',
  'Use a capital letter, a small letter, a number and a special character like ! @ # ?':
      'ایک بڑا حرف (A)، ایک چھوٹا حرف (a)، ایک ہندسہ اور ایک خاص نشان جیسے ! @ # ? استعمال کریں',
  '{n} or more characters': '{n} یا زیادہ حروف',
  'A capital and a small letter (A, a)': 'ایک بڑا اور ایک چھوٹا حرف (A, a)',
  'A number (0-9)': 'ایک ہندسہ (0-9)',
  'A special character (! @ # ?)': 'ایک خاص نشان (! @ # ?)',
  'Type your name': 'اپنا نام لکھیں',
  'Use letters only in your name': 'نام میں صرف حروف لکھیں',
  'Type your phone number': 'اپنا فون نمبر لکھیں',
  'The mobile number must start with 03': 'موبائل نمبر 03 سے شروع ہونا چاہیے',
  'The phone number must be 11 digits, like 03001234567': 'فون نمبر 11 ہندسوں کا ہونا چاہیے، جیسے 03001234567',
  'Account created, but your name and phone weren’t saved. Please add them in My account.':
      'اکاؤنٹ بن گیا، لیکن آپ کا نام اور فون محفوظ نہیں ہوا۔ براہ کرم «میرا اکاؤنٹ» میں لکھیں۔',
  'This password is too easy to guess. Please choose another one.':
      'یہ پاس ورڈ آسانی سے بوجھا جا سکتا ہے۔ براہِ کرم کوئی اور چنیں۔',
  'The two passwords aren’t the same': 'دونوں پاس ورڈ ایک جیسے نہیں ہیں',
  'Enter a real name (2 letters or more)': 'درست نام لکھیں (کم از کم 2 حروف)',
  'Write the full address: house, street and area': 'مکمل پتہ لکھیں: مکان، گلی اور علاقہ',
  'Confirm password': 'پاس ورڈ کی تصدیق کریں',
  'Type your password': 'اپنا پاس ورڈ لکھیں',
  'I already have a login': 'میرا لاگ ان پہلے سے ہے',
  'This restaurant login is locked after 5 wrong passwords. City Food Cart’s team can unlock it: write to cityfoodcart@gmail.com.':
      '5 غلط پاس ورڈز کے بعد اس ریسٹورنٹ کا لاگ ان لاک ہو گیا ہے۔ City Food Cart کی ٹیم اسے کھول سکتی ہے: cityfoodcart@gmail.com پر لکھیں۔',
  'Wrong email or password. 1 try left, then this login is locked.':
      'Email یا پاس ورڈ غلط ہے۔ 1 کوشش باقی ہے، پھر یہ لاگ ان لاک ہو جائے گا۔',
  'Wrong email or password. {n} tries left, then this login is locked.':
      'Email یا پاس ورڈ غلط ہے۔ {n} کوششیں باقی ہیں، پھر یہ لاگ ان لاک ہو جائے گا۔',
  '🔒 Restaurant login locked: 5 wrong passwords': '🔒 ریسٹورنٹ کا لاگ ان لاک: 5 غلط پاس ورڈ',
  '🔒 {n} restaurant logins locked: 5 wrong passwords': '🔒 {n} ریسٹورنٹ لاگ ان لاک: 5 غلط پاس ورڈ',
  '1 restaurant login is locked': '1 ریسٹورنٹ کا لاگ ان لاک ہے',
  '{n} restaurant logins are locked': '{n} ریسٹورنٹس کے لاگ ان لاک ہیں',
  'Wrong password attempts': 'غلط پاس ورڈ کی کوششیں',
  'Unlock {name}?': '{name} کو کھولیں؟',
  'Call the restaurant first and check it was really them. They can log in again straight away, and this list of attempts is removed. If they forgot the password, tell them to use “Forgot password?”.':
      'پہلے ریسٹورنٹ کو کال کر کے تصدیق کریں کہ یہ وہی تھے۔ وہ فوراً دوبارہ لاگ ان کر سکیں گے اور کوششوں کی یہ فہرست ہٹ جائے گی۔ اگر وہ پاس ورڈ بھول گئے ہیں تو انہیں ”پاس ورڈ بھول گئے؟“ استعمال کرنے کا کہیں۔',
  'Unlock': 'لاک کھولیں',
  'Login unlocked': 'لاگ ان کھل گیا',
  'A restaurant’s login locks itself after 5 wrong passwords. Logging in correctly before that clears its attempts.':
      'ریسٹورنٹ کا لاگ ان 5 غلط پاس ورڈز کے بعد خود لاک ہو جاتا ہے۔ اس سے پہلے درست لاگ ان کرنے پر کوششیں مٹ جاتی ہیں۔',
  'No wrong passwords. All restaurant logins are fine.': 'کوئی غلط پاس ورڈ نہیں۔ تمام ریسٹورنٹ لاگ ان ٹھیک ہیں۔',
  'iPhone app': 'iPhone ایپ',
  'Android app': 'Android ایپ',
  'customer login page': 'گاہک کا لاگ ان صفحہ',
  'administrator login page': 'ایڈمنسٹریٹر کا لاگ ان صفحہ',
  'restaurant login page': 'ریسٹورنٹ کا لاگ ان صفحہ',
  'Locked after 5 wrong passwords': '5 غلط پاس ورڈز کے بعد لاک',
  // ---- Restaurant list (ui/restaurant_card.dart) ----
  'Not taking orders now': 'ابھی آرڈر نہیں لے رہے',
  'Clear search': 'تلاش صاف کریں',
  'Try another word, or clear the filters.': 'کوئی اور لفظ آزمائیں، یا فلٹر صاف کریں۔',
  'Try another word: a restaurant, dish, area or category.': 'کوئی اور لفظ آزمائیں: ریسٹورنٹ، ڈش، علاقہ یا قسم۔',
  '1 of 5 wrong passwords': '5 میں سے 1 غلط پاس ورڈ',
  '{n} of 5 wrong passwords': '5 میں سے {n} غلط پاس ورڈ',
  'Your rider profile needs its own login': 'آپ کی رائیڈر پروفائل کو اپنا لاگ ان چاہیے',
  'It was made with another login on this phone, so orders can’t be answered and nothing can be changed. Log in with that account again from the Account tab. If you never made an account, register as a rider again.':
      'یہ اس فون پر کسی دوسرے لاگ ان سے بنی تھی، اس لیے آرڈر کا جواب نہیں دیا جا سکتا اور کچھ تبدیل نہیں ہو سکتا۔ اکاؤنٹ ٹیب سے اسی اکاؤنٹ میں دوبارہ لاگ ان کریں۔ اگر آپ نے کبھی اکاؤنٹ نہیں بنایا تو دوبارہ رائیڈر رجسٹر کریں۔',
  'Register again': 'دوبارہ رجسٹر کریں',
  'This phone has a rider profile': 'اس فون پر رائیڈر پروفائل ہے',
  'Logging in to another account disconnects it: you couldn’t answer orders or change it anymore. To keep it, first tap Sign up in the Account tab and make your own account.':
      'کسی دوسرے اکاؤنٹ میں لاگ ان کرنے سے یہ الگ ہو جائے گی: آپ آرڈر کا جواب یا اس میں تبدیلی نہیں کر سکیں گے۔ اسے رکھنے کے لیے پہلے اکاؤنٹ ٹیب میں سائن اپ دبا کر اپنا اکاؤنٹ بنائیں۔',
  'Log in anyway': 'پھر بھی لاگ ان کریں',
  'Keep my profile': 'میری پروفائل رکھیں',
};
