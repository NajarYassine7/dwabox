import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/legal.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/dwa_tokens.dart';
import '../../../ui/components/dwa_components.dart';
import '../../../ui/components/dwa_illustrations.dart';
import '../domain/auth_models.dart';

enum _AuthMode { signIn, signUp }

/// French sign-in / sign-up screen. The medical disclaimer stays visible here
/// because authentication happens before the main shell is reached.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _joinCodeController = TextEditingController();

  var _mode = _AuthMode.signIn;
  var _obscurePassword = true;
  var _joinExisting = false;
  var _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _joinCodeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final repository = ref.read(authRepositoryProvider);
      if (repository == null) {
        throw const AuthFailure(
          'La connexion Firebase n’est pas disponible sur cette plateforme. '
          'Utilisez Android ou le web.',
        );
      }
      if (_mode == _AuthMode.signIn) {
        await repository.signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
      } else {
        await repository.register(
          email: _emailController.text,
          password: _passwordController.text,
          displayName: _nameController.text,
          joinCode: _joinExisting ? _joinCodeController.text : null,
        );
      }
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Une erreur inattendue est survenue. Réessayez dans un instant.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = await showDwaDialog<String>(
      context: context,
      builder: (_) =>
          _ResetPasswordDialog(initialEmail: _emailController.text.trim()),
    );
    if (email == null || !mounted) return;

    final repository = ref.read(authRepositoryProvider);
    if (repository == null) {
      showDwaSnack(
        context,
        'La connexion Firebase n’est pas disponible sur cette plateforme.',
      );
      return;
    }
    try {
      await repository.sendPasswordReset(email);
      if (!mounted) return;
      showDwaSnack(
        context,
        'E-mail de réinitialisation envoyé. Vérifiez votre boîte.',
      );
    } on AuthFailure catch (error) {
      if (!mounted) return;
      showDwaSnack(context, error.message);
    } catch (_) {
      if (!mounted) return;
      showDwaSnack(
        context,
        'Une erreur inattendue est survenue. Réessayez dans un instant.',
      );
    }
  }

  void _switchMode(_AuthMode mode) {
    setState(() {
      _mode = mode;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isSignUp = _mode == _AuthMode.signUp;

    return Scaffold(
      backgroundColor: DwaColors.canvas,
      body: DwaPaperCanvas(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              DwaSpacing.screen,
              DwaSpacing.xxl,
              DwaSpacing.screen,
              DwaSpacing.xxl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _AuthHeader(isSignUp: isSignUp),
                      const SizedBox(height: DwaSpacing.xl),
                      DwaCard(
                        padding: const EdgeInsets.all(DwaSpacing.lg),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // The two-segment control keeps its intrinsic
                              // proportions; at very large text sizes it scales
                              // down instead of overflowing narrow phones.
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SegmentedButton<_AuthMode>(
                                  segments: const [
                                    ButtonSegment(
                                      value: _AuthMode.signIn,
                                      label: Text('Connexion'),
                                      icon: Icon(Icons.login, size: 18),
                                    ),
                                    ButtonSegment(
                                      value: _AuthMode.signUp,
                                      label: Text('Inscription'),
                                      icon: Icon(
                                        Icons.person_add_alt,
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                  selected: {_mode},
                                  showSelectedIcon: false,
                                  onSelectionChanged: (selection) =>
                                      _switchMode(selection.first),
                                ),
                              ),
                              const SizedBox(height: DwaSpacing.lg),
                              if (isSignUp) ...[
                                TextFormField(
                                  controller: _nameController,
                                  textInputAction: TextInputAction.next,
                                  textCapitalization: TextCapitalization.words,
                                  autofillHints: const [AutofillHints.name],
                                  decoration: const InputDecoration(
                                    labelText: 'Nom affiché',
                                    prefixIcon: Icon(Icons.badge_outlined),
                                  ),
                                  validator: (value) {
                                    if (!isSignUp) return null;
                                    if ((value ?? '').trim().isEmpty) {
                                      return 'Indiquez votre nom.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: DwaSpacing.sm),
                              ],
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'Adresse e-mail',
                                  prefixIcon: Icon(Icons.mail_outline),
                                ),
                                validator: (value) {
                                  final email = (value ?? '').trim();
                                  if (email.isEmpty) {
                                    return 'Indiquez votre adresse e-mail.';
                                  }
                                  if (!email.contains('@') ||
                                      !email.contains('.')) {
                                    return 'Adresse e-mail invalide.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: DwaSpacing.sm),
                              TextFormField(
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                enableSuggestions: false,
                                autocorrect: false,
                                textInputAction: TextInputAction.done,
                                autofillHints: isSignUp
                                    ? const [AutofillHints.newPassword]
                                    : const [AutofillHints.password],
                                onFieldSubmitted: (_) => _submit(),
                                decoration: InputDecoration(
                                  labelText: 'Mot de passe',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? 'Afficher le mot de passe'
                                        : 'Masquer le mot de passe',
                                    onPressed: () => setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    ),
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  final password = value ?? '';
                                  if (password.isEmpty) {
                                    return 'Indiquez un mot de passe.';
                                  }
                                  if (isSignUp && password.length < 6) {
                                    return 'Au moins 6 caractères.';
                                  }
                                  return null;
                                },
                              ),
                              if (isSignUp) ...[
                                const SizedBox(height: DwaSpacing.xs),
                                SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.zero,
                                  secondary: const Icon(
                                    Icons.group_add_outlined,
                                  ),
                                  value: _joinExisting,
                                  onChanged: (value) =>
                                      setState(() => _joinExisting = value),
                                  title: const Text(
                                    'Rejoindre un foyer existant',
                                  ),
                                  subtitle: const Text(
                                    'Demandez le code à 6 caractères au '
                                    'responsable du foyer.',
                                  ),
                                ),
                                if (_joinExisting)
                                  TextFormField(
                                    controller: _joinCodeController,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    textInputAction: TextInputAction.done,
                                    autocorrect: false,
                                    onFieldSubmitted: (_) => _submit(),
                                    decoration: const InputDecoration(
                                      labelText: 'Code du foyer',
                                      prefixIcon: Icon(Icons.vpn_key_outlined),
                                    ),
                                    validator: (value) {
                                      if (!_joinExisting) return null;
                                      if ((value ?? '').trim().length < 4) {
                                        return 'Saisissez le code du foyer.';
                                      }
                                      return null;
                                    },
                                  ),
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: DwaSpacing.md),
                                Semantics(
                                  liveRegion: true,
                                  child: Container(
                                    padding: const EdgeInsets.all(
                                      DwaSpacing.sm,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.dangerSurface,
                                      borderRadius: BorderRadius.circular(
                                        DwaRadius.md,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          Icons.error_outline,
                                          size: 18,
                                          color: AppColors.danger,
                                        ),
                                        const SizedBox(width: DwaSpacing.xs),
                                        Expanded(
                                          child: Text(
                                            _error!,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  color: AppColors.danger,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: DwaSpacing.lg),
                              FilledButton(
                                onPressed: _loading ? null : _submit,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: _loading
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: DwaColors.onPrimary,
                                          ),
                                        )
                                      : Text(
                                          isSignUp
                                              ? 'Créer mon compte'
                                              : 'Se connecter',
                                        ),
                                ),
                              ),
                              if (!isSignUp) ...[
                                const SizedBox(height: DwaSpacing.xxs),
                                TextButton(
                                  onPressed: _loading ? null : _resetPassword,
                                  child: const Text('Mot de passe oublié ?'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: DwaSpacing.md),
                      const _AuthDisclaimer(),
                      const SizedBox(height: DwaSpacing.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.lock_outline,
                            size: 14,
                            color: DwaColors.inkFaint,
                          ),
                          const SizedBox(width: DwaSpacing.xxs),
                          Flexible(
                            child: Text(
                              'Connexion sécurisée par Firebase',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: DwaColors.inkFaint,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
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

class _AuthHeader extends StatelessWidget {
  const _AuthHeader({required this.isSignUp});

  final bool isSignUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const DwaIllustrationPlate(
          kind: DwaIllustrationKind.welcome,
          caption: 'PL. I · PHARMACIE FAMILIALE',
          height: 112,
        ),
        const SizedBox(height: DwaSpacing.md),
        const DwaBrandMark(size: 56, radius: 18),
        const SizedBox(height: DwaSpacing.md),
        Text(
          isSignUp ? 'Créer votre foyer' : 'Bon retour sur DwaBox',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: DwaSpacing.xxs),
        Text(
          isSignUp
              ? 'Un compte pour partager l’armoire et le pilulier de la '
                    'famille en toute sécurité.'
              : 'Connectez-vous pour retrouver votre armoire familiale.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: DwaColors.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _AuthDisclaimer extends StatelessWidget {
  const _AuthDisclaimer();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(DwaSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.warningSurface,
        borderRadius: BorderRadius.circular(DwaRadius.lg),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber, size: 20, color: AppColors.warning),
          const SizedBox(width: DwaSpacing.xs),
          Expanded(
            child: Text(
              medicalDisclaimer,
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF7C4A03),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small form that validates the recovery address before closing, so an empty
/// or malformed e-mail never reaches the authentication repository.
class _ResetPasswordDialog extends StatefulWidget {
  const _ResetPasswordDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Mot de passe oublié'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Indiquez l’adresse e-mail de votre compte : nous vous '
              'enverrons un lien de réinitialisation.',
            ),
            const SizedBox(height: DwaSpacing.md),
            TextFormField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              onFieldSubmitted: (_) => _send(),
              decoration: const InputDecoration(
                labelText: 'Adresse e-mail',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: (value) {
                final email = (value ?? '').trim();
                if (email.isEmpty) return 'Indiquez votre adresse e-mail.';
                if (!email.contains('@') || !email.contains('.')) {
                  return 'Adresse e-mail invalide.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _send, child: const Text('Envoyer')),
      ],
    );
  }
}
