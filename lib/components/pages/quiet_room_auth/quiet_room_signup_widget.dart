// HAND-WRITTEN. Not FlutterFlow output, so S3 has nothing to adopt.
//
// The Quiet Room sign-up page (onboarding plan 2026-12-11, Task 1, #387). It replaces the
// generated SignupPageWidget at the `/signupPage` route, in the login's chrome: name, email,
// password, one loud Create account, then Google (and Apple on iOS). The generated page stays
// in the tree, unrouted.
//
// It is a part of quiet_room_login_widget.dart, so the two screens share one set of private
// widgets and cannot drift apart. [AccountSetup] and [QuietRoomAuthEntry] live here too: every
// sign-in on either screen runs the same setup (#386).

part of 'quiet_room_login_widget.dart';

/// The sign-in calls the entry screens make. Each field is a test seam, and
/// [QuietRoomAuthEntry.live] is the app: the shared `authManager` and [AccountSetup].
class QuietRoomAuthEntry {
  const QuietRoomAuthEntry({
    required this.signInWithEmail,
    required this.createAccountWithEmail,
    required this.signInWithGoogle,
    required this.signInWithApple,
    required this.setUpAccount,
    required this.showApple,
  });

  factory QuietRoomAuthEntry.live() => QuietRoomAuthEntry(
        signInWithEmail: authManager.signInWithEmail,
        createAccountWithEmail: authManager.createAccountWithEmail,
        signInWithGoogle: authManager.signInWithGoogle,
        signInWithApple: authManager.signInWithApple,
        setUpAccount: const AccountSetup().run,
        showApple: isiOS,
      );

  /// Each returns null on a failure, which the auth manager has already shown.
  final Future<BaseAuthUser?> Function(
      BuildContext context, String email, String password) signInWithEmail;
  final Future<BaseAuthUser?> Function(
          BuildContext context, String email, String password)
      createAccountWithEmail;
  final Future<BaseAuthUser?> Function(BuildContext context) signInWithGoogle;
  final Future<BaseAuthUser?> Function(BuildContext context) signInWithApple;

  /// Runs after every successful sign-in. [name] is the sign-up form's name, else null.
  final Future<void> Function(BaseAuthUser user, {String? name}) setUpAccount;

  /// Apple sign-in is offered on iOS only.
  final bool showApple;
}

/// The setup every sign-in runs, kept from the generated pages: the sign-up form saves the
/// name to `users/{uid}`, and the account gets its group search row when it has none.
/// Without that row the user is invisible to group search. The generated pages also set an
/// onboard flag, which is retired: the start gate reads the account's onboarding document
/// instead (lib/quiet_room/onboarding/onboarding_gate.dart, onboarding plan Task 9).
///
/// Before this plan only the email paths ran it, so a new Google or Apple account had no
/// search row (#386). The search row names the user by the form name, else the provider's
/// name, else the profile name. Each seam defaults to the live store.
class AccountSetup {
  const AccountSetup({
    this.saveName = _liveSaveName,
    this.countSearchRows = _liveCountSearchRows,
    this.addSearchRow = _liveAddSearchRow,
    this.fallbackName = _liveFallbackName,
  });

  final Future<void> Function(String uid, String name) saveName;
  final Future<int> Function(String uid) countSearchRows;
  final Future<void> Function(String uid, String searchTerm) addSearchRow;
  final String Function() fallbackName;

  Future<void> run(BaseAuthUser user, {String? name}) async {
    final uid = user.uid;
    if (uid == null || uid.isEmpty) return;
    final typed = name?.trim() ?? '';
    if (typed.isNotEmpty) await saveName(uid, typed);

    if (await countSearchRows(uid) > 0) return;
    final own = user.displayName?.trim() ?? '';
    await addSearchRow(
        uid,
        typed.isNotEmpty
            ? typed
            : own.isNotEmpty
                ? own
                : fallbackName());
  }

  static Future<void> _liveSaveName(String uid, String name) =>
      UsersRecord.collection
          .doc(uid)
          .update(createUsersRecordData(displayName: name));

  static Future<int> _liveCountSearchRows(String uid) =>
      queryUserGroupSearchRecordCount(
        queryBuilder: (r) =>
            r.where('user', isEqualTo: UsersRecord.collection.doc(uid)),
      );

  static Future<void> _liveAddSearchRow(String uid, String searchTerm) =>
      UserGroupSearchRecord.collection.doc().set(
            createUserGroupSearchRecordData(
              searchTerm: searchTerm,
              user: UsersRecord.collection.doc(uid),
            ),
          );

  static String _liveFallbackName() => currentUserDisplayName;
}

/// The reason a failed [AccountSetup] carries to the crash reporter.
const kAccountSetupFailureReason = 'sign-in: account setup failed';

/// Runs [QuietRoomAuthEntry.setUpAccount] and reports a failure instead of throwing it.
///
/// The setup is best-effort. The user is already signed in, and `prepareAuthEvent` has
/// stopped the router redirect, so a throw here would strand them on the entry screen. A
/// missed search row is added at the next sign-in, because [AccountSetup.run] checks for it
/// on every sign-in.
Future<void> _setUpOrReport(QuietRoomAuthEntry entry, BaseAuthUser user,
    {String? name}) async {
  try {
    await entry.setUpAccount(user, name: name);
  } catch (e, s) {
    reportCaught(e, s, reason: kAccountSetupFailureReason);
  }
}

String? _checkEmail(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return 'Enter your email address.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) {
    return 'That does not look like an email address.';
  }
  return null;
}

class QuietRoomSignupWidget extends StatefulWidget {
  const QuietRoomSignupWidget({super.key, this.entry});

  /// The sign-in calls and the account setup. Null is the live app, a test passes fakes.
  @visibleForTesting
  final QuietRoomAuthEntry? entry;

  /// The generated page's route name and path, so every generated caller still lands here.
  static String routeName = 'signupPage';
  static String routePath = '/signupPage';

  @override
  State<QuietRoomSignupWidget> createState() => _QuietRoomSignupWidgetState();
}

class _QuietRoomSignupWidgetState extends State<QuietRoomSignupWidget> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  late final QuietRoomAuthEntry _entry =
      widget.entry ?? QuietRoomAuthEntry.live();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Signs in through [signIn], runs the setup with [name], then opens Today. A null user
  /// is a failure the auth manager has already shown, so the page stays.
  Future<void> _enter(Future<BaseAuthUser?> Function() signIn,
      {String? name}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      GoRouter.of(context).prepareAuthEvent();
      final user = await signIn();
      if (user == null) return;
      await _setUpOrReport(_entry, user, name: name);
      if (!mounted) return;
      context.goNamed(HomePageWidget.routeName);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await _enter(
      () => _entry.createAccountWithEmail(
          context, _email.text.trim(), _password.text),
      name: _name.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = QuietRoomTokens.of(context);
    return _Shell(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _mark(t),
            const SizedBox(height: 26),
            Text(
              'Create your account',
              textAlign: TextAlign.center,
              style: GoogleFonts.fraunces(
                fontSize: 26,
                fontWeight: FontWeight.w600,
                letterSpacing: 26 * -0.015,
                height: 1.15,
                color: t.inkStrong,
              ),
            ),
            const SizedBox(height: 26),
            _Field(
              controller: _name,
              label: 'Name',
              keyboardType: TextInputType.name,
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Enter your name.' : null,
            ),
            const SizedBox(height: 12),
            _Field(
              controller: _email,
              label: 'Email',
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: _checkEmail,
            ),
            const SizedBox(height: 12),
            // Firebase refuses a password under 6 characters, so say so before it does.
            _Field(
              controller: _password,
              label: 'Password',
              obscure: true,
              textInputAction: TextInputAction.done,
              validator: (v) =>
                  (v ?? '').length < 6 ? 'Use at least 6 characters.' : null,
            ),
            const SizedBox(height: 20),
            _PrimaryButton(
                label: 'Create account', busy: _busy, onPressed: _create),
            const SizedBox(height: 18),
            _orRule(t),
            const SizedBox(height: 18),
            _SecondaryButton(
              label: 'Continue with Google',
              icon: Icons.g_mobiledata_rounded,
              onPressed: _busy
                  ? null
                  : () => _enter(() => _entry.signInWithGoogle(context)),
            ),
            if (_entry.showApple) ...[
              const SizedBox(height: 10),
              _SecondaryButton(
                label: 'Continue with Apple',
                icon: Icons.apple,
                onPressed: _busy
                    ? null
                    : () => _enter(() => _entry.signInWithApple(context)),
              ),
            ],
            const SizedBox(height: 14),
            Center(
              child: TextButton(
                onPressed: () => context.safePop(),
                child: Text('Have an account? Log in',
                    style: GoogleFonts.schibstedGrotesk(
                        fontSize: 13.5, color: t.brand600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
