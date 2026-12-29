/// Urdu texts: delivery codes, orders that weren't taken and blocked customers, deals and old
/// prices, delivery charges by distance, and the receipt.
const Map<String, String> urPart9 = {
  // Delivery code
  'Your delivery code': 'آپ کا ڈیلیوری کوڈ',
  'Tell it to the rider only when you have your food in your hands.':
      'یہ کوڈ رائیڈر کو صرف تب بتائیں جب کھانا آپ کے ہاتھ میں آ جائے۔',
  'Customer’s code (optional)': 'گاہک کا کوڈ (اختیاری)',
  'With the customer’s code you have proof that they got it.': 'گاہک کے کوڈ سے ثبوت رہتا ہے کہ کھانا انہیں مل گیا۔',
  'The code has 4 digits': 'کوڈ 4 ہندسوں کا ہوتا ہے',
  'That isn’t the right code. Ask the customer to read it again.': 'یہ کوڈ درست نہیں۔ گاہک سے کہیں دوبارہ پڑھیں۔',
  '✅ Delivered. Thank you!': '✅ ڈیلیور ہو گیا۔ شکریہ!',
  'Customer’s delivery code': 'گاہک کا ڈیلیوری کوڈ',
  'Give the food first, then ask for the 4-digit code in their app. No code? The restaurant can mark it delivered.':
      'پہلے کھانا دیں، پھر ان کی ایپ میں موجود 4 ہندسوں کا کوڈ پوچھیں۔ کوڈ نہیں ہے؟ ریسٹورنٹ اسے ڈیلیور شدہ کر سکتا ہے۔',
  'That isn’t the customer’s code. Ask them again, or leave it empty.':
      'یہ گاہک کا کوڈ نہیں۔ دوبارہ پوچھیں، یا خالی چھوڑ دیں۔',
  '🔐 Delivered with the customer’s code': '🔐 گاہک کے کوڈ کے ساتھ ڈیلیور ہوا',

  // Orders that weren't taken
  'Fake order or wrong number': 'جعلی آرڈر یا غلط نمبر',
  'Customer refused it': 'گاہک نے لینے سے انکار کیا',
  'No answer, nobody there': 'کوئی جواب نہیں، وہاں کوئی نہیں تھا',
  'Customer didn’t take it': 'گاہک نے آرڈر نہیں لیا',
  'Not taken': 'نہیں لیا گیا',
  'Not taken: {reason}': 'نہیں لیا گیا: {reason}',
  'Not taken by customer': 'گاہک نے نہیں لیا',
  'Order {code} not taken?': 'آرڈر {code} نہیں لیا گیا؟',
  'What happened? This ends the order and tells City Food Cart, who can block customers that send fake orders. Call the customer first.':
      'کیا ہوا؟ اس سے آرڈر ختم ہو جائے گا اور City Food Cart کو پتا چل جائے گا، جو جعلی آرڈر دینے والوں کو بلاک کر سکتا ہے۔ پہلے گاہک کو کال کریں۔',
  'End order': 'آرڈر ختم کریں',
  'Saved. City Food Cart can see it and may block this customer.':
      'محفوظ ہو گیا۔ City Food Cart اسے دیکھ سکتا ہے اور اس گاہک کو بلاک کر سکتا ہے۔',
  '⚠️ This customer didn’t take an order from you before. Call them first.':
      '⚠️ اس گاہک نے پہلے بھی آپ کا آرڈر نہیں لیا۔ پہلے انہیں کال کریں۔',
  '⚠️ This customer didn’t take {n} orders from you before. Call them first.':
      '⚠️ اس گاہک نے پہلے آپ کے {n} آرڈر نہیں لیے۔ پہلے انہیں کال کریں۔',
  '{restaurant} says you didn’t take your order': '{restaurant} کے مطابق آپ نے اپنا آرڈر نہیں لیا',
  'If that’s wrong, call the restaurant.': 'اگر یہ غلط ہے تو ریسٹورنٹ کو کال کریں۔',
  '{restaurant} says you didn’t take this order. If that’s wrong, call them.':
      '{restaurant} کے مطابق آپ نے یہ آرڈر نہیں لیا۔ اگر یہ غلط ہے تو انہیں کال کریں۔',
  'You can’t order right now': 'آپ ابھی آرڈر نہیں کر سکتے',
  'Orders with this number or login weren’t collected, so ordering is switched off. If this is a mistake, write to cityfoodcart@gmail.com.':
      'اس نمبر یا لاگ اِن کے آرڈر وصول نہیں کیے گئے، اس لیے آرڈر کرنا بند ہے۔ اگر یہ غلطی ہے تو cityfoodcart@gmail.com پر لکھیں۔',

  // Administrator
  '⚠️ A customer didn’t take an order': '⚠️ ایک گاہک نے آرڈر نہیں لیا',
  '⚠️ {n} orders weren’t taken by customers': '⚠️ گاہکوں نے {n} آرڈر نہیں لیے',
  'Fake orders': 'جعلی آرڈر',
  '1 customer didn’t take an order': '1 گاہک نے آرڈر نہیں لیا',
  '{n} customers didn’t take their orders': '{n} گاہکوں نے اپنے آرڈر نہیں لیے',
  'Customers who didn’t take their order in the last 90 days, as restaurants reported. Block one to stop their orders.':
      'پچھلے 90 دنوں میں جن گاہکوں نے آرڈر نہیں لیا، جیسا کہ ریسٹورنٹس نے بتایا۔ کسی کے آرڈر روکنے کے لیے اسے بلاک کریں۔',
  'No fake orders reported.': 'کسی جعلی آرڈر کی اطلاع نہیں۔',
  '1 order not taken': '1 آرڈر نہیں لیا گیا',
  '{n} orders not taken': '{n} آرڈر نہیں لیے گئے',
  'Customer without a name': 'گاہک کا نام نہیں',
  'No phone number': 'فون نمبر نہیں',
  'Block': 'بلاک کریں',
  'Unblock': 'بلاک ختم کریں',
  'Blocked': 'بلاک شدہ',
  'Also blocked': 'یہ بھی بلاک ہیں',
  'Login {id}': 'لاگ اِن {id}',
  'Block this customer?': 'اس گاہک کو بلاک کریں؟',
  'They can’t send orders from this login or with this phone number, to any restaurant. The number was typed by the customer, so it can belong to someone else: call it first.':
      'وہ اس لاگ اِن یا اس فون نمبر سے کسی بھی ریسٹورنٹ کو آرڈر نہیں بھیج سکیں گے۔ نمبر گاہک نے خود لکھا تھا، اس لیے کسی اور کا بھی ہو سکتا ہے: پہلے اس پر کال کریں۔',
  'Blocked. They can’t order any more.': 'بلاک ہو گیا۔ اب وہ آرڈر نہیں کر سکتے۔',
  'Unblocked. They can order again.': 'بلاک ختم ہو گیا۔ وہ دوبارہ آرڈر کر سکتے ہیں۔',
  'Remove report': 'رپورٹ ہٹائیں',
  'Remove these reports?': 'یہ رپورٹس ہٹائیں؟',
  'For a mistake by the restaurant. The reports about this customer are deleted and can’t be brought back.':
      'اگر ریسٹورنٹ سے غلطی ہوئی ہو۔ اس گاہک کی رپورٹس حذف ہو جائیں گی اور واپس نہیں آ سکتیں۔',

  // Deals and old prices
  'What’s in this deal': 'اس ڈیل میں کیا ہے',
  'Add a deal (dishes together)': 'ڈیل بنائیں (کئی ڈشز ایک ساتھ)',
  'Add a deal': 'ڈیل بنائیں',
  'Edit deal': 'ڈیل تبدیل کریں',
  'Save deal': 'ڈیل محفوظ کریں',
  'Deal name, like “Family Deal”': 'ڈیل کا نام، جیسے ”فیملی ڈیل“',
  'Enter a name for the deal': 'ڈیل کا نام لکھیں',
  'What’s in it?': 'اس میں کیا ہے؟',
  'Pick at least 2 dishes': 'کم از کم 2 ڈشز چنیں',
  'A deal can have up to {n} different dishes.': 'ایک ڈیل میں زیادہ سے زیادہ {n} مختلف ڈشز ہو سکتی ہیں۔',
  'Not on the menu any more': 'اب مینو میں نہیں',
  'Separately they cost {amount}.': 'الگ الگ ان کی قیمت {amount} ہے۔',
  'Must be less than {amount}, what they cost separately': '{amount} سے کم ہونی چاہیے، جو ان کی الگ الگ قیمت ہے',
  'Deal price (Rs.)': 'ڈیل کی قیمت (روپے)',
  'Customers save {amount}.': 'گاہک کی بچت {amount}۔',
  'was {old}': 'پہلے {old}',
  'Was {old}. You save {amount}': 'پہلے {old}۔ آپ کی بچت {amount}',
  'Save {amount}': '{amount} کی بچت',
  'Price before (Rs., optional)': 'پہلے کی قیمت (روپے، اختیاری)',
  'On offer? The higher old price shows crossed out.': 'رعایت دے رہے ہیں؟ پرانی زیادہ قیمت کٹی ہوئی نظر آئے گی۔',
  'This must be more than the price now': 'یہ موجودہ قیمت سے زیادہ ہونی چاہیے',

  // Delivery charges by distance
  '{n} km': '{n} کلومیٹر',
  'Delivery: {amount}': 'ڈیلیوری: {amount}',
  'Too far': 'بہت دور',
  '(with delivery)': '(ڈیلیوری سمیت)',
  '(with delivery {amount})': '(ڈیلیوری {amount} سمیت)',
  '🛵 With {amount} for the delivery': '🛵 اس میں ڈیلیوری کے {amount} شامل ہیں',
  'Depends on the distance. Share your exact location below to see your charge.':
      'فاصلے کے حساب سے ہے۔ اپنے چارجز دیکھنے کے لیے نیچے اپنی درست لوکیشن شیئر کریں۔',
  '{restaurant} delivers up to {n}, and you’re {distance} away. Choose pick-up, or another place.':
      '{restaurant} {n} تک ڈیلیور کرتا ہے اور آپ {distance} دور ہیں۔ خود لینے کا انتخاب کریں، یا کوئی اور جگہ چنیں۔',
  'One charge': 'ایک ہی چارج',
  'By distance': 'فاصلے کے حساب سے',
  'Up to (km)': 'کہاں تک (کلومیٹر)',
  'Charge (Rs.)': 'چارج (روپے)',
  'Add a distance': 'ایک اور فاصلہ',
  'Measured in a straight line from your map location to the place the customer shares. Customers further than the last distance can only choose pick-up.':
      'آپ کی میپ لوکیشن سے گاہک کی شیئر کی ہوئی جگہ تک سیدھی لائن میں ناپا جاتا ہے۔ آخری فاصلے سے دور گاہک صرف خود لینے کا انتخاب کر سکتے ہیں۔',
  'Type a distance (0.5 to 50 km) and a charge (up to Rs. 5000) on every line':
      'ہر لائن میں فاصلہ (0.5 سے 50 کلومیٹر) اور چارج (5000 روپے تک) لکھیں',
  'Add your map location above first, so the distance can be measured':
      'پہلے اوپر اپنی میپ لوکیشن ڈالیں، تاکہ فاصلہ ناپا جا سکے',

  // Receipt
  'Receipt': 'رسید',
  'Share receipt': 'رسید شیئر کریں',
  'Please wait…': 'براہ کرم انتظار کریں…',
  'Couldn’t make the picture. Please try again.': 'تصویر نہیں بن سکی۔ دوبارہ کوشش کریں۔',
  'Date': 'تاریخ',
  'Customer': 'گاہک',
  'Delivery charges are not included.': 'ڈیلیوری چارجز شامل نہیں ہیں۔',
  'Thank you! Ordered with City Food Cart': 'شکریہ! City Food Cart سے آرڈر کیا گیا',
  'Ordered with City Food Cart': 'City Food Cart سے آرڈر کیا گیا',
  'Delivery (Rs.)': 'ڈیلیوری (روپے)',
};
