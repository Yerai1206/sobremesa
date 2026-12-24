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
        Text(
          '${weekdays[now.weekday - 1]}, ${now.day} de ${months[now.month - 1]}',
          style: TextStyle(
            color: _colors(context).secondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$greeting, $name',
          style: TextStyle(color: _colors(context).onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        Text(
          '¿Qué cocinamos hoy?',
          style: Theme.of(context).textTheme.headlineLarge?.copyWith(
            fontSize: MediaQuery.sizeOf(context).width < 600 ? 26 : 40,
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
