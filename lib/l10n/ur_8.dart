/// Urdu texts: reasons for not taking an order, codes for one use, dishes in the sales report,
/// orders for later, replies to reviews and the reward card.
const Map<String, String> urPart8 = {
  'A dish is finished': 'کوئی ڈش ختم ہو گئی ہے',
  'Too busy right now': 'اس وقت بہت رش ہے',
  'Too far to deliver': 'ڈیلیوری کے لیے بہت دور ہے',
  'Closing now': 'اب بند ہو رہے ہیں',
  'Another reason': 'کوئی اور وجہ',
  'Why? The customer will see your answer.': 'کیوں؟ گاہک آپ کا جواب دیکھے گا۔',
  'Your answer: {reason}': 'آپ کا جواب: {reason}',
  '{restaurant} can’t take this order: {reason}. Call them, or order from another restaurant.':
      '{restaurant} یہ آرڈر نہیں لے سکتا: {reason}۔ انہیں کال کریں، یا کسی اور ریسٹورنٹ سے آرڈر کریں۔',
  '{reason}. Call them, or order from another restaurant.':
      '{reason}۔ انہیں کال کریں، یا کسی اور ریسٹورنٹ سے آرڈر کریں۔',

  'once per customer': 'ہر گاہک کے لیے ایک بار',
  'Only once for each customer': 'ہر گاہک کے لیے صرف ایک بار',
  'Each phone number can use it for one order. Customers need the newest app.':
      'ہر فون نمبر اسے ایک آرڈر کے لیے استعمال کر سکتا ہے۔ گاہک کے پاس نئی ایپ ہونی چاہیے۔',
  'You’ve used this code already. It works once for each customer.':
      'آپ یہ کوڈ پہلے استعمال کر چکے ہیں۔ یہ ہر گاہک کے لیے ایک بار چلتا ہے۔',

  'Sold least': 'سب سے کم فروخت',
  'Not sold in these dates': 'ان تاریخوں میں فروخت نہیں ہوئیں',
  'and {n} more': 'اور {n} مزید',
  'Dish': 'ڈش',
  'Sold': 'فروخت',

  'When do you want it?': 'آپ کو کب چاہیے؟',
  'As soon as possible': 'جتنی جلدی ہو سکے',
  'Order for later': 'بعد کے لیے آرڈر',
  'Choose a time': 'وقت چنیں',
  'There are no times to choose right now.': 'اس وقت چننے کے لیے کوئی وقت نہیں ہے۔',
  'The restaurant confirms whether it can make it for this time.':
      'ریسٹورنٹ بتائے گا کہ وہ اس وقت تک بنا سکتا ہے یا نہیں۔',
  'The restaurant is closed now. Choose a time when it is open.':
      'ریسٹورنٹ ابھی بند ہے۔ وہ وقت چنیں جب یہ کھلا ہو۔',
  'That time is too close now. Please choose another one.': 'یہ وقت اب بہت قریب ہے۔ کوئی اور وقت چنیں۔',
  'Today, {time}': 'آج، {time}',
  'Tomorrow, {time}': 'کل، {time}',
  'For later: {time}': 'بعد کے لیے: {time}',
  '🎉 {restaurant} confirmed your order for {time}.': '🎉 {restaurant} نے {time} کے لیے آپ کا آرڈر کنفرم کر دیا۔',
  'The customer wants it at {time}. Confirm only if you can make it for then.':
      'گاہک کو یہ {time} چاہیے۔ صرف تب کنفرم کریں جب آپ اس وقت تک بنا سکیں۔',
  '⏰ Start order {code} now': '⏰ آرڈر {code} ابھی شروع کریں',
  'The customer wants it at {time}.': 'گاہک کو یہ {time} چاہیے۔',

  'Reply': 'جواب دیں',
  'Change reply': 'جواب بدلیں',
  'Delete reply': 'جواب ہٹائیں',
  'Your reply': 'آپ کا جواب',
  'Reply to this review': 'اس ریویو کا جواب دیں',
  'Reply from the restaurant': 'ریسٹورنٹ کا جواب',
  'Reply saved. Everyone can see it.': 'جواب محفوظ ہو گیا۔ سب اسے دیکھ سکتے ہیں۔',
  'Your reply was removed.': 'آپ کا جواب ہٹا دیا گیا۔',
  'No words, only stars.': 'صرف ستارے، کوئی الفاظ نہیں۔',
  'Everyone can read the reviews and your replies.': 'ریویوز اور آپ کے جواب سب پڑھ سکتے ہیں۔',
  'Don’t write phone numbers or addresses: everyone can read it.':
      'فون نمبر یا پتہ نہ لکھیں: اسے سب پڑھ سکتے ہیں۔',
  'Customers can rate you after you mark their order delivered.':
      'آرڈر ڈیلیور ہونے کا نشان لگانے کے بعد گاہک آپ کو ریٹنگ دے سکتے ہیں۔',

  'Reward card': 'انعامی کارڈ',
  'Reward card discount': 'انعامی کارڈ کی رعایت',
  'Reward card: {amount} off': 'انعامی کارڈ: {amount} رعایت',
  '🎁 Reward card: {amount} off {subtotal}': '🎁 انعامی کارڈ: {subtotal} پر {amount} رعایت',
  '🎁 Reward card: you save {amount}': '🎁 انعامی کارڈ: آپ کی بچت {amount}',
  '🎁 Reward card: {n} of {total} orders': '🎁 انعامی کارڈ: {total} میں سے {n} آرڈر',
  'After {total} delivered orders you get {reward} on one order.':
      '{total} آرڈر ڈیلیور ہونے کے بعد آپ کو ایک آرڈر پر {reward} ملے گا۔',
  '🎁 Your reward is ready: {reward}': '🎁 آپ کا انعام تیار ہے: {reward}',
  'Use it in your cart.': 'اسے اپنی کارٹ میں استعمال کریں۔',
  'Use it on this order, or keep it for a bigger one.': 'اس آرڈر پر استعمال کریں، یا بڑے آرڈر کے لیے رکھ لیں۔',
  '🎁 Your reward is already on another order': '🎁 آپ کا انعام پہلے ہی کسی اور آرڈر پر ہے',
  'It counts once that order is delivered.': 'وہ آرڈر ڈیلیور ہونے پر یہ شمار ہو گا۔',
  'Your reward can’t be used right now. Check the new total, then send again.':
      'آپ کا انعام ابھی استعمال نہیں ہو سکتا۔ نیا ٹوٹل دیکھیں، پھر دوبارہ بھیجیں۔',
  'Customers who order often get a discount from you. Each order you mark delivered adds one to their card.':
      'بار بار آرڈر کرنے والے گاہکوں کو آپ کی طرف سے رعایت ملتی ہے۔ ہر ڈیلیور کیا گیا آرڈر ان کے کارڈ میں ایک کا اضافہ کرتا ہے۔',
  'Offer a reward card': 'انعامی کارڈ دیں',
  'Orders needed': 'کتنے آرڈر چاہئیں',
  'Enter a number from 2 to 50': '2 سے 50 تک کوئی نمبر لکھیں',
  'Orders count from now on. The discount is on the food, not on delivery charges, and can’t be used '
          'together with a promo code. When you change the number of orders, cards that customers have already '
          'started follow the new number.':
      'آرڈر اب سے شمار ہوں گے۔ رعایت کھانے پر ہے، ڈیلیوری چارجز پر نہیں، اور پرومو کوڈ کے ساتھ استعمال نہیں ہو سکتی۔ '
          'آرڈرز کی تعداد بدلنے پر گاہکوں کے شروع کیے ہوئے کارڈ بھی نئی تعداد پر چلیں گے۔',
  'Customers can’t use their cards while it is off. Their orders stay counted.':
      'بند ہونے پر گاہک اپنے کارڈ استعمال نہیں کر سکتے۔ ان کے آرڈر گنے رہیں گے۔',
  'Saved. Customers can see the reward card now.': 'محفوظ ہو گیا۔ گاہک اب انعامی کارڈ دیکھ سکتے ہیں۔',
  'The reward card is off.': 'انعامی کارڈ بند ہے۔',
};
