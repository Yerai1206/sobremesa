part of 'main.dart';

const _noticeTypes = {
  'expiry': 'Alimentos próximos a caducar',
  'meal': 'Recordatorios de comidas',
  'shop': 'Lista de compra',
  'budget': 'Presupuesto',
  'invite': 'Invitaciones familiares',
  'attendance': 'Asistencia',
  'menu': 'Cambios de menú',
  'thaw': 'Descongelación',
  'timer': 'Temporizadores',
  'week': 'Resumen semanal',
};
const _noticeKey = 'sobremesa.notices.';
bool _noticeAllowed(ProfilePreferences p, String type, DateTime t) {
  if (!(p.getBool('$_noticeKey$type') ?? true)) return false;
  final from = p.getInt('${_noticeKey}from'), to = p.getInt('${_noticeKey}to');
  if (from == null || to == null || from == to) return true;
  final minute = t.hour * 60 + t.minute;
  return !(from < to
      ? minute >= from && minute < to
      : minute >= from || minute < to);
}

void _scanNotices(_SobremesaShellState shell) {
  final j = shell._journal, p = j._preferences;
  if (p == null || !j.ready || j.readFailed) return;
  final now = DateTime.now(), day = _dayKey(now);
  final seen = Map<String, dynamic>.from(
    jsonDecode(p.getString('${_noticeKey}seen') ?? '{}'),
  );
  final inbox = p.getStringList('${_noticeKey}inbox') ?? [];
  bool changed = false;
  void emit(
    String id,
    String type,
    String version,
    String body, {
    bool baseline = false,
  }) {
    if (!_noticeAllowed(p, type, now) || seen[id] == version) return;
    final first = !seen.containsKey(id);
    seen[id] = version;
    changed = true;
    if (baseline && first) return;
    inbox.insert(0, '$day · $body');
    if (p.getBool('${_noticeKey}browser') == true)
      notifyFromBrowser(
        _noticeTypes[type]!,
        p.getBool('${_noticeKey}private') == false
            ? body
            : 'Tienes un aviso en Sobremesa.',
      );
  }

  if (shell._pantry.currentState != null) {
    final items =
        shell._stock
            .where(
              (s) =>
                  s.expiry != null &&
                  (s.daysLeft ?? 9) >= 0 &&
                  (s.daysLeft ?? 9) <= 3,
            )
            .map((s) => s.name)
            .toSet()
            .toList()
          ..sort();
    if (items.isNotEmpty)
      emit(
        'expiry',
        'expiry',
        day,
        'Revisa antes de que caduquen: ${items.join(", ")}.',
      );
  }
  if (j.retailBasket.isNotEmpty)
    emit(
      'shop',
      'shop',
      day,
      'Tienes ${j.retailBasket.length} productos en la lista.',
    );
  final saldo = _remainingEuros(j);
  if (saldo != null && saldo <= 0)
    emit('budget', 'budget', day, 'Has alcanzado el presupuesto del periodo.');
  final table = jsonDecode(p.getString(_TableState.key) ?? '{}');
  if (table['received'] case final String invitation)
    emit(
      'received',
      'invite',
      invitation,
      'Hay una invitación familiar en Nuestro hogar.',
    );
  for (final event in table['events'] ?? []) {
    if ((DateTime.tryParse(event['date']) ?? now).isBefore(now)) continue;
    final id = event['uid'] ?? event['date'];
    emit(
      'invite$id',
      'invite',
      event['date'],
      'Comida familiar: ${event["name"]} · ${event["date"].toString().substring(0, 16)}',
    );
    emit(
      'rsvp$id',
      'attendance',
      jsonEncode(event['answers']),
      'Se ha actualizado la asistencia a ${event["name"]}.',
      baseline: true,
    );
  }
  final menu = shell._menuCalendar.currentState;
  if (menu != null && menu.ready)
    for (int i = 0; i < 7; i++) {
      final key = _dayKey(DateUtils.addDaysToDate(now, i)), d = menu.days[key];
      emit(
        'menu$key',
        'menu',
        jsonEncode(d?.dishes ?? {}),
        'El menú del $key ha cambiado.',
        baseline: true,
      );
    }
  final thaw = DateTime.tryParse(p.getString('${_noticeKey}thawAt') ?? '');
  if (thaw != null && !now.isBefore(thaw))
    emit(
      'thaw',
      'thaw',
      thaw.toIso8601String(),
      'Descongelar: ${p.getString("${_noticeKey}food") ?? ""}',
    );
  if (now.weekday == DateTime.sunday && now.hour >= 10) {
    final summary = _Report(
      _householdActivity(shell._assistantHome),
      DateUtils.addDaysToDate(now, -6),
      now,
    );
    emit(
      'week',
      'week',
      day,
      'Esta semana: ${summary.homeMeals} comidas caseras y ${_euros(summary.spend)} de gasto registrado.',
    );
  }
  if (changed) {
    seen.removeWhere(
      (k, v) => k.startsWith('menu20') && k.substring(4).compareTo(day) < 0,
    );
    p.setString('${_noticeKey}seen', jsonEncode(seen));
    p.setStringList('${_noticeKey}inbox', inbox.take(60).toList());
  }
}

class _NoticePage extends StatefulWidget {
  const _NoticePage(this.journal);
  final FoodJournal journal;
  @override
  State<_NoticePage> createState() => _NoticeState();
}

class _NoticeState extends State<_NoticePage> {
  ProfilePreferences get p => widget.journal._preferences!;
  Future<void> flag(String key, bool v) async {
    await p.setBool('$_noticeKey$key', v);
    if (mounted) setState(() {});
  }

  Future<void> clock(String key, int defaultHour) async {
    final n = p.getInt('$_noticeKey$key') ?? defaultHour * 60;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: n ~/ 60, minute: n % 60),
    );
    if (t != null) {
      await p.setInt('$_noticeKey$key', t.hour * 60 + t.minute);
      if (mounted) setState(() {});
    }
  }

  String time(String k) {
    final n = p.getInt('$_noticeKey$k');
    return n == null
        ? 'Elegir'
        : TimeOfDay(hour: n ~/ 60, minute: n % 60).format(context);
  }

  @override
  Widget build(BuildContext context) => _SectionPage(
    appBar: AppBar(title: const Text('Notificaciones')),
    body: ListView(
      children: [
        const ListTile(
          title: Text('Avisos en este dispositivo'),
          subtitle: Text('Se revisan mientras Sobremesa está abierta.'),
        ),
        if (kIsWeb)
          SwitchListTile(
            title: const Text('Mostrar avisos del navegador'),
            value: p.getBool('${_noticeKey}browser') ?? false,
            onChanged: (v) async {
              await flag('browser', v && await requestBrowserAlerts());
            },
          ),
        SwitchListTile(
          title: const Text('Ocultar detalles en avisos del navegador'),
          value: p.getBool('${_noticeKey}private') ?? true,
          onChanged: (v) => flag('private', v),
        ),
        for (final e in _noticeTypes.entries)
          SwitchListTile(
            title: Text(e.value),
            value: p.getBool('$_noticeKey${e.key}') ?? true,
            onChanged: (v) => flag(e.key, v),
          ),
        ListTile(
          title: const Text('Silencio desde'),
          trailing: Text(time('from')),
          onTap: () => clock('from', 22),
        ),
        ListTile(
          title: const Text('Silencio hasta'),
          trailing: Text(time('to')),
          onTap: () => clock('to', 8),
        ),
        TextButton(
          onPressed: () async {
            await p.remove('${_noticeKey}from');
            await p.remove('${_noticeKey}to');
            if (mounted) setState(() {});
          },
          child: const Text('Quitar horario de silencio'),
        ),
        TextButton(
          onPressed: () async {
            final name = await _foodInput(
              context,
              title: 'Recordar descongelación',
              label: 'Alimento',
              initial: '',
              validator: _requiredText,
            );
            if (name == null || !mounted) return;
            final now = DateTime.now(),
                day = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateUtils.dateOnly(DateTime.now()),
                  lastDate: DateTime(2100),
                );
            if (day == null || !mounted) return;
            final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.now(),
            );
            if (t == null) return;
            final when = DateTime(
              day.year,
              day.month,
              day.day,
              t.hour,
              t.minute,
            );
            if (!when.isAfter(now)) {
              if (mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Elige una hora futura.')),
                );
              return;
            }
            await p.setString('${_noticeKey}food', name);
            await p.setString('${_noticeKey}thawAt', when.toIso8601String());
            if (mounted) setState(() {});
          },
          child: const Text('Programar descongelación'),
        ),
        if (p.getString('${_noticeKey}thawAt') case final String at)
          ListTile(
            title: Text(p.getString('${_noticeKey}food') ?? ''),
            subtitle: Text(at.substring(0, 16)),
            trailing: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () async {
                await p.remove('${_noticeKey}thawAt');
                if (mounted) setState(() {});
              },
            ),
          ),
        for (final s in p.getStringList('${_noticeKey}inbox') ?? <String>[])
          ListTile(title: Text(s)),
      ],
    ),
  );
}
