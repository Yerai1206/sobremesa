part of 'main.dart';

class _RecipeBox extends StatelessWidget {
  const _RecipeBox({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: _colors(context).surfaceContainerLow,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: _colors(context).outlineVariant)),
    child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: _colors(context).primary, letterSpacing: -.4)),
      const SizedBox(height: 16), child,
    ])),
  );
}

String? _dishPhoto(String id) => switch (id) {
  'pure-mantequilla' => 'assets/recetas/pure-mantequilla-foto.jpg',
  'tostada-mediterranea' => 'assets/recetas/tostada-portada.jpg',
  'macarrones-fit' || 'salmon-horno' || 'arroz-curry' => 'assets/recetas/$id-foto.jpg',
  _ => null,
};

VoidCallback? _dishFilm(String id) => switch (id) {
  'pure-mantequilla' => showMashFilm,
  'tostada-mediterranea' => showToastFilm,
  'macarrones-fit' => showPastaFilm,
  'salmon-horno' => showSalmonFilm,
  'arroz-curry' => showCurryFilm,
  _ => null,
};

class _IngredientPicture extends StatelessWidget {
  const _IngredientPicture(this.name);
  final String name;
  @override
  Widget build(BuildContext context) {
    final normalized = _normalize(name);
    const photos = {'tomate':'tomate', 'patata':'patata', 'cebolla':'cebolla', 'espinacas':'espinacas', 'limon':'limon', 'yogur':'yogur-natural', 'aguacate':'aguacate', 'platano':'platano', 'manzana':'manzana', 'mango':'mango', 'arroz integral':'arroz-integral', 'pasta integral':'pasta-integral'};
    String? photo;
    for (final entry in photos.entries) {
      if (_matchesName(normalized, entry.key)) { photo = entry.value; break; }
    }
    final fallback = Icon(normalized.contains('aceite') || normalized.contains('leche') ? Icons.water_drop_outlined : normalized.contains('pan') || normalized.contains('pasta') || normalized.contains('arroz') ? Icons.grain : Icons.restaurant_outlined, color: _colors(context).primary, size: 24);
    return ClipRRect(borderRadius: BorderRadius.circular(12), child: Container(
      width: 48, height: 48, color: _colors(context).primaryContainer,
      child: photo == null ? fallback : Image.asset('assets/compra/$photo.jpg', fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
    ));
  }
}

List<String> _cookingSteps(Recipe recipe) {
  final original = recipe.steps.trim();
  if (original.isEmpty) return ['Esta receta todavía no tiene instrucciones. Usa «Editar receta» para añadir tu preparación.'];
  final steps = original.split(RegExp(r'\n\s*\n|(?<=[.!?])\s+(?=[A-ZÁÉÍÓÚ])'))
      .map((s) => s.replaceFirst(RegExp(r'^\s*\d+[.)]\s*'), '').trim()).where((s) => s.isNotEmpty).toList();
  return [
    'Antes de empezar, pesa los ingredientes según las raciones seleccionadas arriba. Coloca los utensilios a mano y lee todos los pasos para organizar el trabajo.',
    ...steps,
    'Reparte el resultado según el número de raciones seleccionado.',
  ];
}

