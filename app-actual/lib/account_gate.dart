part of 'main.dart';

class AccountGate extends StatefulWidget {
  const AccountGate({super.key, this.account});
  final SobremesaAccount? account;
  @override
  State<AccountGate> createState() => _AccountGateState();
}

class _AccountGateState extends State<AccountGate> {
  late final SobremesaAccount? account;
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  final form = GlobalKey<FormState>();
  bool registering = false, busy = false, visible = false, open = false;
  String? message;

  @override
  void initState() {
    super.initState();
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    try {
      account = widget.account ?? SobremesaAccount(Uri.parse(url), key);
    } on ArgumentError {
      account = null;
    } on FormatException {
      account = null;
    }
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    if (account == null) {
      setState(
        () =>
            message = 'El servicio de cuentas está pendiente de configuración.',
      );
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final address = email.text.trim();
      if (registering) {
        await account!.register(address, password.text, name: name.text.trim());
        if (!mounted) return;
        password.clear();
        setState(() {
          registering = false;
          visible = false;
          message = 'Revisa tu correo por si necesitas confirmar la cuenta. Después inicia sesión.';
        });
      } else {
        await account!.signIn(address, password.text);
        if (!mounted) return;
        ProfilePreferences.userId = account!.userId!;
        ProfilePreferences.initialName = account!.profileName.isEmpty
            ? address.split('@').first
            : account!.profileName;
        chefDevice('profile', 'profile.${account!.userId}.');
        password.clear();
        setState(() => open = true);
      }
    } catch (_) {
      if (mounted)
        setState(
          () => message = registering
              ? 'No se pudo completar el registro. Comprueba los datos y la conexión.'
              : 'No se pudo iniciar sesión. Revisa el correo, la contraseña y la confirmación de la cuenta.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> logout() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await account!.signOut();
    } catch (_) {
      account!.forget();
    } finally {
      if (mounted) {
        chefDevice('reset');
        chefDevice('profile', '');
        _systemPrefs = null;
        email.clear();
        name.clear();
        setState(() {
          open = false;
          busy = false;
          visible = false;
          message = null;
        });
      }
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    if (widget.account == null) account?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (open) return const SobremesaApp();
    return MaterialApp(
      title: 'Sobremesa',
      debugShowCheckedModeBanner: false,
      theme: _tableTheme(Brightness.light),
      darkTheme: _tableTheme(Brightness.dark),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: form,
                      child: AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const _BrandLockup(),
                            const SizedBox(height: 24),
                            Builder(
                              builder: (c) => Text(
                                registering ? 'Crear cuenta' : 'Iniciar sesión',
                                style: Theme.of(c).textTheme.headlineMedium,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (registering) ...[
                              TextFormField(
                                controller: name,
                                enabled: !busy,
                                autofillHints: const [AutofillHints.name],
                                decoration: const InputDecoration(
                                  labelText: 'Nombre',
                                ),
                                validator: (v) => (v ?? '').trim().isEmpty
                                    ? 'Escribe tu nombre'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                            ],
                            TextFormField(
                              key: const ValueKey('email'),
                              controller: email,
                              enabled: !busy,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              decoration: const InputDecoration(
                                labelText: 'Correo electrónico',
                              ),
                              validator: (v) =>
                                  RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                      .hasMatch((v ?? '').trim())
                                  ? null
                                  : 'Escribe un correo válido',
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              key: const ValueKey('password'),
                              controller: password,
                              enabled: !busy,
                              obscureText: !visible,
                              autofillHints: [
                                registering
                                    ? AutofillHints.newPassword
                                    : AutofillHints.password,
                              ],
                              onFieldSubmitted: (_) => submit(),
                              decoration: InputDecoration(
                                labelText: 'Contraseña',
                                suffixIcon: IconButton(
                                  tooltip: visible
                                      ? 'Ocultar contraseña'
                                      : 'Mostrar contraseña',
                                  icon: Icon(
                                    visible
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                  ),
                                  onPressed: () =>
                                      setState(() => visible = !visible),
                                ),
                              ),
                              validator: (v) => (v ?? '').isEmpty
                                  ? 'Escribe tu contraseña'
                                  : registering && v!.length < 8
                                  ? 'Usa al menos 8 caracteres'
                                  : null,
                            ),
                            if (message != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(message!),
                                ),
                              ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: busy ? null : submit,
                              child: Text(
                                busy
                                    ? 'Un momento…'
                                    : registering
                                    ? 'Registrarme'
                                    : 'Entrar',
                              ),
                            ),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => setState(() {
                                      form.currentState!.reset();
                                      registering = !registering;
                                      visible = false;
                                      password.clear();
                                      message = null;
                                    }),
                              child: Text(
                                registering
                                    ? 'Ya tengo cuenta'
                                    : 'Crear una cuenta',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
