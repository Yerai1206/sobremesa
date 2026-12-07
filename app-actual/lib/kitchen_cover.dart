part of 'main.dart';

class _KitchenHeading extends StatelessWidget {
  const _KitchenHeading(this.name, this.now);
  final String name;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    const weekdays = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    const months = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    final greeting = now.hour < 6 || now.hour >= 21
        ? 'Buenas noches'
        : now.hour < 13
        ? 'Buenos días'
        : 'Buenas tardes';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: MediaQuery.sizeOf(context).width < 680
                    ? const _BrandLockup()
                    : const SizedBox.shrink(),
              ),
            ),
            const _AppearanceMenu(),
          ],
        ),
        const SizedBox(height: 4),
        const Divider(),
        Text(
          '${weekdays[now.weekday - 1]}, ${now.day} de ${months[now.month - 1]}',
        ),
        Text('$greeting, $name'),
        const SizedBox(height: 8),
        Text(
          '¿Qué cocinamos hoy?',
          style: Theme.of(context).textTheme.headlineLarge?.copyWith(
            fontSize: MediaQuery.sizeOf(context).width < 600 ? 30 : 40,
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}
