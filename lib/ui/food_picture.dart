import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';

/// One of the app's own pictures (assets/food): a real food photo, or a drawing for things that
/// aren't food. The photos show the kind of dish, not a restaurant's own one.
class FoodPicture extends StatelessWidget {
  /// [size] wide and high; a photo gets rounded corners.
  const FoodPicture(this.name, {super.key, required double this.size});

  /// Fills its box, as a restaurant's own photo does.
  const FoodPicture.fill(this.name, {super.key}) : size = null;

  /// The pictures that are drawings with a clear background.
  static const drawings = {'robot', 'label', 'motor_scooter', 'world_map', 'receipt'};

  static String asset(String name) => 'assets/food/$name.${drawings.contains(name) ? 'png' : 'jpg'}';

  final String name;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final s = size, drawing = drawings.contains(name);
    final image = Image.asset(
      asset(name),
      width: s ?? double.infinity,
      height: s ?? double.infinity,
      fit: drawing ? BoxFit.contain : BoxFit.cover,
      cacheWidth: s == null || drawing ? null : (s * MediaQuery.devicePixelRatioOf(context)).ceil().clamp(1, 560),
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => SizedBox(width: s, height: s),
    );
    return ExcludeSemantics(
      child: s == null || drawing ? image : ClipRRect(borderRadius: BorderRadius.circular(s * .22), child: image),
    );
  }
}

/// Says that a large picture is an example, not the restaurant's own food.
class SamplePhotoTag extends StatelessWidget {
  const SamplePhotoTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.all(10),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(8)),
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Text(tr('Sample photo'), maxLines: 1, style: const TextStyle(fontSize: 11, color: Colors.white)),
    ),
  );
}
