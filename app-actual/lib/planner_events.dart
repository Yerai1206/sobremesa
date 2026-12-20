part of 'main.dart';

class _MealEditor extends StatefulWidget {
  const _MealEditor(
    this.meal,
    this.recipes, {
    this.suggested,
    this.members = const [],
  });
  final Recipe? suggested;
  final List<String> members;
  final MealPlan? meal;
  final List<Recipe> recipes;
  @override
  State<_MealEditor> createState() => _MealEditorState();
}

class _MealEditorState extends State<_MealEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text: widget.meal?.title ?? widget.suggested?.name,
  );
  late final _description = TextEditingController(
    text: widget.meal?.description,
  );
  late final _guests = TextEditingController(text: widget.meal?.guests);
  late DateTime? _start = widget.meal?.start;
  late String? _recipeId = widget.meal?.recipeId ?? widget.suggested?.id;
  late int _duration = widget.meal?.duration ?? 60;
  late int _reminder = widget.meal?.reminder ?? 30;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _guests.dispose();
    super.dispose();
  }

  Future<void> _chooseTime() async {
    final now = DateTime.now();
    final initial = _start ?? now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || time == null) return;
    setState(
      () => _start = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.meal == null ? 'Planificar comida' : 'Editar comida'),
    scrollable: true,
    content: SizedBox(
      width: 470,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(
                labelText: 'Nombre de la comida',
              ),
              validator: _requiredText,
            ),
            _RecipePicker(
              label: 'Receta del menú',
              recipes: widget.recipes,
              selected: _recipeId,
              allowFreeMeal: true,
              onChanged: (recipe) => setState(() {
                _recipeId = recipe?.id;
                if (_title.text.trim().isEmpty && recipe != null) {
                  _title.text = recipe.name;
                }
              }),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _chooseTime,
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                _start == null ? 'Elegir fecha y hora' : _eventDate(_start!),
              ),
            ),
            TextFormField(
              controller: _description,
              maxLines: 2,
              maxLength: 500,
              decoration: const InputDecoration(
                labelText: 'Descripción o menú',
              ),
            ),
            if (widget.members.isNotEmpty)
              Wrap(
                spacing: 8,
                children: [
                  for (final name in widget.members)
                    ActionChip(
                      label: Text(name),
                      avatar: const Icon(Icons.person_add_outlined, size: 16),
                      onPressed: () {
                        final names = _guests.text
                            .split(',')
                            .map((s) => s.trim())
                            .where((s) => s.isNotEmpty)
                            .toList();
                        if (!names.contains(name)) {
                          _guests.text = [...names, name].join(', ');
                        }
                      },
                    ),
                ],
              ),
            TextFormField(
              controller: _guests,
              maxLength: 250,
              decoration: const InputDecoration(
                labelText: 'Invitados (nombres o correos)',
              ),
            ),
            DropdownButtonFormField<int>(
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              initialValue: _duration,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Duración'),
              items: const [
                DropdownMenuItem(value: 30, child: Text('30 minutos')),
                DropdownMenuItem(value: 60, child: Text('1 hora')),
                DropdownMenuItem(value: 90, child: Text('1 hora y media')),
                DropdownMenuItem(value: 120, child: Text('2 horas')),
                DropdownMenuItem(value: 180, child: Text('3 horas')),
              ],
              onChanged: (value) => _duration = value!,
            ),
            DropdownButtonFormField<int>(
              menuMaxHeight: 360,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              initialValue: _reminder,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Recordatorio'),
              items: const [
                DropdownMenuItem(value: 0, child: Text('Sin recordatorio')),
                DropdownMenuItem(value: 15, child: Text('15 minutos antes')),
                DropdownMenuItem(value: 30, child: Text('30 minutos antes')),
                DropdownMenuItem(value: 60, child: Text('1 hora antes')),
                DropdownMenuItem(value: 1440, child: Text('1 día antes')),
              ],
              onChanged: (value) => _reminder = value!,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(
            context,
            MealPlan(
              _start == null ? 'SIN FECHA' : _dayKey(_start!),
              _title.text.trim(),
              _start == null ? 'Hora por definir' : _eventDate(_start!),
              id:
                  widget.meal?.id ??
                  DateTime.now().microsecondsSinceEpoch.toString(),
              recipeId: _recipeId,
              start: _start,
              description: _description.text.trim(),
              guests: _guests.text.trim(),
              reminder: _reminder,
              duration: _duration,
            ),
          );
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}

String _eventDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

String _calendarTimestamp(DateTime date) =>
    '${date.toUtc().toIso8601String().split('.').first.replaceAll('-', '').replaceAll(':', '')}Z';

String _escapeIcs(String value) => value
    .replaceAll('\\', '\\\\')
    .replaceAll('\r', '')
    .replaceAll('\n', r'\n')
    .replaceAll(',', r'\,')
    .replaceAll(';', r'\;');

String _calendarFile(MealPlan event) {
  final start = event.start!;
  final lines = [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Sobremesa//Planificador//ES',
    'CALSCALE:GREGORIAN',
    'BEGIN:VEVENT',
    'UID:${event.id}@sobremesa.local',
    'DTSTAMP:${_calendarTimestamp(DateTime.now())}',
    'DTSTART:${_calendarTimestamp(start)}',
    'DTEND:${_calendarTimestamp(start.add(Duration(minutes: event.duration)))}',
    'SUMMARY:${_escapeIcs(event.title)}',
    'DESCRIPTION:${_escapeIcs(event.description)}',
    if (event.reminder > 0) ...[
      'BEGIN:VALARM',
      'TRIGGER:-PT${event.reminder}M',
      'ACTION:DISPLAY',
      'DESCRIPTION:${_escapeIcs(event.title)}',
      'END:VALARM',
    ],
    'END:VEVENT',
    'END:VCALENDAR',
  ];
  return '${lines.join('\r\n')}\r\n';
}

Uri _calendarLink(
  MealPlan event,
) => Uri.https('calendar.google.com', '/calendar/render', {
  'action': 'TEMPLATE',
  'text': event.title,
  'dates':
      '${_calendarTimestamp(event.start!)}/${_calendarTimestamp(event.start!.add(Duration(minutes: event.duration)))}',
  'details': event.description,
});

List<String> _guestEmails(MealPlan event) =>
    RegExp(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}')
        .allMatches(event.guests)
        .map((match) => match.group(0)!)
        .toSet()
        .toList();

Future<void> _eventActions(
  BuildContext context,
  MealPlan event,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (sheet) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(event.title, style: Theme.of(sheet).textTheme.headlineSmall),
          Text(_eventDate(event.start!)),
          if (event.description.isNotEmpty) Text(event.description),
          if (event.guests.isNotEmpty) Text('Invitados · ${event.guests}'),
          const SizedBox(height: 12),
          if (_guestEmails(event).isNotEmpty)
            OutlinedButton.icon(
              onPressed: () async {
                final subject = Uri.encodeComponent(
                  'Invitación: ${event.title}',
                );
                final body = Uri.encodeComponent(
                  '${event.title}\n${_eventDate(event.start!)}\n${event.description}\n\n${_calendarLink(event)}',
                );
                final email = Uri.parse(
                  'mailto:${_guestEmails(event).map(Uri.encodeComponent).join(',')}?subject=$subject&body=$body',
                );
                await launchUrl(email, mode: LaunchMode.externalApplication);
              },
              icon: const Icon(Icons.mail_outline),
              label: const Text('Preparar correo de invitación'),
            ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: _calendarLink(event).toString()),
              );
              if (sheet.mounted) {
                ScaffoldMessenger.of(sheet).showSnackBar(
                  const SnackBar(content: Text('Enlace de invitación copiado')),
                );
              }
            },
            icon: const Icon(Icons.link),
            label: const Text('Copiar enlace de invitación'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              if (kIsWeb) {
                downloadCalendar(_calendarFile(event));
              } else {
                await launchUrl(
                  _calendarLink(event),
                  mode: LaunchMode.externalApplication,
                );
              }
            },
            icon: const Icon(Icons.event_available_outlined),
            label: Text(
              kIsWeb
                  ? 'Descargar evento de calendario (.ics)'
                  : 'Abrir en Google Calendar',
            ),
          ),
          Text(
            kIsWeb
                ? 'Importa el archivo en tu calendario para recibir el aviso si tu aplicación admite recordatorios importados.'
                : 'Configura el aviso al guardar el evento en tu calendario.',
          ),
        ],
      ),
    ),
  ),
);

class _RecipePicker extends StatelessWidget {
  const _RecipePicker({
    required this.label,
    required this.recipes,
    required this.selected,
    required this.onChanged,
    this.allowFreeMeal = false,
  });

  final String label;
  final List<Recipe> recipes;
  final String? selected;
  final bool allowFreeMeal;
  final ValueChanged<Recipe?> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = recipes.where((r) => r.id == selected).firstOrNull;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: OutlinedButton(
        onPressed: () async {
          var query = '';
          final choice = await showDialog<String>(
            context: context,
            builder: (dialog) => StatefulBuilder(
              builder: (context, refresh) {
                final matches = recipes
                    .where((r) => r.name.toLowerCase().contains(query))
                    .toList();
                final free = allowFreeMeal && 'receta libre'.contains(query);
                return AlertDialog(
                  title: Text(label),
                  content: SizedBox(
                    width: 440,
                    height: 380,
                    child: Column(
                      children: [
                        TextField(
                          decoration: const InputDecoration(
                            labelText: 'Buscar receta',
                            prefixIcon: Icon(Icons.search),
                          ),
                          onChanged: (text) =>
                              refresh(() => query = text.trim().toLowerCase()),
                        ),
                        Expanded(
                          child: matches.isEmpty && !free
                              ? const Center(
                                  child: Text('No se encontraron recetas'),
                                )
                              : ListView.builder(
                                  itemCount: matches.length + (free ? 1 : 0),
                                  itemBuilder: (context, i) {
                                    final recipe = free && i == 0
                                        ? null
                                        : matches[i - (free ? 1 : 0)];
                                    final active = current?.id == recipe?.id;
                                    return ListTile(
                                      title: Text(
                                        recipe?.name ?? 'Receta libre',
                                      ),
                                      selected: active,
                                      trailing: active
                                          ? const Icon(Icons.check)
                                          : null,
                                      onTap: () => Navigator.pop(
                                        dialog,
                                        recipe?.id ?? '',
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text('Cancelar'),
                    ),
                  ],
                );
              },
            ),
          );
          if (choice != null && context.mounted) {
            onChanged(recipes.where((r) => r.id == choice).firstOrNull);
          }
        },
        child: Row(
          children: [
            Expanded(
              child: Text('$label · ${current?.name ?? "Receta libre"}'),
            ),
            const Icon(Icons.expand_more),
          ],
        ),
      ),
    );
  }
}
