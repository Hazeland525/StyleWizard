import 'dart:typed_data';

enum LiveSessionState {
  connecting,
  aiTalking,
  listening,
  probing,
}

/// A clothing item detected by Gemini via back camera.
/// Bounding box coordinates are in Gemini's normalized 0–1000 range.
class DetectedItem {
  final String id;
  final String label;
  final double yMin;
  final double xMin;
  final double yMax;
  final double xMax;
  final bool isSelected;
  final Uint8List? thumbnail;

  const DetectedItem({
    required this.id,
    required this.label,
    required this.yMin,
    required this.xMin,
    required this.yMax,
    required this.xMax,
    this.isSelected = false,
    this.thumbnail,
  });

  DetectedItem copyWith({bool? isSelected, Uint8List? thumbnail}) {
    return DetectedItem(
      id: id,
      label: label,
      yMin: yMin,
      xMin: xMin,
      yMax: yMax,
      xMax: xMax,
      isSelected: isSelected ?? this.isSelected,
      thumbnail: thumbnail ?? this.thumbnail,
    );
  }

  DetectedItem toggleSelected() => copyWith(isSelected: !isSelected);

  /// Scale normalized coordinates to actual canvas pixels.
  ({double left, double top, double right, double bottom}) toPixels(
      double canvasWidth, double canvasHeight) {
    return (
      left: (xMin / 1000) * canvasWidth,
      top: (yMin / 1000) * canvasHeight,
      right: (xMax / 1000) * canvasWidth,
      bottom: (yMax / 1000) * canvasHeight,
    );
  }
}

/// A saved virtual try-on look (goes into OOTD gallery).
class SavedLook {
  final String id;
  final Uint8List? generatedImage;
  final DateTime savedAt;
  final String eventName;
  final String styleDescription;

  const SavedLook({
    required this.id,
    this.generatedImage,
    required this.savedAt,
    required this.eventName,
    required this.styleDescription,
  });
}

/// A closet item detected + matched to a preset or regenerated via Imagen.
class ClosetItem {
  final String id;
  final String label;
  final Uint8List? rawCrop;
  final Uint8List? regeneratedImage;
  final DateTime addedAt;

  /// Flutter asset path to the matched preset clothing image.
  final String? presetAssetPath;

  /// Human-readable name of the matched preset (e.g. "Red Midi Dress").
  final String? presetName;

  /// Clothing category from the matched preset, used by the rules engine.
  /// e.g. 'dress', 'top', 'pants', 'skirt', 'shoes', 'bag', 'outerwear'
  final String? category;

  /// Colors from the matched preset, used for color harmony checks.
  final List<String> colors;

  /// If this item is part of a coordinated set, both items share this id.
  final String? matchingSetId;

  const ClosetItem({
    required this.id,
    required this.label,
    this.rawCrop,
    this.regeneratedImage,
    required this.addedAt,
    this.presetAssetPath,
    this.presetName,
    this.category,
    this.colors = const [],
    this.matchingSetId,
  });

  ClosetItem withRegenerated(Uint8List img) {
    return ClosetItem(
      id: id,
      label: label,
      rawCrop: rawCrop,
      regeneratedImage: img,
      addedAt: addedAt,
      presetAssetPath: presetAssetPath,
      presetName: presetName,
      category: category,
      colors: colors,
      matchingSetId: matchingSetId,
    );
  }
}
