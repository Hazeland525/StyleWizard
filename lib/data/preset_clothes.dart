// Preset clothing dataset for Style Wizard.
//
// HOW TO ADD YOUR IMAGES:
///   1. Drop JPEG/PNG files into:  assets/clothes/
///   2. Name them to match the [assetPath] field below (e.g. dress_red_midi.jpg)
///   3. Run `flutter pub get` — Flutter will pick them up automatically
///      (the folder is already declared in pubspec.yaml)
///
// MATCHING: When the detection model returns a label like "navy blue pleated
// skirt", the app searches [tags] for keyword overlap to find the best preset.
// The more specific your tags, the better the match.

class PresetItem {
  final String id;

  /// Human-readable display name shown in closet & try-on UI
  final String name;

  /// Broad clothing category used for conflict resolution.
  /// Valid values: 'dress', 'top', 'pants', 'skirt', 'shoes', 'bag', 'outerwear'
  final String category;

  /// All colors present in the garment (lowercase), e.g. ['navy', 'blue']
  final List<String> colors;

  /// Keywords that describe style, silhouette, material, occasion, etc.
  /// More tags = better matching accuracy
  final List<String> tags;

  /// Flutter asset path — must match an entry under assets/clothes/
  final String assetPath;

  /// Optional: link two items that form a coordinated set (e.g. matching jacket
  /// + skirt). Give BOTH items the same non-null [matchingSetId] string.
  /// When detected together, both are kept regardless of category conflicts.
  final String? matchingSetId;

  const PresetItem({
    required this.id,
    required this.name,
    required this.category,
    required this.colors,
    required this.tags,
    required this.assetPath,
    this.matchingSetId,
  });
}

// ── Dataset ────────────────────────────────────────────────────────────────────
// Fill in your 20 images here. One example is provided as a template.

const List<PresetItem> presetClothes = [
  PresetItem(
  id: 'dress_white_midi_tiered',
  name: 'White Tiered Midi Dress',
  category: 'dress',
  colors: ['white', 'cream'],
  tags: [
    'white', 'cream', 'midi', 'dress', 'tiered', 'sundress',
    'casual', 'summer', 'daytime', 'romantic', 'feminine',
    'flowy', 'cotton', 'sleeveless', 'square neck', 'strappy',
    'beach', 'brunch', 'garden party', 'vacation', 'boho',
  ],
  assetPath: 'assets/clothes/dress_white_midi_tiered.jpg',
),

PresetItem(
  id: 'top_red_cropped_shirt',
  name: 'Red Cropped Button Shirt',
  category: 'top',
  colors: ['red', 'burgundy', 'crimson'],
  tags: [
    'red', 'burgundy', 'cropped', 'shirt', 'button-up', 'collared',
    'long sleeve', 'casual', 'chic', 'relaxed', 'oversized',
    'cotton', 'everyday', 'smart casual', 'rooftop', 'brunch',
    'pocket', 'classic',
  ],
  assetPath: 'assets/clothes/top_red_cropped_shirt.jpg',
),

PresetItem(
  id: 'skirt_navy_midi_flared',
  name: 'Navy Flared Midi Skirt',
  category: 'skirt',
  colors: ['navy', 'dark blue', 'midnight'],
  tags: [
    'navy', 'dark blue', 'midi', 'skirt', 'flared', 'pleated',
    'a-line', 'full', 'belted', 'elegant', 'formal', 'smart casual',
    'structured', 'office', 'dinner', 'evening', 'classic',
    'sophisticated', 'cotton',
  ],
  assetPath: 'assets/clothes/skirt_navy_midi_flared.jpg',
),

PresetItem(
  id: 'bag_black_chain_mini',
  name: 'Black Chain Fringe Mini Bag',
  category: 'bag',
  colors: ['black', 'silver'],
  tags: [
    'black', 'silver', 'mini', 'bag', 'crossbody', 'chain strap',
    'leather', 'fringe', 'crystal', 'evening', 'party', 'night out',
    'statement', 'luxury', 'edgy', 'chic', 'glamorous',
    'rooftop', 'cocktail', 'date night',
  ],
  assetPath: 'assets/clothes/bag_black_chain_mini.jpg',
),

PresetItem(
  id: 'jacket_beige_trench',
  name: 'Beige Belted Trench Coat',
  category: 'jacket',
  colors: ['beige', 'camel', 'tan'],
  tags: [
    'beige', 'camel', 'tan', 'trench coat', 'belted', 'double breasted',
    'outerwear', 'jacket', 'coat', 'classic', 'timeless', 'chic',
    'sophisticated', 'smart casual', 'office', 'autumn', 'spring',
    'transitional', 'elegant', 'street style', 'oversized',
  ],
  assetPath: 'assets/clothes/jacket_beige_trench.jpg',
),

PresetItem(
  id: 'dress_black_mini_vneck',
  name: 'Black V-Neck Mini Dress',
  category: 'dress',
  colors: ['black'],
  tags: [
    'black', 'mini', 'dress', 'v-neck', 'sleeveless', 'fitted',
    'flared', 'structured', 'elegant', 'evening', 'night out',
    'party', 'cocktail', 'chic', 'sophisticated', 'little black dress',
    'LBD', 'date night', 'rooftop', 'dinner', 'formal',
  ],
  assetPath: 'assets/clothes/dress_black_mini_vneck.jpg',
),

PresetItem(
  id: 'jacket_grey_cropped_blazer',
  name: 'Grey Cropped Utility Blazer',
  category: 'jacket',
  colors: ['grey', 'charcoal', 'dark grey'],
  tags: [
    'grey', 'charcoal', 'blazer', 'cropped', 'structured', 'buttoned',
    'patch pockets', 'utility', 'smart casual', 'office', 'tailored',
    'wool', 'minimalist', 'chic', 'sophisticated', 'layering',
    'dinner', 'work', 'autumn', 'winter',
  ],
  assetPath: 'assets/clothes/jacket_grey_cropped_blazer.jpg',
),

PresetItem(
  id: 'skirt_grey_denim_mini',
  name: 'Grey Washed Denim Mini Skirt',
  category: 'skirt',
  colors: ['grey', 'washed grey', 'dark grey'],
  tags: [
    'grey', 'denim', 'mini', 'skirt', 'washed', 'faded', 'casual',
    'street style', 'edgy', 'everyday', 'low rise', 'pockets',
    'weekend', 'brunch', 'concert', 'rooftop', 'summer', 'casual chic',
  ],
  assetPath: 'assets/clothes/skirt_grey_denim_mini.jpg',
),

PresetItem(
  id: 'pants_blue_wide_leg_jeans',
  name: 'Light Blue Wide Leg Jeans',
  category: 'pants',
  colors: ['light blue', 'denim blue', 'blue'],
  tags: [
    'blue', 'light blue', 'jeans', 'denim', 'wide leg', 'straight',
    'high waist', 'relaxed', 'casual', 'everyday', 'street style',
    'weekend', 'brunch', 'effortless', 'retro', '70s', 'chic',
    'versatile', 'rooftop', 'daytime',
  ],
  assetPath: 'assets/clothes/pants_blue_wide_leg_jeans.jpg',
),

PresetItem(
  id: 'dress_grey_collar_mini',
  name: 'Grey Peter Pan Collar Mini Dress',
  category: 'dress',
  colors: ['grey', 'light grey', 'lavender grey'],
  tags: [
    'grey', 'lavender', 'mini', 'dress', 'peter pan collar', 'black collar',
    'puff sleeves', 'button front', 'fitted', 'flared', 'cute', 'kawaii',
    'preppy', 'sweet', 'feminine', 'quirky', 'date night', 'party',
    'unique', 'statement', 'korean style',
  ],
  assetPath: 'assets/clothes/dress_grey_collar_mini.jpg',
),

PresetItem(
  id: 'top_cream_satin_blouse',
  name: 'Cream Satin Button Blouse',
  category: 'top',
  colors: ['cream', 'ivory', 'off-white', 'white'],
  tags: [
    'cream', 'ivory', 'satin', 'blouse', 'silk-like', 'collared',
    'button front', 'long sleeve', 'elegant', 'luxe', 'chic',
    'smart casual', 'office', 'dinner', 'date night', 'rooftop',
    'versatile', 'sophisticated', 'gold buttons', 'minimalist',
  ],
  assetPath: 'assets/clothes/top_cream_satin_blouse.jpg',
),

PresetItem(
  id: 'dress_terracotta_floral',
  name: 'Terracotta Floral Print Midi Dress',
  category: 'dress',
  colors: ['terracotta', 'rust', 'orange', 'burnt orange'],
  tags: [
    'terracotta', 'rust', 'orange', 'floral', 'print', 'midi', 'dress',
    'belted', 'flutter sleeves', 'flowy', 'wrap style', 'botanical',
    'summer', 'vacation', 'garden party', 'brunch', 'daytime',
    'bold', 'statement', 'cheerful', 'boho', 'tropical',
  ],
  assetPath: 'assets/clothes/dress_terracotta_floral.jpg',
),

PresetItem(
  id: 'shoes_tan_tassel_loafers',
  name: 'Tan Tassel Loafers',
  category: 'shoes',
  colors: ['tan', 'camel', 'white', 'black'],
  tags: [
    'tan', 'camel', 'loafers', 'tassel', 'flat', 'colorblock',
    'leather', 'smart casual', 'preppy', 'chic', 'everyday',
    'office', 'brunch', 'street style', 'statement', 'lug sole',
  ],
  assetPath: 'assets/clothes/shoes_tan_tassel_loafers.jpg',
),

PresetItem(
  id: 'bag_yellow_monogram_tote',
  name: 'Yellow Monogram Mini Tote',
  category: 'bag',
  colors: ['yellow', 'mustard', 'gold'],
  tags: [
    'yellow', 'mustard', 'tote', 'mini', 'monogram', 'structured',
    'statement', 'luxury', 'bold', 'colorful', 'summer',
    'vacation', 'daytime', 'brunch', 'chic', 'top handle',
  ],
  assetPath: 'assets/clothes/bag_yellow_monogram_tote.jpg',
),

PresetItem(
  id: 'bag_cream_canvas_tote',
  name: 'Cream Canvas Logo Tote',
  category: 'bag',
  colors: ['cream', 'ivory', 'brown', 'rust'],
  tags: [
    'cream', 'ivory', 'canvas', 'tote', 'large', 'shoulder bag',
    'leather straps', 'brown', 'everyday', 'casual', 'chic',
    'versatile', 'minimalist', 'weekend', 'work', 'market',
    'effortless', 'classic', 'rooftop', 'brunch',
  ],
  assetPath: 'assets/clothes/bag_cream_canvas_tote.jpg',
),

PresetItem(
  id: 'shoes_black_mary_jane_flats',
  name: 'Black Mary Jane Flats',
  category: 'shoes',
  colors: ['black'],
  tags: [
    'black', 'flats', 'mary jane', 'buckle', 'square toe',
    'leather', 'elegant', 'feminine', 'chic', 'versatile',
    'everyday', 'office', 'dinner', 'date night', 'smart casual',
    'classic', 'minimal', 'comfortable',
  ],
  assetPath: 'assets/clothes/shoes_black_mary_jane_flats.jpg',
),

PresetItem(
  id: 'shoes_tan_chelsea_boots',
  name: 'Tan Chunky Chelsea Boots',
  category: 'shoes',
  colors: ['tan', 'brown', 'camel', 'black'],
  tags: [
    'tan', 'brown', 'boots', 'chelsea', 'chunky', 'lug sole',
    'platform', 'leather', 'edgy', 'street style', 'casual',
    'autumn', 'winter', 'festival', 'rooftop', 'concert',
    'statement', 'cool', 'everyday',
  ],
  assetPath: 'assets/clothes/shoes_tan_chelsea_boots.jpg',
),

PresetItem(
  id: 'shoes_cream_nb_sneakers',
  name: 'Cream Low-Top Sneakers',
  category: 'shoes',
  colors: ['cream', 'off-white', 'beige'],
  tags: [
    'cream', 'off-white', 'sneakers', 'low top', 'casual',
    'sporty', 'everyday', 'street style', 'comfortable',
    'weekend', 'brunch', 'effortless', 'clean', 'retro',
    'versatile', 'daytime',
  ],
  assetPath: 'assets/clothes/shoes_cream_nb_sneakers.jpg',
),

PresetItem(
  id: 'shoes_black_knee_boots',
  name: 'Black Knee-High Leather Boots',
  category: 'shoes',
  colors: ['black'],
  tags: [
    'black', 'boots', 'knee high', 'leather', 'lug sole',
    'chunky heel', 'structured', 'edgy', 'chic', 'statement',
    'autumn', 'winter', 'evening', 'dinner', 'night out',
    'street style', 'sophisticated', 'powerful', 'bold',
  ],
  assetPath: 'assets/clothes/shoes_black_knee_boots.jpg',
),

PresetItem(
  id: 'jacket_blue_plaid_tweed',
  name: 'Blue Plaid Tweed Cropped Jacket',
  category: 'jacket',
  colors: ['blue', 'light blue', 'brown', 'cream', 'multicolor'],
  tags: [
    'blue', 'plaid', 'tweed', 'cropped', 'jacket', 'double breasted',
    'textured', 'patterned', 'cozy', 'chic', 'feminine', 'korean style',
    'autumn', 'winter', 'smart casual', 'date night', 'brunch',
    'statement', 'vintage', 'matching set',
  ],
  matchingSetId: 'set_blue_plaid_tweed',
  assetPath: 'assets/clothes/jacket_blue_plaid_tweed.jpg',
),

PresetItem(
  id: 'skirt_blue_plaid_tweed_mini',
  name: 'Blue Plaid Tweed Mini Skirt',
  category: 'skirt',
  colors: ['blue', 'light blue', 'brown', 'cream', 'multicolor'],
  tags: [
    'blue', 'plaid', 'tweed', 'mini', 'skirt', 'textured', 'patterned',
    'structured', 'feminine', 'chic', 'korean style', 'autumn', 'winter',
    'smart casual', 'date night', 'brunch', 'matching set', 'coordinated',
    'statement', 'vintage', 'pocket detail',
  ],
  matchingSetId: 'set_blue_plaid_tweed',
  assetPath: 'assets/clothes/skirt_blue_plaid_tweed_mini.jpg',
),

PresetItem(
  id: 'bag_black_leather_chain_tote',
  name: 'Black Leather Chain Tote',
  category: 'bag',
  colors: ['black', 'gold'],
  tags: [
    'black', 'gold', 'tote', 'leather', 'chain handle', 'slouchy',
    'shoulder bag', 'luxury', 'edgy', 'chic', 'statement', 'evening',
    'night out', 'rooftop', 'dinner', 'versatile', 'bold',
    'crinkled leather', 'structured',
  ],
  assetPath: 'assets/clothes/bag_black_leather_chain_tote.jpg',
),

PresetItem(
  id: 'bag_black_croc_hobo',
  name: 'Black Croc Hobo Bag with Hardware',
  category: 'bag',
  colors: ['black', 'silver'],
  tags: [
    'black', 'silver', 'hobo', 'croc', 'embossed', 'hardware', 'studs',
    'edgy', 'statement', 'luxury', 'evening', 'night out', 'party',
    'bold', 'unique', 'fashion forward', 'heart charm', 'crossbody',
    'concert', 'date night',
  ],
  assetPath: 'assets/clothes/bag_black_croc_hobo.jpg',
),

PresetItem(
  id: 'bag_black_quilted_crossbody',
  name: 'Black Quilted Chain Crossbody',
  category: 'bag',
  colors: ['black', 'gold'],
  tags: [
    'black', 'gold', 'quilted', 'crossbody', 'chain strap', 'leather',
    'compact', 'classic', 'elegant', 'luxury', 'evening', 'dinner',
    'date night', 'rooftop', 'versatile', 'timeless', 'chic',
    'structured', 'shoulder bag',
  ],
  assetPath: 'assets/clothes/bag_black_quilted_crossbody.jpg',
),

];
