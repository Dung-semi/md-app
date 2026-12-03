import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/utils/validators.dart';
import '../../data/auth_repository.dart';
import '../../data/providers.dart';
import 'auth_scaffold.dart';

enum _UsernameState { idle, checking, available, taken }

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _usernameFocus = FocusNode();

  Timer? _debounce;
  int _checkSeq = 0;
  _UsernameState _usernameState = _UsernameState.idle;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Check as soon as the user finishes typing (pause or leaves the field).
    _usernameFocus.addListener(() {
      if (!_usernameFocus.hasFocus) _checkUsername();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _email.dispose();
    _password.dispose();
    _username.dispose();
    _displayName.dispose();
    _usernameFocus.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String _) {
    _debounce?.cancel();
    setState(() => _usernameState = _UsernameState.idle);
    _debounce = Timer(const Duration(milliseconds: 700), _checkUsername);
  }

  Future<void> _checkUsername() async {
    _debounce?.cancel();
    final value = _username.text;
    if (Validators.username(value) != null) return;
    final seq = ++_checkSeq;
    setState(() => _usernameState = _UsernameState.checking);
    try {
      final ok = await ref
          .read(authRepositoryProvider)
          .isUsernameAvailable(value);
      if (!mounted || seq != _checkSeq) return;
      setState(
        () => _usernameState = ok
            ? _UsernameState.available
            : _UsernameState.taken,
      );
    } on AppException {
      if (mounted && seq == _checkSeq) {
        setState(() => _usernameState = _UsernameState.idle);
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_usernameState == _UsernameState.taken) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .signUp(
            email: _email.text,
            password: _password.text,
            username: _username.text,
            displayName: _displayName.text,
          );
      // Email confirmation is off, so a session exists now and the
      // router moves to the home tab.
    } on AppException catch (e) {
      setState(() {
        _error = e.message;
        if (e.message == S.usernameTaken) {
          _usernameState = _UsernameState.taken;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget? _usernameSuffix(ColorScheme scheme) {
    switch (_usernameState) {
      case _UsernameState.checking:
        return const Padding(
          padding: EdgeInsets.all(14),
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      case _UsernameState.available:
        return const Icon(Icons.check_circle, color: Colors.green);
      case _UsernameState.taken:
        return Icon(Icons.cancel, color: scheme.error);
      case _UsernameState.idle:
        return null;
    }
  }

  String? _usernameHelper() => switch (_usernameState) {
    _UsernameState.checking => S.checkingUsername,
    _UsernameState.available => S.usernameAvailable,
    _ => S.usernameHint,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AuthScaffold(
      child: Form(
        key: _formKey,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _email,
                decoration: const InputDecoration(labelText: S.email),
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                validator: Validators.email,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                decoration: InputDecoration(
                  labelText: S.password,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                obscureText: _obscure,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                validator: Validators.password,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _username,
                focusNode: _usernameFocus,
                decoration: InputDecoration(
                  labelText: S.username,
                  prefixText: '@',
                  helperText: _usernameHelper(),
                  suffixIcon: _usernameSuffix(scheme),
                ),
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                onChanged: _onUsernameChanged,
                validator: (v) =>
                    Validators.username(v) ??
                    (_usernameState == _UsernameState.taken
                        ? S.usernameTaken
                        : null),
                autovalidateMode: AutovalidateMode.onUserInteraction,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _displayName,
                decoration: const InputDecoration(labelText: S.displayName),
                textInputAction: TextInputAction.done,
                maxLength: Validators.displayNameMaxLength,
                validator: Validators.displayName,
                onFieldSubmitted: (_) => _submit(),
              ),
              if (_error != null) AuthError(message: _error!),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy ? const ButtonSpinner() : const Text(S.signup),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : () => context.go(Routes.login),
                child: const Text(S.haveAccount),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
