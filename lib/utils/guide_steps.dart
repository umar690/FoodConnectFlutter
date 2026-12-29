import '../l10n/app_language.dart';

/// Whose guide is shown.
enum GuideRole { customer, rider, restaurant, owner, admin }

/// One stop of the Urdu guide: a real button to tap ([target]), or a small sample of a screen that
/// only exists with a real order ([sample]). Always in Urdu, whatever the app's language; the
/// button names inside «» are in the app's language, so they match what is on the screen.
class GuideStep {
  const GuideStep(this.emoji, this.title, this.body, {this.target, this.tab, this.sample});

  final String emoji;
  final String title;
  final String body;

  /// The id of the GuideTarget to light up; null = only the card.
  final String? target;

  /// The tab to be on (a ShellTab, OwnerTab or AdminTab name); null = stay.
  final String? tab;

  final GuideSample? sample;
}

/// A small example card inside the guide, with a button to try.
class GuideSample {
  const GuideSample(this.lines, {this.button, this.code});

  final List<String> lines;
  final String? button;

  /// An example delivery code, shown in four boxes.
  final String? code;
}

class GuideSteps {
  GuideSteps._();

  static const sampleCode = '4827';

  static String _b(String label) => '«$label»';

  static List<GuideStep> of(GuideRole role, {bool registeredRider = false, bool onRiderProfile = false}) =>
      switch (role) {
        GuideRole.customer => customer(),
        GuideRole.rider => rider(registered: registeredRider, onProfile: onRiderProfile),
        GuideRole.restaurant => restaurant(),
        GuideRole.owner => owner(),
        GuideRole.admin => admin(),
      };

  static List<GuideStep> customer() => [
    const GuideStep(
      '👋',
      'سٹی فوڈ کارٹ میں خوش آمدید',
      'آئیں، دو منٹ میں پوری ایپ سیکھیں۔ جس بٹن پر ہاتھ کا نشان ہو، اسے دبائیں اور آگے بڑھتے جائیں۔',
      tab: 'home',
    ),
    const GuideStep(
      '📍',
      'اپنا شہر چنیں',
      'یہاں آپ کے شہر کا نام لکھا ہے۔ شہر بدلنا ہو تو اسے دبائیں۔',
      target: 'home_city',
      tab: 'home',
    ),
    const GuideStep(
      '🔍',
      'کھانا یا ریسٹورنٹ تلاش کریں',
      'یہاں دبا کر کسی بھی کھانے یا ریسٹورنٹ کا نام لکھیں۔',
      target: 'home_search',
      tab: 'home',
    ),
    const GuideStep(
      '⭐',
      'اہم چیزیں ایک ہی جگہ',
      'خبریں اور ڈیلز، نقشہ اور آپ کے پچھلے آرڈرز یہاں سے کھلتے ہیں۔ مزید دیکھنے کے لیے انہیں ایک طرف سرکائیں۔',
      target: 'home_shortcuts',
      tab: 'home',
    ),
    const GuideStep(
      '🏪',
      'سب ریسٹورنٹس دیکھیں',
      'اپنے شہر کے تمام ریسٹورنٹس کی فہرست کے لیے یہ بٹن دبائیں۔',
      target: 'nav_restaurants',
      tab: 'home',
    ),
    const GuideStep(
      '🎛️',
      'فلٹر لگائیں',
      'کھانے کی قسم یا علاقہ چنیں، یا صرف وہ ریسٹورنٹس دیکھیں جو ابھی کھلے ہیں یا ڈیلیوری دیتے ہیں۔',
      target: 'list_filters',
      tab: 'restaurants',
    ),
    GuideStep(
      '🍔',
      'کھانا کارٹ میں ڈالیں',
      'ریسٹورنٹ کھولیں اور کھانا چنیں۔ سائز اور اضافی چیزیں منتخب کریں، پھر ${_b(tr('Add to cart'))} دبائیں۔',
      tab: 'restaurants',
      sample: GuideSample(const ['🍔 برگر', 'سائز: بڑا', 'اضافی: پنیر'], button: tr('Add to cart')),
    ),
    const GuideStep(
      '🛒',
      'آپ کا کارٹ',
      'چنے ہوئے کھانے یہاں جمع ہوتے ہیں۔ آرڈر مکمل کرنے کے لیے کارٹ کھولیں۔',
      target: 'nav_cart',
      tab: 'restaurants',
    ),
    GuideStep(
      '🏠',
      'نام، فون اور پتا لکھیں',
      'پھر ${_b(tr('Share my exact location'))} دبائیں۔ اس سے رائیڈر آسانی سے پہنچتا ہے اور فاصلے کے حساب سے ڈیلیوری کا خرچ نظر آتا ہے۔',
      tab: 'cart',
      sample: GuideSample(const [
        '👤 آپ کا نام',
        '📞 موبائل نمبر',
        '🏠 گھر کا پتا',
      ], button: tr('Share my exact location')),
    ),
    GuideStep(
      '📲',
      'آرڈر بھیجیں',
      'کل رقم دیکھ لیں اور ${_b(tr('Send order on WhatsApp'))} دبائیں۔ واٹس ایپ کھلے تو وہاں بھی میسج ضرور بھیجیں۔',
      tab: 'cart',
      sample: GuideSample(const ['🍔 1 × برگر', '🥤 1 × کولڈ ڈرنک'], button: tr('Send order on WhatsApp')),
    ),
    const GuideStep(
      '🛵',
      'آرڈر کہاں پہنچا؟',
      'ریسٹورنٹ کے جواب کی اطلاع آتی ہے، اور آرڈر کا ہر مرحلہ ہوم پر نظر آتا ہے۔',
      tab: 'home',
      sample: GuideSample(['✅ ریسٹورنٹ نے آرڈر کنفرم کیا', '👨‍🍳 کھانا تیار ہو رہا ہے', '🛵 رائیڈر راستے میں ہے']),
    ),
    const GuideStep(
      '🔐',
      'ڈیلیوری کوڈ',
      'آپ کے آرڈر پر 4 ہندسوں کا کوڈ آتا ہے۔ یہ کوڈ رائیڈر کو صرف تب بتائیں جب کھانا آپ کے ہاتھ میں آ جائے۔',
      tab: 'home',
      sample: GuideSample([], code: sampleCode),
    ),
    const GuideStep(
      '🏍️',
      'رائیڈر ڈھونڈیں',
      'اپنے شہر کے تصدیق شدہ رائیڈرز یہاں دیکھیں، اور انہیں خود کال یا واٹس ایپ کریں۔',
      target: 'nav_riders',
      tab: 'home',
    ),
    const GuideStep(
      '👤',
      'آپ کا اکاؤنٹ',
      'لاگ اِن، پسندیدہ ریسٹورنٹس، محفوظ پتے اور سیٹنگز یہاں ہیں۔ یہ بٹن دبائیں۔',
      target: 'nav_profile',
      tab: 'home', // the Riders tab opens its own help the first time
    ),
    GuideStep(
      '🏪',
      'کیا آپ کا ریسٹورنٹ ہے؟',
      'اسے یہاں سے مفت رجسٹر کریں۔ رائیڈر بننا ہو تو اس کے نیچے ${_b(tr('Register as a rider'))} دبائیں۔',
      target: 'more_restaurant',
      tab: 'profile',
    ),
    const GuideStep(
      '🤖',
      'مدد چاہیے؟',
      'کوئی بھی سوال ہو تو اس روبوٹ کو دبائیں اور پوچھ لیں۔',
      target: 'bot',
      tab: 'home',
    ),
    _again('profile'),
  ];

  static List<GuideStep> rider({bool registered = false, bool onProfile = false}) => [
    const GuideStep(
      '🛵',
      'رائیڈر گائیڈ',
      'یہاں سیکھیں کہ ڈیلیوری کیسے ملتی ہے اور کیسے مکمل ہوتی ہے۔ جس بٹن پر ہاتھ کا نشان ہو، اسے دبائیں۔',
    ),
    if (!onProfile) ...[
      const GuideStep('👤', 'اکاؤنٹ کھولیں', 'سب سے پہلے نیچے یہ بٹن دبائیں۔', target: 'nav_profile', tab: 'home'),
      if (registered)
        const GuideStep(
          '🪪',
          'آپ کی رائیڈر پروفائل',
          'آن لائن ہونا، ڈیلیوریز اور اپنی تفصیل بدلنا، سب یہاں ہے۔',
          target: 'my_rider',
          tab: 'profile',
        )
      else
        const GuideStep(
          '📝',
          'رائیڈر رجسٹر کریں',
          'یہاں دبا کر اپنا نام، فون نمبر، سواری اور علاقہ لکھیں۔ ایڈمنسٹریٹر کی منظوری کے بعد آپ گاہکوں کو نظر آئیں گے۔',
          target: 'more_rider',
          tab: 'profile',
        ),
    ],
    if (onProfile)
      GuideStep(
        '🟢',
        'آن لائن ہوں',
        'کام شروع کرتے وقت ${_b(tr('Go online for today'))} دبائیں۔ آپ گاہکوں کو سب سے اوپر نظر آتے ہیں، اور رات 12 بجے یہ خود بند ہو جاتا ہے۔ منظوری سے پہلے یہ بٹن بند رہتا ہے۔',
        target: 'rider_online',
      )
    else
      GuideStep(
        '🟢',
        'آن لائن ہوں',
        'کام شروع کرتے وقت اپنی پروفائل میں ${_b(tr('Go online for today'))} دبائیں۔ رات 12 بجے یہ خود بند ہو جاتا ہے۔',
        sample: GuideSample(const ['🪪 میری رائیڈر پروفائل'], button: tr('Go online for today')),
      ),
    GuideStep(
      '🔔',
      'نئی ڈیلیوری آئے تو',
      'ریسٹورنٹ آپ کو چنے گا تو ایپ میں یہ پیغام کھلے گا۔ جا سکتے ہیں تو ${_b(tr('I’m available'))} دبائیں، ورنہ ${_b(tr('Can’t take it'))}۔',
      sample: GuideSample(const [
        '🛵 آپ کے لیے نئی ڈیلیوری',
        '🏪 کہاں سے لینا ہے',
        '📍 کہاں پہنچانا ہے',
      ], button: tr('I’m available')),
    ),
    if (onProfile)
      const GuideStep('📦', 'میری ڈیلیوریز', 'قبول کیے ہوئے تمام آرڈرز یہاں ملتے ہیں۔', target: 'rider_deliveries'),
    GuideStep(
      '🗺️',
      'راستہ دیکھیں',
      '${_b(tr('My deliveries'))} میں ریسٹورنٹ اور گاہک دونوں کا نقشہ اور فون نمبر ہوتا ہے۔ راستے کے لیے ${_b(tr('Map'))} دبائیں۔',
      sample: GuideSample(const ['🏪 ریسٹورنٹ کا پتا', '👤 گاہک کا پتا'], button: tr('Map')),
    ),
    GuideStep(
      '🛍️',
      'کھانا لے لیا؟',
      'ریسٹورنٹ سے کھانا لے کر ${_b(tr('Picked up'))} دبائیں۔ گاہک کو نظر آ جائے گا کہ آپ راستے میں ہیں۔',
      sample: GuideSample(const ['✅ کھانا تیار ہے'], button: tr('Picked up')),
    ),
    GuideStep(
      '🔐',
      'کوڈ لے کر آرڈر مکمل کریں',
      'پہلے کھانا دیں، پھر گاہک سے 4 ہندسوں کا کوڈ پوچھ کر لکھیں اور ${_b(tr('Delivered'))} دبائیں۔',
      sample: GuideSample(const [], code: sampleCode, button: tr('Delivered')),
    ),
    if (onProfile)
      const GuideStep('🎉', 'شاباش! آپ تیار ہیں', 'یہ گائیڈ دوبارہ دیکھنی ہو تو یہ بٹن دبائیں۔', target: 'rider_guide')
    else
      _again('profile'),
  ];

  /// For someone who wants to list a restaurant (not logged in as an owner yet).
  static List<GuideStep> restaurant() => [
    const GuideStep(
      '🏪',
      'ریسٹورنٹ گائیڈ',
      'یہاں سیکھیں کہ اپنا ریسٹورنٹ ایپ میں کیسے لائیں۔ جس بٹن پر ہاتھ کا نشان ہو، اسے دبائیں۔',
    ),
    const GuideStep('👤', 'اکاؤنٹ کھولیں', 'سب سے پہلے نیچے یہ بٹن دبائیں۔', target: 'nav_profile', tab: 'home'),
    const GuideStep(
      '📝',
      'ریسٹورنٹ رجسٹر کریں',
      'یہاں دبا کر نام، پتا، فون نمبر، اوقات اور تصویریں ڈالیں۔ یہ مفت ہے۔',
      target: 'more_restaurant',
      tab: 'profile',
    ),
    const GuideStep(
      '⏳',
      'منظوری کا انتظار کریں',
      'ایڈمنسٹریٹر آپ کی تفصیل دیکھ کر منظور کرتا ہے۔ منظوری کے بعد ریسٹورنٹ سب گاہکوں کو نظر آتا ہے۔',
      tab: 'profile',
      sample: GuideSample(['⏳ منظوری کا انتظار ہے', '✅ منظور ہو گیا']),
    ),
    const GuideStep(
      '🔑',
      'مالک کا لاگ اِن',
      'یہاں سے لاگ اِن کریں تو ایپ آپ کے ریسٹورنٹ کی ایپ بن جاتی ہے: آرڈرز، مینو، رائیڈرز اور سیلز۔ وہاں اس کی الگ گائیڈ خود کھلے گی۔',
      target: 'more_owner',
      tab: 'profile',
    ),
    _again('profile'),
  ];

  static List<GuideStep> owner() => [
    const GuideStep(
      '👨‍🍳',
      'ریسٹورنٹ مالک کی گائیڈ',
      'آئیں، دو منٹ میں سیکھیں کہ آرڈر کیسے لینا ہے اور مینو کیسے بدلنا ہے۔ جس بٹن پر ہاتھ کا نشان ہو، اسے دبائیں۔',
      tab: 'orders',
    ),
    const GuideStep(
      '🟢',
      'آرڈر لینا شروع یا بند کریں',
      'یہ بٹن کھلا ہو تو گاہک آرڈر بھیج سکتے ہیں۔ دکان بند ہو یا رش زیادہ ہو تو اسے بند کر دیں۔',
      target: 'owner_open',
      tab: 'orders',
    ),
    GuideStep(
      '🔔',
      'نیا آرڈر آئے تو',
      'آرڈر آواز کے ساتھ آتا ہے۔ ${_b(tr('Confirm'))} دبا کر بتائیں کہ کب تک تیار ہوگا۔ نہ لے سکیں تو ${_b(tr('Can’t take it'))} دبا کر وجہ چنیں۔',
      tab: 'orders',
      sample: GuideSample(const ['🧾 نیا آرڈر', '🍔 2 × برگر', '👤 گاہک کا نام اور پتا'], button: tr('Confirm')),
    ),
    GuideStep(
      '🛵',
      'رائیڈر چنیں',
      '${_b(tr('Pick rider'))} دبا کر رائیڈر منتخب کریں۔ اسے آرڈر، پتا اور لوکیشن ایپ میں مل جاتی ہے۔',
      tab: 'orders',
      sample: GuideSample(const ['👨‍🍳 آرڈر تیار ہو رہا ہے'], button: tr('Pick rider')),
    ),
    GuideStep(
      '✅',
      'کھانا تیار ہو جائے تو',
      '${_b(tr('Mark ready'))} دبائیں۔ گاہک اور رائیڈر دونوں کو پتا چل جائے گا۔',
      tab: 'orders',
      sample: GuideSample(const ['🍔 کھانا پیک ہو گیا'], button: tr('Mark ready')),
    ),
    GuideStep(
      '🔐',
      'آرڈر مکمل کریں',
      'رائیڈر گاہک کا کوڈ لکھے تو آرڈر خود مکمل ہو جاتا ہے۔ خود دینا ہو تو ${_b(tr('Mark delivered'))} دبائیں۔ گاہک آرڈر نہ لے تو ${_b(tr('Customer didn’t take it'))} دبائیں۔',
      tab: 'orders',
      sample: GuideSample(const ['🛵 کھانا گاہک کو مل گیا'], button: tr('Mark delivered')),
    ),
    const GuideStep(
      '📖',
      'آپ کا مینو',
      'کھانے اور قیمتیں بدلنے کے لیے یہ بٹن دبائیں۔',
      target: 'owner_nav_menu',
      tab: 'orders',
    ),
    const GuideStep(
      '➕',
      'نیا کھانا یا ڈیل ڈالیں',
      'یہاں سے نام، قیمت، سائز اور تصویر کے ساتھ نیا کھانا ڈالیں۔ کئی کھانوں کو ملا کر ڈیل بھی بنا سکتے ہیں۔ پرانا کھانا بدلنا ہو تو فہرست میں اسی کو دبائیں۔',
      target: 'owner_add_dish',
      tab: 'menu',
    ),
    const GuideStep(
      '🏍️',
      'شہر کے رائیڈرز',
      'یہاں اپنے شہر کے تصدیق شدہ رائیڈرز، ان کی ریٹنگ اور فون نمبر دیکھیں۔',
      target: 'owner_nav_riders',
      tab: 'menu',
    ),
    const GuideStep(
      '🏪',
      'ریسٹورنٹ کی پروفائل',
      'باقی سب کچھ یہاں ہے۔ یہ بٹن دبائیں۔',
      target: 'owner_nav_profile',
      tab: 'riders',
    ),
    const GuideStep(
      '✏️',
      'معلومات اور تصویریں',
      'اوقات، پتا، تصویریں، کم سے کم آرڈر اور فاصلے کے حساب سے ڈیلیوری کا خرچ یہاں سے بدلیں۔',
      target: 'owner_edit',
      tab: 'profile',
    ),
    const GuideStep(
      '🏷️',
      'رعایت کے کوڈ',
      'یہاں رعایت کا کوڈ بنائیں۔ اس کے نیچے ریوارڈ کارڈ ہے، جس سے بار بار آنے والے گاہک کو انعام ملتا ہے۔',
      target: 'owner_promo',
      tab: 'profile',
    ),
    const GuideStep(
      '📊',
      'سیلز رپورٹ',
      'کل سیل، مکمل اور کینسل آرڈرز یہاں دیکھیں اور فائل بنا کر محفوظ کریں۔',
      target: 'owner_sales',
      tab: 'profile',
    ),
    const GuideStep(
      '🔔',
      'آرڈر کی اطلاع',
      'یہاں چیک کریں کہ اس فون پر نئے آرڈر کی اطلاع کھلی ہے، تاکہ کوئی آرڈر نہ رہ جائے۔',
      target: 'owner_alerts',
      tab: 'profile',
    ),
    const GuideStep(
      '🎉',
      'شاباش! آپ تیار ہیں',
      'یہ گائیڈ دوبارہ دیکھنی ہو تو یہ بٹن دبائیں۔',
      target: 'owner_guide',
      tab: 'profile',
    ),
  ];

  static List<GuideStep> admin() => [
    const GuideStep(
      '🛡️',
      'ایڈمنسٹریٹر گائیڈ',
      'آئیں، دیکھیں کہ پوری ایپ یہاں سے کیسے چلتی ہے۔ جس بٹن پر ہاتھ کا نشان ہو، اسے دبائیں۔',
      tab: 'home',
    ),
    const GuideStep(
      '📥',
      'جو کام آپ کا انتظار کر رہا ہے',
      'منظوری کے لیے نئے ریسٹورنٹس اور رائیڈرز، لاک لاگ اِن اور آرڈر کے مسئلے سب سے اوپر نظر آتے ہیں۔ جسے دبائیں گے، وہی کھلے گا۔',
      target: 'admin_waiting',
      tab: 'home',
    ),
    const GuideStep(
      '🔢',
      'ایپ کے اعداد',
      'کتنے ریسٹورنٹس، رائیڈرز، کھانے اور شہر ہیں۔ کسی خانے کو دبائیں تو اس کی فہرست کھلتی ہے۔',
      target: 'admin_numbers',
      tab: 'home',
    ),
    const GuideStep(
      '🏪',
      'ریسٹورنٹس',
      'سب ریسٹورنٹس دیکھنے کے لیے یہ بٹن دبائیں۔',
      target: 'admin_nav_restaurants',
      tab: 'home',
    ),
    GuideStep(
      '✅',
      'ریسٹورنٹ منظور کریں',
      'ریسٹورنٹ کو دبائیں، تفصیل دیکھیں، پھر ${_b(tr('Approve (show in app)'))} دبائیں۔ اس کے بعد وہ گاہکوں کو نظر آئے گا۔',
      tab: 'restaurants',
      sample: GuideSample(const ['🏪 نیا ریسٹورنٹ', '⏳ منظوری کا انتظار ہے'], button: tr('Approve (show in app)')),
    ),
    const GuideStep(
      '🛵',
      'رائیڈرز',
      'سب رائیڈرز دیکھنے کے لیے یہ بٹن دبائیں۔',
      target: 'admin_nav_riders',
      tab: 'restaurants',
    ),
    GuideStep(
      '🪪',
      'رائیڈر کی تصدیق کریں',
      'رائیڈر کو دبائیں، اس کی تفصیل دیکھیں، پھر تصدیق کریں۔ غلط رائیڈر کو یہیں سے بند بھی کر سکتے ہیں۔',
      tab: 'riders',
      sample: GuideSample(const [
        '🛵 نیا رائیڈر',
        '⏳ تصدیق کا انتظار ہے',
      ], button: tr('Verify (show publicly if rider consents)')),
    ),
    const GuideStep(
      '📰',
      'خبریں لگائیں',
      'یہاں سے خبر یا اعلان لکھیں، جو سب کو ہوم پر نظر آئے گا۔ ریسٹورنٹس کی بھیجی ہوئی ڈیلز بھی یہیں منظور ہوتی ہیں۔',
      target: 'admin_news',
      tab: 'home',
    ),
    const GuideStep(
      '🚩',
      'آرڈر کے مسئلے',
      'گاہک کسی آرڈر کی شکایت کرے تو وہ یہاں آتی ہے۔',
      target: 'admin_problems',
      tab: 'home',
    ),
    const GuideStep(
      '🚫',
      'جعلی آرڈرز',
      'جو گاہک آرڈر دے کر کھانا نہیں لیتے، وہ یہاں نظر آتے ہیں۔ انہیں یہیں سے بلاک کر سکتے ہیں۔',
      target: 'admin_fakes',
      tab: 'home',
    ),
    const GuideStep(
      '🔒',
      'لاک لاگ اِن کھولیں',
      'پانچ بار غلط پاس ورڈ لگنے سے لاگ اِن لاک ہو جاتا ہے۔ اسے یہاں سے کھولیں۔',
      target: 'admin_logins',
      tab: 'home',
    ),
    const GuideStep(
      '⚙️',
      'مزید',
      'شہر، کھانے کی قسمیں اور لاگ آؤٹ یہاں ہیں۔ یہ بٹن دبائیں۔',
      target: 'admin_nav_more',
      tab: 'home',
    ),
    const GuideStep(
      '🎉',
      'شاباش! آپ تیار ہیں',
      'یہ گائیڈ دوبارہ دیکھنی ہو تو یہ بٹن دبائیں۔',
      target: 'admin_guide',
      tab: 'more',
    ),
  ];

  static GuideStep _again(String tab) => GuideStep(
    '🎉',
    'شاباش! آپ تیار ہیں',
    'یہ گائیڈ دوبارہ دیکھنی ہو تو اکاؤنٹ میں یہ بٹن دبائیں۔ رائیڈر اور ریسٹورنٹ کی گائیڈ بھی یہیں ہے۔',
    target: 'more_guide',
    tab: tab,
  );
}
