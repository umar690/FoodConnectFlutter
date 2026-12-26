import 'package:material_ui/material_ui.dart';

/// One of the app's 3D pictures (assets/food), [size] wide and high.
class FoodPicture extends StatelessWidget {
  const FoodPicture(this.name, {super.key, required this.size});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Image.asset(
      'assets/food/$name.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
    ),
  );
}
