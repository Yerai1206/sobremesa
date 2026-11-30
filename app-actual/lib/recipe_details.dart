part of 'main.dart';

class _RecipeBox extends StatelessWidget {
  const _RecipeBox({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: Color(0xFFDBE3DA))),
    child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: _sage, letterSpacing: -.4)),
      const SizedBox(height: 16), child,
    ])),
  );
}

String? _dishPhoto(String id) => switch (id) {
  'pure-mantequilla' => 'assets/recetas/pure-portada.jpg',
  'tostada-mediterranea' || 'macarrones-fit' || 'salmon-horno' || 'arroz-curry' => 'assets/recetas/$id.jpg',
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
    final fallback = Icon(normalized.contains('aceite') || normalized.contains('leche') ? Icons.water_drop_outlined : normalized.contains('pan') || normalized.contains('pasta') || normalized.contains('arroz') ? Icons.grain : Icons.restaurant_outlined, color: _sage, size: 24);
    return ClipRRect(borderRadius: BorderRadius.circular(12), child: Container(
      width: 48, height: 48, color: _sageLight,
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
    for (final step in steps) _explainCookingStep(step),
    'Reparte el resultado en ${recipe.servings} porciones iguales para respetar la referencia de kcal por ración. Si has cambiado las raciones en el selector, reparte entre ese nuevo número de personas.',
  ];
}

String _explainCookingStep(String step) {
  final text = _normalize(step);
  final extra = text.contains('tuesta') ? ' Vigila el pan mientras se dora y retíralo cuando esté crujiente, antes de que se queme.'
    : text.contains('ralla') && text.contains('tomate') ? ' Usa un cuenco para recoger la pulpa y retira el exceso de líquido para que el pan no se empape.'
    : text.contains('escurre') ? ' Retira el líquido con cuidado y deja escurrir unos instantes antes de continuar.'
    : text.contains('saltea') || text.contains('sofrie') || text.contains('pocha') ? ' Remueve de vez en cuando para repartir el calor. Si empieza a pegarse, baja el fuego y añade un pequeño chorrito de agua.'
    : text.contains('hornea') || text.contains('asa a') ? ' Precalienta el horno a la temperatura indicada y distribuye los alimentos sin amontonarlos para que se cocinen de forma uniforme.'
    : text.contains('cuece') ? ' Mantén una cocción regular y comprueba la textura antes de escurrir; utiliza el tiempo del envase cuando corresponda.'
    : text.contains('mezcla') || text.contains('incorpora') ? ' Mezcla suavemente, llegando también al fondo del recipiente, hasta que los ingredientes queden repartidos de manera uniforme.'
    : text.contains('corta') || text.contains('pica') ? ' Trabaja sobre una tabla estable y procura que los trozos tengan un tamaño parecido para facilitar una cocción uniforme.'
    : '';
  return '$step$extra';
}
