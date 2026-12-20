import 'dart:math';

import '../core/constants.dart';
import '../core/utils/codes.dart';
import '../core/utils/format.dart';
import '../models/money.dart';
import '../models/campus_calendar.dart';
import '../models/product.dart';

/// Demo catalogue for testing and the presentation. `sold` is a starting
/// popularity so "Popular now" and the AI Budget Planner have data to use.
///
/// Barcodes use the GS1 "200" prefix, which is reserved for in-store use,
/// so they never clash with real products. Scan a real item and add it from
/// the Products screen to use real barcodes.
///
/// Each `about` text also has a Malay entry in malay.dart, so the demo
/// descriptions follow the app language. Descriptions typed by staff are
/// shown as written.
List<Product> buildSampleProducts(DateTime now) {
  DateTime inDays(int d) => DateTime(now.year, now.month, now.day + d);
  var n = 0;
  String code() => ean13('200000${(++n).toString().padLeft(6, '0')}');

  Product p(
    String name,
    String category,
    int priceSen,
    int stock, {
    required String about,
    int threshold = 5,
    int? expiresInDays,
    String? barcode,
    int sold = 0,
  }) => Product(
    barcode: barcode ?? code(),
    name: name,
    category: category,
    priceSen: priceSen,
    stock: stock,
    soldCount: sold,
    lowStockThreshold: threshold,
    expiryDate: expiresInDays == null ? null : inDays(expiresInDays),
    description: about,
    ingredients: _sampleIngredients[name],
    tags: _sampleTags[name] ?? const [],
    // A few near-expiry items start on a deal (about 40% off), so the
    // deals show straight away in the demo; a few more are occasion deals
    // (20% off during exam weeks, Christmas, CNY...).
    saveFoodPriceSen: _sampleSaveFood.contains(name)
        ? (priceSen * 0.6 / 10).round() * 10
        : _sampleOccasionDeals.containsKey(name)
        ? (priceSen * 0.8 / 10).round() * 10
        : null,
    dealOccasion: _sampleOccasionDeals[name]?.id,
  );

  return [
    // Drinks
    p(
      'Milo Can 400g',
      'Drinks',
      1850,
      25,
      expiresInDays: 300,
      sold: 40,
      about:
          'Chocolate malt drink powder. Mix 3 spoons with hot or cold water, '
          'or milk.',
    ),
    p(
      'Mineral Water 500ml',
      'Drinks',
      120,
      60,
      threshold: 12,
      expiresInDays: 365,
      sold: 320,
      about:
          'Natural mineral water in a handy bottle. Refill the bottle to cut '
          'plastic waste.',
    ),
    p(
      '100Plus Isotonic 500ml',
      'Drinks',
      280,
      30,
      threshold: 8,
      expiresInDays: 200,
      sold: 150,
      about:
          'Isotonic drink that replaces fluids and minerals after sports or a '
          'long day.',
    ),
    p(
      'Teh Tarik 3-in-1 (10 sachets)',
      'Drinks',
      1290,
      12,
      expiresInDays: 240,
      about: 'Instant milk tea with sugar and creamer. Just add hot water.',
    ),
    p(
      'Fresh Milk 1L',
      'Drinks',
      790,
      8,
      expiresInDays: 3,
      sold: 60,
      about:
          'Fresh full cream milk. Keep chilled and finish within 3 days of '
          'opening.',
    ),
    p(
      'Milo Ais (cup)',
      'Drinks',
      300,
      20,
      threshold: 6,
      expiresInDays: 0,
      barcode: 'SK-000004',
      sold: 410,
      about: 'Iced Milo made fresh at the koperasi counter.',
    ),
    // Food (short shelf life: good for Save Food)
    p(
      'White Bread Loaf',
      'Food',
      390,
      10,
      expiresInDays: 2,
      sold: 90,
      about: 'Soft white sandwich bread, great for toast or a quick breakfast.',
    ),
    p(
      'Kuih Lapis',
      'Food',
      100,
      20,
      threshold: 6,
      expiresInDays: 1,
      barcode: 'SK-000001',
      sold: 260,
      about: 'Colourful steamed layer cake, made fresh every morning.',
    ),
    p(
      'Curry Puff',
      'Food',
      120,
      15,
      threshold: 6,
      expiresInDays: 1,
      barcode: 'SK-000002',
      sold: 300,
      about: 'Crispy pastry filled with spicy potato curry.',
    ),
    p(
      'Nasi Lemak Bungkus',
      'Food',
      350,
      12,
      expiresInDays: 0,
      sold: 450,
      about:
          'Coconut rice with sambal, egg, peanuts and anchovies, wrapped to '
          'go.',
    ),
    p(
      'Tuna Sandwich',
      'Food',
      450,
      8,
      expiresInDays: 2,
      sold: 120,
      about: 'Tuna mayo with lettuce in soft bread. Keep chilled.',
    ),
    p(
      'Strawberry Yogurt Cup',
      'Food',
      250,
      9,
      expiresInDays: 3,
      sold: 70,
      about:
          'Creamy strawberry yogurt, a light snack between classes. Keep '
          'chilled.',
    ),
    // Snacks
    p(
      'Instant Noodle Snack',
      'Snacks',
      100,
      40,
      threshold: 10,
      expiresInDays: 150,
      sold: 200,
      about: 'Crunchy noodle snack you can eat straight from the pack.',
    ),
    p(
      'Potato Chips 60g',
      'Snacks',
      220,
      18,
      expiresInDays: 120,
      sold: 180,
      about: 'Thin, crispy salted potato chips.',
    ),
    p(
      'Chocolate Bar',
      'Snacks',
      350,
      4,
      expiresInDays: 180,
      sold: 110,
      about: 'Milk chocolate bar for a quick energy boost.',
    ),
    p(
      'Cream Crackers',
      'Snacks',
      420,
      14,
      expiresInDays: 210,
      sold: 50,
      about: 'Plain, crispy crackers. Good with coffee, kaya or peanut butter.',
    ),
    p(
      'Chocolate Muffin',
      'Snacks',
      250,
      6,
      expiresInDays: 1,
      sold: 80,
      about: 'Soft chocolate muffin baked fresh. Best eaten today.',
    ),
    // Stationery (no expiry)
    p(
      'A4 Paper 80gsm (500 sheets)',
      'Stationery',
      1290,
      10,
      threshold: 3,
      about: '500 sheets of white A4 paper for printing and assignments.',
    ),
    p(
      'Blue Ballpoint Pen',
      'Stationery',
      150,
      50,
      threshold: 10,
      about: 'Smooth 0.7 mm blue ballpoint pen.',
    ),
    p(
      'Exam Pad',
      'Stationery',
      300,
      3,
      about: 'Lined exam pad for tests and exams.',
    ),
    p(
      'Highlighter',
      'Stationery',
      250,
      20,
      about: 'Bright yellow highlighter for marking your notes.',
    ),
    p(
      'Correction Tape',
      'Stationery',
      380,
      0,
      about: 'Neat correction tape, no waiting for it to dry.',
    ),
    p(
      'A5 Notebook',
      'Stationery',
      450,
      15,
      about: 'A5 lined notebook, 80 pages.',
    ),
    p(
      'Pencil (loose)',
      'Stationery',
      50,
      40,
      threshold: 10,
      barcode: 'SK-000003',
      about: '2B pencil, good for exams and drawing.',
    ),
    // Others (daily items)
    p(
      'Pocket Tissue',
      'Others',
      150,
      30,
      threshold: 8,
      about: 'Soft facial tissue in a pack that fits in your pocket.',
    ),
    p(
      'Hand Sanitizer 50ml',
      'Others',
      590,
      7,
      expiresInDays: 500,
      about: '70% alcohol hand sanitizer gel in a small bottle.',
    ),
    p(
      'Face Mask (10 pcs)',
      'Others',
      890,
      6,
      about: '3-ply disposable face masks, 10 pieces.',
    ),
    p(
      'Foldable Umbrella',
      'Others',
      1500,
      2,
      threshold: 2,
      about: 'Compact foldable umbrella for sudden rain on campus.',
    ),
    // More items (added at the end so the codes above stay the same)
    p(
      'Gardenia Classic Bread',
      'Food',
      450,
      12,
      expiresInDays: 4,
      sold: 230,
      about: 'Classic soft white bread from Gardenia, a breakfast favourite.',
    ),
    p(
      'Roti Kaya (bun)',
      'Food',
      180,
      15,
      threshold: 5,
      expiresInDays: 1,
      barcode: 'SK-000005',
      sold: 210,
      about: 'Soft bun filled with sweet kaya (coconut jam).',
    ),
    p(
      'Maggi Curry Cup Noodles',
      'Food',
      280,
      30,
      expiresInDays: 200,
      sold: 380,
      about:
          'Maggi curry noodles in a cup. Add hot water, wait 3 minutes and '
          'enjoy.',
    ),
    p(
      'Indomie Mi Goreng',
      'Food',
      130,
      45,
      threshold: 10,
      sold: 350,
      about:
          'Indonesian fried noodles with sweet soy sauce and fried shallots.',
    ),
    p(
      'Chicken Curry Puff',
      'Food',
      150,
      0,
      expiresInDays: 1,
      sold: 190,
      about: 'Crispy pastry filled with chicken and potato curry.',
    ),
    p(
      'Teh Ais (cup)',
      'Drinks',
      250,
      20,
      threshold: 6,
      expiresInDays: 0,
      barcode: 'SK-000006',
      sold: 300,
      about: 'Iced milk tea made fresh at the counter.',
    ),
    p(
      'Coca-Cola Can 320ml',
      'Drinks',
      250,
      36,
      expiresInDays: 270,
      sold: 260,
      about: 'Classic Coca-Cola. Best served cold.',
    ),
    p(
      'Chocolate Milk 200ml',
      'Drinks',
      220,
      18,
      expiresInDays: 10,
      sold: 140,
      about: 'Chocolate milk drink in a small pack with a straw.',
    ),
    p(
      'Nescafe Latte Can 240ml',
      'Drinks',
      330,
      3,
      expiresInDays: 180,
      sold: 95,
      about: 'Ready-to-drink latte coffee for early classes.',
    ),
    p(
      'Twisties Cheese 60g',
      'Snacks',
      220,
      25,
      expiresInDays: 150,
      sold: 170,
      about: 'Crunchy corn snack with cheese flavour.',
    ),
    p(
      'Oreo Original 133g',
      'Snacks',
      450,
      14,
      expiresInDays: 240,
      sold: 120,
      about: 'Chocolate cookies with vanilla cream filling.',
    ),
    p(
      'Peanut Butter Biscuits',
      'Snacks',
      380,
      10,
      expiresInDays: 200,
      about: 'Crunchy biscuits with peanut butter filling.',
    ),
    p(
      'Sticky Notes (3 pads)',
      'Stationery',
      350,
      20,
      about: '3 pads of coloured sticky notes for reminders and bookmarks.',
    ),
    p(
      'Scientific Calculator',
      'Stationery',
      4590,
      4,
      threshold: 2,
      sold: 25,
      about: 'Scientific calculator for maths, engineering and statistics.',
    ),
    p(
      'Scented Candle (Vanilla)',
      'Others',
      890,
      8,
      threshold: 3,
      sold: 30,
      about: 'Vanilla scented candle to make your room calm and cosy.',
    ),
    p(
      'Tealight Candles (10 pcs)',
      'Others',
      590,
      12,
      sold: 45,
      about: 'Small unscented tealight candles, about 4 hours each.',
    ),
    p(
      'AA Batteries (4 pcs)',
      'Others',
      1190,
      9,
      sold: 40,
      about: 'Alkaline AA batteries for calculators, mice and remotes.',
    ),
    p(
      'Toothpaste 100g',
      'Others',
      650,
      11,
      expiresInDays: 600,
      about: 'Fluoride toothpaste for fresh breath and strong teeth.',
    ),
    // Not food: study, hostel and phone items, so the AI can plan a
    // shopping list too ("pen and shampoo under RM15")
    p(
      'Black Ballpoint Pens (3 pcs)',
      'Stationery',
      350,
      30,
      threshold: 8,
      sold: 140,
      about: 'Pack of 3 smooth 0.5 mm black ballpoint pens.',
    ),
    p(
      'Mechanical Pencil 0.5mm',
      'Stationery',
      450,
      20,
      sold: 60,
      about: 'Refillable 0.5 mm mechanical pencil with a soft grip.',
    ),
    p(
      'Eraser',
      'Stationery',
      80,
      40,
      threshold: 10,
      sold: 90,
      about: 'Soft eraser that rubs out pencil cleanly.',
    ),
    p(
      'Ruler 30cm',
      'Stationery',
      150,
      25,
      sold: 45,
      about: '30 cm plastic ruler with cm and inch marks.',
    ),
    p(
      'Glue Stick',
      'Stationery',
      290,
      20,
      sold: 50,
      about: 'Non-toxic glue stick for paper, card and posters.',
    ),
    p(
      'Stapler',
      'Stationery',
      890,
      8,
      threshold: 3,
      sold: 20,
      about: 'Small stapler with a box of 1000 staples.',
    ),
    p(
      'Clear Holder File (20 pockets)',
      'Stationery',
      490,
      15,
      sold: 55,
      about:
          'A4 clear holder with 20 pockets to keep notes and assignments '
          'neat.',
    ),
    p(
      'USB Flash Drive 32GB',
      'Stationery',
      2290,
      10,
      threshold: 3,
      sold: 35,
      about: '32 GB USB pen drive for assignments, slides and printing.',
    ),
    p(
      'Marker Pens (4 colours)',
      'Stationery',
      690,
      12,
      sold: 30,
      about: '4 bright marker pens for posters, mind maps and presentations.',
    ),
    p(
      'Scissors',
      'Stationery',
      390,
      10,
      threshold: 3,
      sold: 25,
      about: 'Sharp 17 cm scissors with comfortable handles.',
    ),
    p(
      'Shampoo 170ml',
      'Others',
      990,
      10,
      threshold: 3,
      expiresInDays: 720,
      sold: 40,
      about: 'Gentle daily shampoo for clean, fresh hair.',
    ),
    p(
      'Body Wash 250ml',
      'Others',
      850,
      10,
      threshold: 3,
      expiresInDays: 720,
      sold: 38,
      about: 'Refreshing body wash for your daily shower.',
    ),
    p(
      'Toothbrush',
      'Others',
      350,
      15,
      sold: 45,
      about: 'Soft toothbrush, gentle on the gums.',
    ),
    p(
      'Laundry Pods (15 pcs)',
      'Others',
      990,
      8,
      threshold: 3,
      sold: 42,
      about: 'Laundry detergent pods: one pod per wash, no measuring.',
    ),
    p(
      'Dishwashing Liquid 400ml',
      'Others',
      390,
      10,
      sold: 30,
      about: 'Lime dishwashing liquid that cuts grease on plates and cups.',
    ),
    p(
      'Mosquito Repellent Spray',
      'Others',
      890,
      8,
      threshold: 3,
      expiresInDays: 900,
      sold: 33,
      about:
          'Insect repellent spray that keeps mosquitoes away for up to 6 '
          'hours.',
    ),
    p(
      'USB-C Charging Cable 1m',
      'Others',
      1290,
      12,
      threshold: 3,
      sold: 48,
      about:
          '1 m USB-C cable for charging and data, fits most Android '
          'phones.',
    ),
    p(
      'Earphones with Mic',
      'Others',
      1590,
      10,
      threshold: 3,
      sold: 36,
      about: 'Wired earphones with a mic for online classes, calls and music.',
    ),
    p(
      'Power Bank 10000mAh',
      'Others',
      5900,
      5,
      threshold: 2,
      sold: 18,
      about: '10000 mAh power bank that charges a phone about 2 times.',
    ),
    p(
      'Extension Socket (3-way)',
      'Others',
      1890,
      6,
      threshold: 2,
      sold: 22,
      about: '3-way extension socket with a 2 m cable and a safety switch.',
    ),
    p(
      'Clothes Hangers (10 pcs)',
      'Others',
      590,
      10,
      threshold: 3,
      sold: 26,
      about: '10 strong hangers for your hostel wardrobe.',
    ),
    p(
      'Plasters (20 pcs)',
      'Others',
      320,
      15,
      sold: 28,
      about: 'Waterproof plasters for small cuts and blisters.',
    ),
    p(
      'Sanitary Pads (10 pcs)',
      'Others',
      590,
      12,
      sold: 40,
      about: 'Soft, thin day pads with wings, 10 pieces.',
    ),
    p(
      'Reusable Water Bottle 500ml',
      'Others',
      1290,
      10,
      threshold: 3,
      sold: 34,
      about:
          'BPA-free 500 ml bottle. Refill it on campus and skip plastic '
          'bottles.',
    ),
    p(
      'Reusable Tote Bag',
      'Others',
      490,
      15,
      sold: 30,
      about:
          'Strong cotton tote bag for your shopping, instead of plastic '
          'bags.',
    ),
    p(
      'Lanyard with Card Holder',
      'Others',
      500,
      20,
      sold: 50,
      about: 'Lanyard with a clear holder for your UTS student card.',
    ),
    // More food, drinks and snacks students buy every day
    p(
      'Ribena Blackcurrant 330ml',
      'Drinks',
      320,
      20,
      expiresInDays: 200,
      sold: 85,
      about: 'Blackcurrant juice drink, rich in vitamin C.',
    ),
    p(
      "Yeo's Chrysanthemum Tea 250ml",
      'Drinks',
      180,
      24,
      expiresInDays: 240,
      sold: 110,
      about: 'Light, cooling chrysanthemum tea in a pack.',
    ),
    p(
      'Pokka Green Tea 500ml',
      'Drinks',
      350,
      18,
      expiresInDays: 300,
      sold: 70,
      about: 'Japanese-style green tea, lightly sweetened.',
    ),
    p(
      'F&N Orange 325ml',
      'Drinks',
      220,
      24,
      expiresInDays: 240,
      sold: 120,
      about: 'Fizzy orange soft drink. Best served cold.',
    ),
    p(
      'Vitagen Original (5 bottles)',
      'Drinks',
      520,
      10,
      expiresInDays: 14,
      sold: 60,
      about: 'Cultured milk drink with live cultures, 5 small bottles.',
    ),
    p(
      'Dutch Lady Strawberry Milk 200ml',
      'Drinks',
      220,
      18,
      expiresInDays: 30,
      sold: 90,
      about: 'Strawberry flavoured milk drink with a straw.',
    ),
    p(
      'Old Town White Coffee (15 sachets)',
      'Drinks',
      1690,
      8,
      expiresInDays: 360,
      sold: 40,
      about: 'Ipoh-style 3-in-1 white coffee: smooth, creamy and sweet.',
    ),
    p(
      'Boh Tea (25 bags)',
      'Drinks',
      650,
      10,
      expiresInDays: 540,
      sold: 35,
      about: 'Cameron Highlands black tea bags. Add hot water and milk.',
    ),
    p(
      'KitKat 4 Finger',
      'Snacks',
      290,
      20,
      expiresInDays: 240,
      sold: 130,
      about: 'Crispy wafer fingers covered in milk chocolate.',
    ),
    p(
      'Pocky Chocolate',
      'Snacks',
      450,
      16,
      expiresInDays: 300,
      sold: 75,
      about: 'Biscuit sticks dipped in chocolate.',
    ),
    p(
      'Mentos Mint Roll',
      'Snacks',
      150,
      30,
      expiresInDays: 540,
      sold: 95,
      about: 'Chewy mint sweets in a roll.',
    ),
    p(
      'Chipsmore Original',
      'Snacks',
      420,
      14,
      expiresInDays: 240,
      sold: 85,
      about: 'Crunchy cookies packed with chocolate chips.',
    ),
    p(
      'Pringles Original 107g',
      'Snacks',
      790,
      10,
      expiresInDays: 300,
      sold: 55,
      about: 'Stackable potato crisps with a light salty taste.',
    ),
    p(
      'Gardenia Twiggies Chocolate',
      'Snacks',
      120,
      25,
      expiresInDays: 10,
      sold: 140,
      about: 'Soft cake roll with chocolate cream, a quick bite.',
    ),
    p(
      'Kinder Bueno',
      'Snacks',
      490,
      12,
      expiresInDays: 180,
      sold: 50,
      about: 'Crispy wafer with hazelnut cream, covered in milk chocolate.',
    ),
    p(
      'Super Ring Cheese',
      'Snacks',
      150,
      30,
      expiresInDays: 180,
      sold: 100,
      about: 'Crunchy cheese-flavoured corn rings.',
    ),
    p(
      'Oat Krunch (8 packs)',
      'Snacks',
      690,
      12,
      expiresInDays: 300,
      sold: 65,
      about: 'Oat biscuits in small packs, a lighter snack.',
    ),
    p(
      'Mee Goreng Mamak',
      'Food',
      550,
      10,
      expiresInDays: 0,
      sold: 220,
      about: 'Spicy fried yellow noodles with egg, tofu and vegetables.',
    ),
    p(
      'Nasi Goreng Kampung',
      'Food',
      550,
      10,
      expiresInDays: 0,
      sold: 240,
      about: 'Village-style fried rice with anchovies and kangkung.',
    ),
    p(
      'Chicken Rice',
      'Food',
      600,
      10,
      expiresInDays: 0,
      sold: 260,
      about: 'Steamed chicken with fragrant rice, chilli sauce and soup.',
    ),
    p(
      'Roti Canai with Dhal',
      'Food',
      250,
      12,
      expiresInDays: 0,
      sold: 230,
      about: 'Flaky flatbread with a side of dhal curry.',
    ),
    p(
      'Egg Sandwich',
      'Food',
      350,
      8,
      expiresInDays: 1,
      sold: 95,
      about: 'Egg mayo sandwich in soft white bread.',
    ),
    p(
      'Banana (per piece)',
      'Food',
      80,
      30,
      expiresInDays: 4,
      sold: 150,
      about: 'Fresh local banana, a quick healthy snack.',
    ),
    p(
      'Red Apple',
      'Food',
      150,
      24,
      expiresInDays: 10,
      sold: 110,
      about: 'Crisp, sweet red apple.',
    ),
    p(
      'Onde-onde (5 pcs)',
      'Food',
      200,
      12,
      expiresInDays: 1,
      sold: 120,
      about: 'Pandan rice balls with palm sugar inside, rolled in coconut.',
    ),
    p(
      'Pau Kacang Merah',
      'Food',
      180,
      15,
      expiresInDays: 2,
      sold: 130,
      about: 'Soft steamed bun filled with sweet red bean paste.',
    ),
    p(
      'Kuih Seri Muka',
      'Food',
      150,
      15,
      expiresInDays: 1,
      sold: 100,
      about: 'Layered glutinous rice and pandan custard.',
    ),
  ];
}

/// Demo ingredients for the food, drinks and snacks, so "no spicy" or "no
/// peanuts" in the AI Budget Planner has something to check. Simplified
/// for the demo, not copied from real packs.
const _sampleIngredients = <String, String>{
  // Drinks
  'Milo Can 400g':
      'Malt extract (barley), milk powder, sugar, cocoa powder, palm oil, '
      'vitamins and minerals.',
  'Mineral Water 500ml': 'Natural mineral water.',
  '100Plus Isotonic 500ml':
      'Carbonated water, sugar, citric acid, sodium citrate, potassium '
      'chloride, flavouring.',
  'Teh Tarik 3-in-1 (10 sachets)':
      'Sugar, creamer (glucose syrup, palm oil), milk powder, instant tea.',
  'Fresh Milk 1L': 'Fresh full cream milk (100% from cows).',
  'Milo Ais (cup)':
      'Milo (malt extract from barley, milk powder, cocoa), sweetened '
      'condensed milk, ice.',
  'Teh Ais (cup)':
      'Tea, evaporated milk, sweetened condensed milk, sugar, ice.',
  'Coca-Cola Can 320ml':
      'Carbonated water, sugar, caramel colour, phosphoric acid, natural '
      'flavourings, caffeine.',
  'Chocolate Milk 200ml': 'Milk, sugar, cocoa powder, stabiliser.',
  'Nescafe Latte Can 240ml':
      'Water, milk, sugar, coffee, emulsifier, stabiliser.',
  // Food
  'White Bread Loaf':
      'Wheat flour, water, sugar, yeast, palm oil, salt, emulsifier.',
  'Kuih Lapis':
      'Rice flour, tapioca flour, coconut milk, sugar, pandan, food colouring.',
  'Curry Puff':
      'Pastry (wheat flour, margarine, water), potato, onion, curry powder, '
      'chilli, salt.',
  'Nasi Lemak Bungkus':
      'Rice cooked in coconut milk, sambal (chilli, onion, anchovies, '
      'sugar), boiled egg, fried peanuts, cucumber.',
  'Tuna Sandwich':
      'Bread (wheat flour, water, yeast, sugar), tuna, mayonnaise (soybean '
      'oil, egg yolk, vinegar), lettuce, black pepper.',
  'Strawberry Yogurt Cup':
      'Yogurt (milk, live cultures), sugar, strawberry pieces, stabiliser.',
  'Gardenia Classic Bread':
      'Wheat flour, water, sugar, yeast, vegetable oil, milk powder, salt.',
  'Roti Kaya (bun)':
      'Bun (wheat flour, sugar, yeast, butter, egg), kaya (coconut milk, '
      'egg, sugar, pandan).',
  'Maggi Curry Cup Noodles':
      'Noodles (wheat flour, palm oil, salt), seasoning (salt, sugar, curry '
      'powder, chilli powder, onion, garlic, chicken flavour).',
  'Indomie Mi Goreng':
      'Noodles (wheat flour, palm oil, salt), sweet soy sauce (sugar, '
      'soybean, wheat), chilli sauce, garlic, fried shallots.',
  'Chicken Curry Puff':
      'Pastry (wheat flour, margarine, water), chicken, potato, onion, '
      'curry powder, chilli, salt.',
  // Snacks
  'Instant Noodle Snack':
      'Noodles (wheat flour, palm oil, salt), seasoning (sugar, salt, '
      'chilli powder, chicken flavour).',
  'Potato Chips 60g': 'Potatoes, palm oil, salt.',
  'Chocolate Bar':
      'Milk chocolate (sugar, cocoa butter, milk powder, cocoa mass, soy '
      'lecithin). May contain peanuts.',
  'Cream Crackers': 'Wheat flour, palm oil, salt, yeast, raising agent.',
  'Chocolate Muffin':
      'Wheat flour, sugar, egg, palm oil, milk, cocoa powder, chocolate '
      'chips, raising agent.',
  'Twisties Cheese 60g':
      'Corn, palm oil, cheese powder (milk), salt, flavour enhancer (MSG).',
  'Oreo Original 133g':
      'Wheat flour, sugar, palm oil, cocoa powder, glucose syrup, raising '
      'agents, salt, soy lecithin, flavouring.',
  'Peanut Butter Biscuits':
      'Wheat flour, sugar, peanut butter (peanuts, salt), palm oil, raising '
      'agent.',
  'Ribena Blackcurrant 330ml': 'Water, sugar, blackcurrant juice concentrate (5%), citric acid, vitamin C, flavouring.',
  "Yeo's Chrysanthemum Tea 250ml":
      'Water, sugar, chrysanthemum flower extract.',
  'Pokka Green Tea 500ml': 'Water, sugar, green tea extract, vitamin C.',
  'F&N Orange 325ml': 'Carbonated water, sugar, orange juice concentrate, citric acid, colour, flavouring.',
  'Vitagen Original (5 bottles)':
      'Water, sugar, skimmed milk powder, live cultures (Lactobacillus).',
  'Dutch Lady Strawberry Milk 200ml': 'Fresh milk, water, sugar, milk powder, stabiliser, strawberry flavouring, colour.',
  'Old Town White Coffee (15 sachets)': 'Sugar, non-dairy creamer (glucose syrup, palm oil), instant coffee, milk powder.',
  'Boh Tea (25 bags)': 'Black tea (100%).',
  'KitKat 4 Finger': 'Sugar, wheat flour, cocoa butter, milk powder, cocoa mass, palm oil, soy lecithin, raising agent.',
  'Pocky Chocolate': 'Wheat flour, sugar, cocoa mass, palm oil, milk powder, butter, salt, soy lecithin.',
  'Mentos Mint Roll': 'Sugar, glucose syrup, hydrogenated coconut oil, rice starch, gum arabic, peppermint oil.',
  'Chipsmore Original': 'Wheat flour, chocolate chips (sugar, cocoa mass, cocoa butter), sugar, palm oil, raising agent, salt.',
  'Pringles Original 107g': 'Dried potatoes, vegetable oil, rice flour, wheat starch, maltodextrin, emulsifier, salt.',
  'Gardenia Twiggies Chocolate': 'Wheat flour, sugar, egg, palm oil, cocoa powder, milk powder, emulsifier, raising agent.',
  'Kinder Bueno': 'Milk chocolate (sugar, cocoa butter, milk powder, cocoa mass), wheat flour, palm oil, hazelnuts, milk powder.',
  'Super Ring Cheese':
      'Corn grits, palm oil, cheese powder (milk), salt, flavour enhancer.',
  'Oat Krunch (8 packs)': 'Oats, wheat flour, sugar, palm oil, honey, milk powder, raising agent, salt.',
  'Mee Goreng Mamak': 'Yellow noodles (wheat flour, egg), egg, tofu, cabbage, chilli paste, soy sauce, onion, garlic.',
  'Nasi Goreng Kampung':
      'Rice, anchovies, kangkung, egg, chilli, shallots, garlic, soy sauce.',
  'Chicken Rice': 'Rice, chicken, chicken stock, garlic, ginger, cucumber, chilli sauce, soy sauce.',
  'Roti Canai with Dhal':
      'Wheat flour, ghee, egg, salt, lentils, curry powder, onion, chilli.',
  'Egg Sandwich': 'Bread (wheat flour, water, yeast, sugar), egg, mayonnaise (soybean oil, egg yolk), black pepper.',
  'Banana (per piece)': 'Banana.',
  'Red Apple': 'Apple.',
  'Onde-onde (5 pcs)': 'Glutinous rice flour, pandan, palm sugar (gula melaka), grated coconut, salt.',
  'Pau Kacang Merah': 'Wheat flour, sugar, yeast, red bean, palm oil, salt.',
  'Kuih Seri Muka': 'Glutinous rice, coconut milk, egg, sugar, pandan, salt.',
};

/// Demo tags: words students type that are not in the product names, so
/// "something for energy" or "nak sarapan" find these items.
const _sampleTags = <String, List<String>>{
  'Milo Can 400g': ['energy', 'tenaga', 'breakfast', 'sarapan'],
  'Milo Ais (cup)': ['energy', 'tenaga'],
  'Nescafe Latte Can 240ml': [
    'energy', 'tenaga', 'awake', 'mengantuk', 'exam', 'peperiksaan', //
  ],
  'Teh Tarik 3-in-1 (10 sachets)': ['awake', 'mengantuk', 'breakfast'],
  '100Plus Isotonic 500ml': ['sports', 'sukan', 'energy', 'tenaga'],
  'Mineral Water 500ml': ['sports', 'sukan'],
  'Chocolate Bar': ['energy', 'tenaga'],
  'White Bread Loaf': ['breakfast', 'sarapan'],
  'Gardenia Classic Bread': ['breakfast', 'sarapan'],
  'Roti Kaya (bun)': ['breakfast', 'sarapan'],
  'Nasi Lemak Bungkus': ['breakfast', 'sarapan', 'filling', 'kenyang'],
  'Strawberry Yogurt Cup': ['light', 'ringan'],
  'Scientific Calculator': ['exam', 'peperiksaan'],
  'Pencil (loose)': ['exam', 'peperiksaan'],
  'Foldable Umbrella': ['rain', 'hujan'],
  // Not food: what the item is for, in English and Malay
  'Black Ballpoint Pens (3 pcs)': ['exam', 'peperiksaan', 'write'],
  'Mechanical Pencil 0.5mm': ['exam', 'peperiksaan', 'drawing', 'lukis'],
  'Eraser': ['exam', 'peperiksaan', 'pemadam'],
  'Ruler 30cm': ['drawing', 'lukis', 'pembaris'],
  'Glue Stick': ['assignment', 'tugasan', 'project', 'projek', 'gam'],
  'Stapler': ['assignment', 'tugasan'],
  'Clear Holder File (20 pockets)': ['assignment', 'tugasan', 'fail', 'nota'],
  'USB Flash Drive 32GB': [
    'assignment', 'tugasan', 'presentation', 'pendrive', 'thumbdrive', //
  ],
  'Marker Pens (4 colours)': ['presentation', 'poster', 'project', 'projek'],
  'Scissors': ['project', 'projek', 'gunting'],
  'Shampoo 170ml': ['hostel', 'mandi', 'toiletries', 'syampu', 'rambut'],
  'Body Wash 250ml': ['hostel', 'mandi', 'toiletries', 'sabun', 'soap'],
  'Toothbrush': ['hostel', 'mandi', 'toiletries', 'gigi', 'teeth'],
  'Toothpaste 100g': ['hostel', 'mandi', 'toiletries', 'gigi', 'teeth'],
  'Laundry Pods (15 pcs)': ['hostel', 'laundry', 'dobi', 'basuh', 'baju'],
  'Dishwashing Liquid 400ml': ['hostel', 'pinggan', 'dishes', 'cuci'],
  'Mosquito Repellent Spray': ['hostel', 'nyamuk', 'mosquito', 'serangga'],
  'USB-C Charging Cable 1m': ['phone', 'telefon', 'charger', 'cas', 'kabel'],
  'Earphones with Mic': ['phone', 'telefon', 'online', 'music', 'lagu'],
  'Power Bank 10000mAh': ['phone', 'telefon', 'charger', 'cas', 'bateri'],
  'Extension Socket (3-way)': ['hostel', 'plug', 'palam', 'soket', 'charger'],
  'Clothes Hangers (10 pcs)': ['hostel', 'baju', 'penyangkut'],
  'Plasters (20 pcs)': ['luka', 'wound', 'cut', 'blister'],
  'Sanitary Pads (10 pcs)': ['period', 'haid', 'pads'],
  'Reusable Water Bottle 500ml': ['eco', 'refill', 'botol', 'sports', 'sukan'],
  'Reusable Tote Bag': ['eco', 'beg', 'shopping'],
  'Lanyard with Card Holder': ['uts', 'card', 'kad', 'matric', 'matrik'],
  'Pocket Tissue': ['tisu', 'toiletries'],
  'AA Batteries (4 pcs)': ['bateri', 'battery'],
  'Hand Sanitizer 50ml': ['toiletries'],
  'Ribena Blackcurrant 330ml': ['juice', 'jus', 'fruit', 'buah'],
  "Yeo's Chrysanthemum Tea 250ml": ['herbal', 'cooling'],
  'Pokka Green Tea 500ml': ['healthy', 'sihat'],
  'F&N Orange 325ml': ['fizzy', 'soda', 'cold'],
  'Vitagen Original (5 bottles)': ['healthy', 'sihat', 'probiotic'],
  'Dutch Lady Strawberry Milk 200ml': ['breakfast', 'sarapan'],
  'Old Town White Coffee (15 sachets)': [
    'awake',
    'mengantuk',
    'exam',
    'peperiksaan',
    'energy',
  ],
  'Boh Tea (25 bags)': ['breakfast', 'hostel'],
  'KitKat 4 Finger': ['energy', 'tenaga'],
  'Pocky Chocolate': ['sharing', 'kongsi'],
  'Mentos Mint Roll': ['mint', 'exam', 'peperiksaan'],
  'Chipsmore Original': ['cookies', 'biskut'],
  'Pringles Original 107g': ['sharing', 'kongsi'],
  'Gardenia Twiggies Chocolate': ['breakfast', 'sarapan', 'cake', 'kek'],
  'Kinder Bueno': ['treat'],
  'Super Ring Cheese': ['cheese', 'keju'],
  'Oat Krunch (8 packs)': ['healthy', 'sihat', 'breakfast', 'sarapan'],
  'Mee Goreng Mamak': ['lunch', 'dinner'],
  'Nasi Goreng Kampung': ['lunch', 'dinner', 'filling', 'kenyang'],
  'Chicken Rice': ['lunch', 'dinner', 'filling', 'kenyang'],
  'Roti Canai with Dhal': ['breakfast', 'sarapan'],
  'Egg Sandwich': ['breakfast', 'sarapan', 'light', 'ringan'],
  'Banana (per piece)': [
    'healthy',
    'sihat',
    'fruit',
    'buah',
    'energy',
    'tenaga',
  ],
  'Red Apple': ['healthy', 'sihat', 'fruit', 'buah'],
  'Onde-onde (5 pcs)': ['kuih'],
  'Pau Kacang Merah': ['breakfast', 'sarapan', 'bun'],
  'Kuih Seri Muka': ['kuih'],
};

/// Demo cost price (what the koperasi pays the supplier): about 70% of the
/// selling price, rounded to 10 sen.
int sampleCostSen(Product p) => (p.priceSen * 0.7 / 10).round() * 10;

/// Demo history for the Money screen, the week comparison and the restock
/// plan: 8 weeks of closed days before [today], with a semester break, an
/// exam week and an event week marked in the Campus calendar, and an exam
/// week coming up next week. Sales follow each product's popularity and the
/// kind of week (exam weeks sell more drinks, snacks and stationery; the
/// semester break sells little). The same numbers every time (fixed seed).
({List<DayClosing> closings, Map<String, String> weekTypes}) buildSampleHistory(
  DateTime today,
  List<Product> products,
  String staffId,
) {
  final monday = weekStart(today);
  String week(int offset) =>
      dayId(DateTime(monday.year, monday.month, monday.day + 7 * offset));
  final weekTypes = {
    week(-6): WeekType.semesterBreak,
    week(-3): WeekType.exam,
    week(-1): WeekType.event,
    week(1): WeekType.exam,
  };

  double boost(String type, String category) => switch (type) {
    WeekType.exam => switch (category) {
      'Drinks' => 1.6,
      'Snacks' => 1.5,
      'Stationery' => 1.8,
      'Food' => 1.3,
      _ => 1.0,
    },
    WeekType.semesterBreak => 0.25,
    WeekType.event => category == 'Others' ? 1.0 : 1.4,
    _ => 1.0,
  };

  final random = Random(2026);
  final closings = <DayClosing>[];
  var index = 0;
  for (var d = 56; d >= 1; d--) {
    final day = DateTime(today.year, today.month, today.day - d);
    if (!AppRules.openWeekdays.contains(day.weekday)) continue;
    final type = weekTypeOf(day, weekTypes);
    final lines = <String, ClosingLine>{};
    var sales = 0, cost = 0, count = 0;
    for (final p in products) {
      final perDay = max(p.soldCount, 10) / 30;
      final u =
          (perDay * boost(type, p.category) * (0.75 + random.nextDouble() / 2))
              .round();
      if (u <= 0) continue;
      lines[p.barcode] = ClosingLine(
        name: p.name,
        units: u,
        salesSen: u * p.priceSen,
        costSen: u * sampleCostSen(p),
      );
      sales += u * p.priceSen;
      cost += u * sampleCostSen(p);
      count += u;
    }
    final qr = (sales * 0.35 / 10).round() * 10;
    final card = (sales * 0.08 / 10).round() * 10;
    const float = 5000;
    // A few days where the drawer did not match, to show the warnings.
    final difference = switch (index) {
      9 => -240,
      23 => 100,
      31 => -150,
      _ => 0,
    };
    closings.add(
      DayClosing(
        day: day,
        salesSen: sales,
        cashSen: sales - qr - card,
        qrSen: qr,
        cardSen: card,
        costSen: cost,
        profitSen: sales - cost,
        orderCount: max(1, (count / 2.2).round()),
        wasteSen: random.nextInt(5) * 70,
        saveFoodSen: random.nextInt(6) * 100,
        floatSen: float,
        countedSen: float + sales - qr - card + difference,
        products: lines,
        closedBy: staffId,
        closedAt: DateTime(
          day.year,
          day.month,
          day.day,
          18,
          5 + random.nextInt(20),
        ),
        sample: true,
      ),
    );
    index++;
  }
  return (closings: closings, weekTypes: weekTypes);
}

/// Near-expiry samples that start as Save Food deals.
const _sampleSaveFood = {'Curry Puff', 'White Bread Loaf', 'Chocolate Muffin'};

/// Demo deals for an occasion: on only during its dates.
const _sampleOccasionDeals = {
  'Nescafe Latte Can 240ml': Occasion.exams,
  'Old Town White Coffee (15 sachets)': Occasion.exams,
  'Kinder Bueno': Occasion.christmas,
  'Pocky Chocolate': Occasion.christmas,
  'Oreo Original 133g': Occasion.chineseNewYear,
  'Ribena Blackcurrant 330ml': Occasion.chineseNewYear,
  'Kuih Lapis': Occasion.hariRaya,
  'Teh Tarik 3-in-1 (10 sachets)': Occasion.hariRaya,
  'Onde-onde (5 pcs)': Occasion.gawai,
  'Kuih Seri Muka': Occasion.deepavali,
};

/// Which cut-out version the demo photos are (2: re-cut with BiRefNet,
/// fewer missing pieces). Loading the samples again swaps older demo
/// photos for these.
const samplePhotoRevision = 2;

/// Sample products with a real photo in `assets/sample_photos/` (the
/// background removed; see CREDITS.md there): name -> file name.
const sampleProductPhotos = <String, String>{
  'Milo Can 400g': 'milo_can_400g',
  'Mineral Water 500ml': 'mineral_water_500ml',
  '100Plus Isotonic 500ml': '100plus_isotonic_500ml',
  'Teh Tarik 3-in-1 (10 sachets)': 'teh_tarik_3_in_1_10_sachets',
  'Fresh Milk 1L': 'fresh_milk_1l',
  'White Bread Loaf': 'white_bread_loaf',
  'Strawberry Yogurt Cup': 'strawberry_yogurt_cup',
  'Instant Noodle Snack': 'instant_noodle_snack',
  'Potato Chips 60g': 'potato_chips_60g',
  'Chocolate Bar': 'chocolate_bar',
  'Cream Crackers': 'cream_crackers',
  'Gardenia Classic Bread': 'gardenia_classic_bread',
  'Maggi Curry Cup Noodles': 'maggi_curry_cup_noodles',
  'Indomie Mi Goreng': 'indomie_mi_goreng',
  'Coca-Cola Can 320ml': 'coca_cola_can_320ml',
  'Chocolate Milk 200ml': 'chocolate_milk_200ml',
  'Nescafe Latte Can 240ml': 'nescafe_latte_can_240ml',
  'Twisties Cheese 60g': 'twisties_cheese_60g',
  'Oreo Original 133g': 'oreo_original_133g',
  'Peanut Butter Biscuits': 'peanut_butter_biscuits',
  'Milo Ais (cup)': 'milo_ais_cup',
  'Kuih Lapis': 'kuih_lapis',
  'Curry Puff': 'curry_puff',
  'Nasi Lemak Bungkus': 'nasi_lemak_bungkus',
  'Tuna Sandwich': 'tuna_sandwich',
  'Chocolate Muffin': 'chocolate_muffin',
  'A4 Paper 80gsm (500 sheets)': 'a4_paper_80gsm_500_sheets',
  'Exam Pad': 'exam_pad',
  'Highlighter': 'highlighter',
  'Correction Tape': 'correction_tape',
  'A5 Notebook': 'a5_notebook',
  'Pocket Tissue': 'pocket_tissue',
  'Foldable Umbrella': 'foldable_umbrella',
  'Chicken Curry Puff': 'chicken_curry_puff',
  'Teh Ais (cup)': 'teh_ais_cup',
  'Sticky Notes (3 pads)': 'sticky_notes_3_pads',
  'Scientific Calculator': 'scientific_calculator',
  'AA Batteries (4 pcs)': 'aa_batteries_4_pcs',
  'Black Ballpoint Pens (3 pcs)': 'black_ballpoint_pens_3_pcs',
  'Mechanical Pencil 0.5mm': 'mechanical_pencil_0_5mm',
  'Eraser': 'eraser',
  'Ruler 30cm': 'ruler_30cm',
  'Glue Stick': 'glue_stick',
  'Stapler': 'stapler',
  'Clear Holder File (20 pockets)': 'clear_holder_file_20_pockets',
  'USB Flash Drive 32GB': 'usb_flash_drive_32gb',
  'Marker Pens (4 colours)': 'marker_pens_4_colours',
  'Scissors': 'scissors',
  'Shampoo 170ml': 'shampoo_170ml',
  'Body Wash 250ml': 'body_wash_250ml',
  'Toothbrush': 'toothbrush',
  'Laundry Pods (15 pcs)': 'laundry_pods_15_pcs',
  'Dishwashing Liquid 400ml': 'dishwashing_liquid_400ml',
  'Mosquito Repellent Spray': 'mosquito_repellent_spray',
  'USB-C Charging Cable 1m': 'usb_c_charging_cable_1m',
  'Earphones with Mic': 'earphones_with_mic',
  'Extension Socket (3-way)': 'extension_socket_3_way',
  'Clothes Hangers (10 pcs)': 'clothes_hangers_10_pcs',
  'Sanitary Pads (10 pcs)': 'sanitary_pads_10_pcs',
  'Reusable Water Bottle 500ml': 'reusable_water_bottle_500ml',
  'Lanyard with Card Holder': 'lanyard_with_card_holder',
  'Ribena Blackcurrant 330ml': 'ribena_blackcurrant_330ml',
  'Pokka Green Tea 500ml': 'pokka_green_tea_500ml',
  'F&N Orange 325ml': 'f_n_orange_325ml',
  'Dutch Lady Strawberry Milk 200ml': 'dutch_lady_strawberry_milk_200ml',
  'Old Town White Coffee (15 sachets)': 'old_town_white_coffee_15_sachets',
  'KitKat 4 Finger': 'kitkat_4_finger',
  'Pocky Chocolate': 'pocky_chocolate',
  'Mentos Mint Roll': 'mentos_mint_roll',
  'Pringles Original 107g': 'pringles_original_107g',
  'Gardenia Twiggies Chocolate': 'gardenia_twiggies_chocolate',
  'Kinder Bueno': 'kinder_bueno',
  'Super Ring Cheese': 'super_ring_cheese',
  'Oat Krunch (8 packs)': 'oat_krunch_8_packs',
  'Mee Goreng Mamak': 'mee_goreng_mamak',
  'Nasi Goreng Kampung': 'nasi_goreng_kampung',
  'Chicken Rice': 'chicken_rice',
  'Roti Canai with Dhal': 'roti_canai_with_dhal',
  'Egg Sandwich': 'egg_sandwich',
  'Red Apple': 'red_apple',
  'Onde-onde (5 pcs)': 'onde_onde_5_pcs',
  'Pau Kacang Merah': 'pau_kacang_merah',
  'Kuih Seri Muka': 'kuih_seri_muka',
};
