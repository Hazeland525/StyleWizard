// User profile data for virtual try-on.
//
// Edit the fields below to describe yourself accurately.
// These are combined with Gemini's analysis of your full_body.jpg photo
// to build the Imagen prompt — the more accurate, the better the result.
//
// PHOTO GUIDELINES (assets/user/):
//   full_body.jpg  — stand ~1.5m from camera, neutral background, good lighting.
//                    Wear a plain outfit so your body shape reads clearly.
//   face.jpg       — used for skin tone + hair detail reference only.

class UserProfile {
  // ── Physical ──────────────────────────────────────────────────────────────

  /// Height as a descriptor Imagen understands (not cm/inches raw number)
  static const height = 'average height';
  // Examples: 'petite', 'average height', 'tall'

  /// Body shape — these terms map well to Imagen's training data
  static const bodyShape = 'slim';
  // Examples: 'petite slim', 'athletic', 'hourglass', 'pear-shaped',
  //           'curvy', 'rectangular', 'broad-shouldered'

  /// Exact skin tone for accurate lighting in generated images
  static const skinTone = 'light';
  // Examples: 'fair porcelain', 'light neutral', 'warm medium olive',
  //           'medium brown', 'rich dark brown', 'deep ebony'

  // ── Hair ─────────────────────────────────────────────────────────────────

  static const hairColor = 'dark brown';
  // Examples: 'platinum blonde', 'golden blonde', 'auburn red',
  //           'dark brown', 'jet black', 'silver-grey'

  static const hairStyle = 'long, straight';
  // Examples: 'short pixie cut', 'shoulder-length wavy', 'long curly',
  //           'long straight', 'medium-length bob'

  // ── Style personality ─────────────────────────────────────────────────────
  // Used to guide Imagen's overall aesthetic of the generated photo.

  static const stylePersonality = 'elegant and minimalist, prefers clean lines';
  // Examples: 'bold and maximalist', 'casual and relaxed', 'edgy streetwear',
  //           'romantic and feminine', 'classic and preppy'

  // ── Optional notes ────────────────────────────────────────────────────────
  // Anything else Imagen should know (leave empty string '' if nothing).

  static const stylingNotes = '';
  // Examples: 'avoid overly voluminous skirts', 'suits structured blazers well'

  // ── Asset paths ───────────────────────────────────────────────────────────

  static const fullBodyAsset = 'assets/user/full_body.jpg';
  static const faceAsset = 'assets/user/face.jpg';

  // ── Prompt builder ────────────────────────────────────────────────────────

  /// Returns a compact appearance description ready to embed in an Imagen prompt.
  /// Gemini's analysis of full_body.jpg is passed in as [geminiDescription] —
  /// this static data fills any gaps Gemini might miss.
  static String toPromptString({String geminiDescription = ''}) {
    final base = geminiDescription.isNotEmpty
        ? geminiDescription
        : 'A $height $bodyShape woman';

    final details = [
      '$skinTone skin tone',
      '$hairStyle $hairColor hair',
      'style: $stylePersonality',
      if (stylingNotes.isNotEmpty) stylingNotes,
    ].join(', ');

    return '$base. $details.';
  }
}
