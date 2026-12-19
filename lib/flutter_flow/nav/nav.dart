import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:page_transition/page_transition.dart';
import 'package:provider/provider.dart';
import '/backend/backend.dart';
import '/backend/schema/structs/index.dart';
import '/backend/schema/enums/enums.dart';

import '/auth/base_auth_user_provider.dart';

import '/backend/push_notifications/push_notifications_handler.dart'
    show PushNotificationsHandler;
import '/main.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/lat_lng.dart';
import '/flutter_flow/place.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'serialization_util.dart';

import '/index.dart';
import '/components/pages/devices_page/devices_page_widget.dart';
import '/components/pages/quiet_room_today/quiet_room_today_widget.dart';
import '/components/pages/quiet_room_auth/quiet_room_login_widget.dart';
import '/components/pages/quiet_room_library/quiet_room_library_widget.dart';
import '/components/pages/quiet_room_lesson/quiet_room_lesson_widget.dart';
import '/components/pages/quiet_room_practice/quiet_room_practice_widget.dart';
import '/components/pages/quiet_room_grammar/jp_study_kit.dart' show kFromCard;
import '/components/pages/quiet_room_grammar/quiet_room_drills_widget.dart';
import '/components/pages/quiet_room_grammar/quiet_room_grammar_widget.dart';
import '/components/pages/quiet_room_grammar/quiet_room_japanese_widget.dart';
import '/components/pages/quiet_room_grammar/quiet_room_speak_widget.dart';
import '/components/pages/quiet_room_mastery/discuss_list_widget.dart';
import '/components/pages/quiet_room_mastery/item_detail_widget.dart';
import '/components/pages/quiet_room_mastery/lesson_page_widget.dart';
import '/components/pages/quiet_room_mastery/lessons_path_widget.dart';
import '/components/pages/quiet_room_mastery/mastery_debug_widget.dart';
import '/components/pages/quiet_room_mastery/review_page.dart';
import '/components/pages/quiet_room_mastery/seed_confirm_widget.dart';
import '/components/pages/quiet_room_mastery/topic_page_widget.dart';
import '/components/pages/quiet_room_mastery/topics_widget.dart';
import '/components/pages/quiet_room_mastery/welcome_back_widget.dart';
import '/quiet_room/goals/all_goals_widget.dart';
import '/quiet_room/goals/big_goal_widget.dart';
import '/quiet_room/goals/goal_setup_widget.dart';
import '/quiet_room/goals/goal_tree_widget.dart';
import '/quiet_room/goals/north_star_tree_widget.dart';
import '/quiet_room/goals/self_assessment_widget.dart';
import '/quiet_room/goals/skill_detail_widget.dart';
import '/quiet_room/goals/starter_tree_widget.dart';
import '/quiet_room/lessons/lesson_session_page.dart'
    show LessonSessionPage, kLessonFromParam, kLessonParam, lessonFromTree;
import '/quiet_room/tree/your_tree_widget.dart' show YourTreeWidget;
import '/quiet_room/onboarding/first_day_step.dart'
    show onboardingFirstDaySteps;
import '/quiet_room/onboarding/goal_steps.dart'
    show firebaseOnboardingGoalSteps;
import '/quiet_room/onboarding/onboarding_gate.dart';
import '/quiet_room/onboarding/onboarding_state.dart'
    show firebaseOnboardingCheck;
import '/quiet_room/onboarding/onboarding_widget.dart'
    show FirebaseOnboardingWidget, OnboardingWidget;
import '/quiet_room/you_widget.dart' show YouWidget;

export 'package:go_router/go_router.dart';
export 'serialization_util.dart';

const kTransitionInfoKey = '__transition_info__';

GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class AppStateNotifier extends ChangeNotifier {
  AppStateNotifier._();

  static AppStateNotifier? _instance;
  static AppStateNotifier get instance => _instance ??= AppStateNotifier._();

  BaseAuthUser? initialUser;
  BaseAuthUser? user;
  bool showSplashImage = true;
  String? _redirectLocation;

  /// Determines whether the app will refresh and build again when a sign
  /// in or sign out happens. This is useful when the app is launched or
  /// on an unexpected logout. However, this must be turned off when we
  /// intend to sign in/out and then navigate or perform any actions after.
  /// Otherwise, this will trigger a refresh and interrupt the action(s).
  bool notifyOnAuthChange = true;

  bool get loading => user == null || showSplashImage;
  bool get loggedIn => user?.loggedIn ?? false;
  bool get initiallyLoggedIn => initialUser?.loggedIn ?? false;
  bool get shouldRedirect => loggedIn && _redirectLocation != null;

  String getRedirectLocation() => _redirectLocation!;
  bool hasRedirect() => _redirectLocation != null;
  void setRedirectLocationIfUnset(String loc) => _redirectLocation ??= loc;
  void clearRedirectLocation() => _redirectLocation = null;

  /// Mark as not needing to notify on a sign in / out when we intend
  /// to perform subsequent actions (such as navigation) afterwards.
  void updateNotifyOnAuthChange(bool notify) => notifyOnAuthChange = notify;

  void update(BaseAuthUser newUser) {
    final shouldUpdate =
        user?.uid == null || newUser.uid == null || user?.uid != newUser.uid;
    initialUser ??= newUser;
    user = newUser;
    // Refresh the app on auth change unless explicitly marked otherwise.
    // No need to update unless the user has changed.
    if (notifyOnAuthChange && shouldUpdate) {
      notifyListeners();
    }
    // Once again mark the notifier as needing to update on auth change
    // (in order to catch sign in / out events).
    updateNotifyOnAuthChange(true);
  }

  void stopShowingSplashImage() {
    showSplashImage = false;
    notifyListeners();
  }
}

GoRouter createRouter(AppStateNotifier appStateNotifier) => GoRouter(
      initialLocation: '/',
      debugLogDiagnostics: true,
      refreshListenable: appStateNotifier,
      navigatorKey: appNavigatorKey,
      // Signed out, the app opens on the login screen (plan 2026-11-30, Task 29, #306). The
      // course loads from the signed-in account, so a signed-out Japanese home had nothing to
      // show but a course error. `/`, `/homePage` and the error route all open the login, on
      // the phone and the web. Signed in, they open Today, or `/onboarding` until the
      // account is onboarded (onboarding plan Task 9). A sign-in at `/` re-runs the
      // builder through `refreshListenable`, and the login's own `goNamed` goes to
      // `homePage`, so either way the learner reaches the start gate.
      errorBuilder: (context, state) => _startScreen(appStateNotifier),
      routes: [
        FFRoute(
          name: '_initialize',
          path: '/',
          builder: (context, params) => _startScreen(appStateNotifier),
        ),
        FFRoute(
          name: InitialPageWidget.routeName,
          path: InitialPageWidget.routePath,
          builder: (context, params) => QuietRoomLaunchWidget(),
        ),
        FFRoute(
          // The Quiet Room sign-in. The Japanese home's Sign in to sync link opens it
          // with `next` set, so sign-in returns to study.
          name: QuietRoomLoginWidget.routeName,
          path: QuietRoomLoginWidget.routePath,
          builder: (context, params) => QuietRoomLoginWidget(
            next: params.getParam('next', ParamType.String),
          ),
        ),
        FFRoute(
          name: QuietRoomForgotPasswordWidget.routeName,
          path: QuietRoomForgotPasswordWidget.routePath,
          builder: (context, params) => const QuietRoomForgotPasswordWidget(),
        ),
        FFRoute(
          name: ForgotPasswordWidget.routeName,
          path: ForgotPasswordWidget.routePath,
          builder: (context, params) => ForgotPasswordWidget(),
        ),
        FFRoute(
          // Onboarding (onboarding plan Task 9). The start gate sends an account here until
          // its onboarding is done. It keeps the generated page's name and path, and the
          // generated OnboardingWidget is deleted. The Quiet Room onboarding steps fill it
          // (onboarding plan Task 14, onboarding_widget.dart), with the north star, goal,
          // habit and tree steps after the level (Task 15, goal_steps.dart), and the first
          // lesson step last (Task 16, first_day_step.dart).
          name: OnboardingWidget.routeName,
          path: OnboardingWidget.routePath,
          builder: (context, params) => FirebaseOnboardingWidget(laterSteps: {
            ...firebaseOnboardingGoalSteps(),
            ...onboardingFirstDaySteps(),
          }),
        ),
        FFRoute(
          name: HomePageWidget.routeName,
          path: HomePageWidget.routePath,
          // Signed out (or a guest), Today has no account to read, so a visitor who
          // opens /homePage directly gets the login instead, as at `/`.
          builder: (context, params) => _startScreen(appStateNotifier),
        ),
        FFRoute(
          name: LoginPageWidget.routeName,
          path: LoginPageWidget.routePath,
          builder: (context, params) => LoginPageWidget(),
        ),
        FFRoute(
          // The Quiet Room sign-up (onboarding plan Task 1, #387). It keeps the generated
          // page's name and path, so the generated SignupPageWidget stays in the tree unused.
          name: QuietRoomSignupWidget.routeName,
          path: QuietRoomSignupWidget.routePath,
          builder: (context, params) => const QuietRoomSignupWidget(),
        ),
        FFRoute(
          name: GroupsPageWidget.routeName,
          path: GroupsPageWidget.routePath,
          builder: (context, params) => GroupsPageWidget(
            groupFromPush: params.getParam(
              'groupFromPush',
              ParamType.DocumentReference,
              isList: false,
              collectionNamePath: ['groups'],
            ),
          ),
        ),
        FFRoute(
          name: LibraryPageWidget.routeName,
          path: LibraryPageWidget.routePath,
          builder: (context, params) => QuietRoomLibraryWidget(),
        ),
        // Registered so these two have URLs. Pushed imperatively they had none, so on web the
        // address bar never changed, refresh dropped the learner back to Today, and neither
        // screen could be linked.
        FFRoute(
          name: QuietRoomLessonWidget.routeName,
          path: QuietRoomLessonWidget.routePath,
          builder: (context, params) => QuietRoomLessonWidget(
            initialLesson: params.getParam('lesson', ParamType.int),
            initialWord: params.getParam('word', ParamType.String),
            fromCard: _fromCard(params),
          ),
        ),
        FFRoute(
          name: QuietRoomJapaneseWidget.routeName,
          path: QuietRoomJapaneseWidget.routePath,
          // The Japanese home by name. Each tab is a query on this path (Task 27: Today,
          // `?tab=lessons` and `?tab=topics`), because a tab tap is a `go` on the path the
          // home is on. QuietRoomJapaneseWidget runs `onLaunch` before it builds the home.
          builder: (context, params) => QuietRoomJapaneseWidget(
            tab: homeTabOf(params.getParam('tab', ParamType.String)),
          ),
        ),
        FFRoute(
          name: QuietRoomGrammarWidget.routeName,
          path: QuietRoomGrammarWidget.routePath,
          builder: (context, params) => QuietRoomGrammarWidget(
            initialLesson: params.getParam('lesson', ParamType.int),
            initialQuery: params.getParam('query', ParamType.String),
            initialPoint: params.getParam('point', ParamType.String),
            fromCard: _fromCard(params),
          ),
        ),
        FFRoute(
          name: QuietRoomDrillsWidget.routeName,
          path: QuietRoomDrillsWidget.routePath,
          builder: (context, params) => QuietRoomDrillsWidget(
            mode: params.getParam('mode', ParamType.String) ?? 'reference',
            table: params.getParam('table', ParamType.String),
            form: params.getParam('form', ParamType.String),
            pair: params.getParam('pair', ParamType.String),
            row: params.getParam('row', ParamType.String),
            fromCard: _fromCard(params),
          ),
        ),
        FFRoute(
          name: QuietRoomSpeakWidget.routeName,
          path: QuietRoomSpeakWidget.routePath,
          builder: (context, params) => QuietRoomSpeakWidget(
            lesson: params.getParam('lesson', ParamType.int),
          ),
        ),
        FFRoute(
          name: MasteryDebugWidget.routeName,
          path: MasteryDebugWidget.routePath,
          builder: (context, params) => const MasteryDebugWidget(),
        ),
        // The Review session's entry points (plan 2026-11-02, Task 20). Each resolves today's
        // launch itself (`onLaunch`), so a deep link or a refresh lands on the same day.
        FFRoute(
          name: QuietRoomReviewPage.routeName,
          path: QuietRoomReviewPage.routePath,
          builder: (context, params) => const QuietRoomReviewPage(),
        ),
        // Topics, the topic page and the item page (plan 2026-11-02, Task 23). Each reads the
        // record itself, so a deep link or a refresh lands on the same topic or item.
        FFRoute(
          name: QuietRoomTopicsWidget.routeName,
          path: QuietRoomTopicsWidget.routePath,
          builder: (context, params) => const QuietRoomTopicsWidget(),
        ),
        FFRoute(
          name: TopicPageWidget.routeName,
          path: TopicPageWidget.routePath,
          builder: (context, params) => TopicPageWidget(
            topicId: params.getParam('topic', ParamType.String) ?? '',
            particleId: params.getParam('particle', ParamType.String),
            fromCard: _fromCard(params),
          ),
        ),
        FFRoute(
          name: ItemDetailWidget.routeName,
          path: ItemDetailWidget.routePath,
          builder: (context, params) => ItemDetailWidget(
            itemId: params.getParam('item', ParamType.String) ?? '',
          ),
        ),
        // The Discuss with Mari list (plan 2026-11-06, Task 4), from Today's quiet links. It
        // reads the marks itself, so a refresh lands on the same list.
        FFRoute(
          name: DiscussListWidget.routeName,
          path: DiscussListWidget.routePath,
          builder: (context, params) => const DiscussListWidget(),
        ),
        // The lesson path and the lesson page (plan 2026-11-02, Task 26). Each reads the record
        // itself, so a deep link or a refresh lands on the same list or lesson.
        FFRoute(
          name: LessonsPathWidget.routeName,
          path: LessonsPathWidget.routePath,
          builder: (context, params) => const LessonsPathWidget(),
        ),
        FFRoute(
          name: LessonPageWidget.routeName,
          path: LessonPageWidget.routePath,
          builder: (context, params) => LessonPageWidget(
            lesson: params.getParam('lesson', ParamType.int) ??
                kPathFirstGrammarLesson,
            particleId: params.getParam('particle', ParamType.String),
            fromCard: _fromCard(params),
          ),
        ),
        // Your tree and the lesson session (plan 2026-12-16-lessons-and-learning-tree, Task
        // 11). Each reads the course's lessons and the record itself, so a link or a web
        // reload lands on the same tree or lesson.
        FFRoute(
          name: YourTreeWidget.routeName,
          path: YourTreeWidget.routePath,
          builder: (context, params) => const YourTreeWidget(),
        ),
        FFRoute(
          name: LessonSessionPage.routeName,
          path: LessonSessionPage.routePath,
          builder: (context, params) => LessonSessionPage(
            lessonId: params.getParam(kLessonParam, ParamType.String) ?? '',
            fromTree: lessonFromTree(
                params.getParam(kLessonFromParam, ParamType.String)),
          ),
        ),
        // The signed-in devices list (plan 2026-11-19, Task 7), from the profile page. It reads
        // the server itself and asks to sign in when nobody is, so a deep link lands safely.
        FFRoute(
          name: DevicesPageWidget.routeName,
          path: DevicesPageWidget.routePath,
          builder: (context, params) => const DevicesPageWidget(),
        ),
        FFRoute(
          name: WelcomeBackWidget.routeName,
          path: WelcomeBackWidget.routePath,
          builder: (context, params) => const WelcomeBackWidget(),
        ),
        FFRoute(
          name: SeedConfirmWidget.routeName,
          path: SeedConfirmWidget.routePath,
          builder: (context, params) => const SeedConfirmWidget(),
        ),
        FFRoute(
          name: QuietRoomPracticeWidget.routeName,
          path: QuietRoomPracticeWidget.routePath,
          builder: (context, params) => QuietRoomPracticeWidget(
            lesson: params.getParam('lesson', ParamType.int),
          ),
        ),
        // All goals, the goal tree and the skill detail (plan 2026-11-30, Task 15). Each reads
        // the account's goals itself, so a deep link or a refresh lands on the same goal or
        // skill. The tree with no goal is the Goals tab: the north star tree when any goal
        // supports another, else the main goal's tree (plan 2026-12-11 onboarding, Task 10).
        FFRoute(
          name: AllGoalsWidget.routeName,
          path: AllGoalsWidget.routePath,
          builder: (context, params) => const AllGoalsWidget(),
        ),
        FFRoute(
          name: GoalTreeWidget.routeName,
          path: GoalTreeWidget.routePath,
          builder: (context, params) {
            final goal = params.getParam<String>('goal', ParamType.String);
            return goal == null || goal.isEmpty
                ? const NorthStarTreeWidget()
                : GoalTreeWidget(goalId: goal);
          },
        ),
        FFRoute(
          name: SkillDetailWidget.routeName,
          path: SkillDetailWidget.routePath,
          builder: (context, params) => SkillDetailWidget(
            skillId: params.getParam('skill', ParamType.String) ?? '',
          ),
        ),
        // Setting a small goal (plan 2026-11-30, Task 16). With no `goal` it serves the main
        // goal, so a reload lands on the same setup.
        FFRoute(
          name: GoalSetupWidget.routeName,
          path: GoalSetupWidget.routePath,
          builder: (context, params) => GoalSetupWidget(
            bigGoalId: params.getParam('goal', ParamType.String),
            againSkillId: params.getParam('again', ParamType.String),
          ),
        ),
        // The starter tree for one big goal (plan 2026-12-09 starter tree, Task 8). With no
        // `goal` it serves the main goal. Nothing saves until the learner taps Save.
        FFRoute(
          name: StarterTreeWidget.routeName,
          path: StarterTreeWidget.routePath,
          builder: (context, params) => StarterTreeWidget(
            bigGoalId: params.getParam('goal', ParamType.String),
          ),
        ),
        // "I did it" for one small goal, and then-and-now on a big goal (plan 2026-11-30,
        // Task 17). Each reads the account's goals itself, so a reload lands on the same screen.
        FFRoute(
          name: SelfAssessmentWidget.routeName,
          path: SelfAssessmentWidget.routePath,
          builder: (context, params) => SelfAssessmentWidget(
            skillId: params.getParam('skill', ParamType.String) ?? '',
          ),
        ),
        FFRoute(
          name: ThenAndNowWidget.routeName,
          path: ThenAndNowWidget.routePath,
          builder: (context, params) => ThenAndNowWidget(
            goalId: params.getParam('goal', ParamType.String),
          ),
        ),
        // Setting a big goal, or pausing or dropping one (plan 2026-11-30, Task 24). With no
        // `goal` it sets a new big goal. With one it opens that goal's upkeep.
        FFRoute(
          name: BigGoalWidget.routeName,
          path: BigGoalWidget.routePath,
          builder: (context, params) => BigGoalWidget(
            goalId: params.getParam('goal', ParamType.String),
          ),
        ),
        // The You page, the nav bar's You tab (plan 2026-12-06 design update, Task 2). It
        // links to the old profile page, which stays routed.
        FFRoute(
          name: YouWidget.routeName,
          path: YouWidget.routePath,
          builder: (context, params) => const YouWidget(),
        ),
        FFRoute(
          name: LibraryDetailPageWidget.routeName,
          path: LibraryDetailPageWidget.routePath,
          builder: (context, params) => LibraryDetailPageWidget(
            articleRef: params.getParam(
              'articleRef',
              ParamType.DocumentReference,
              isList: false,
              collectionNamePath: ['articles'],
            ),
          ),
        ),
        FFRoute(
          name: ProfilePageWidget.routeName,
          path: ProfilePageWidget.routePath,
          builder: (context, params) => ProfilePageWidget(),
        ),
        FFRoute(
          name: ProgressPageWidget.routeName,
          path: ProgressPageWidget.routePath,
          builder: (context, params) => ProgressPageWidget(),
        ),
        FFRoute(
          name: Chat2DetailsWidget.routeName,
          path: Chat2DetailsWidget.routePath,
          asyncParams: {
            'chatRef': getDoc(['chats'], ChatsRecord.fromSnapshot),
            'group': getDoc(['groups'], GroupsRecord.fromSnapshot),
          },
          builder: (context, params) => Chat2DetailsWidget(
            chatRef: params.getParam(
              'chatRef',
              ParamType.Document,
            ),
            group: params.getParam(
              'group',
              ParamType.Document,
            ),
          ),
        ),
        FFRoute(
          name: Chat2MainWidget.routeName,
          path: Chat2MainWidget.routePath,
          builder: (context, params) => Chat2MainWidget(),
        ),
        FFRoute(
          name: Chat2InviteUsersWidget.routeName,
          path: Chat2InviteUsersWidget.routePath,
          asyncParams: {
            'chatRef': getDoc(['chats'], ChatsRecord.fromSnapshot),
          },
          builder: (context, params) => Chat2InviteUsersWidget(
            chatRef: params.getParam(
              'chatRef',
              ParamType.Document,
            ),
          ),
        ),
        FFRoute(
          name: ImageDetailsWidget.routeName,
          path: ImageDetailsWidget.routePath,
          asyncParams: {
            'chatMessage':
                getDoc(['chat_messages'], ChatMessagesRecord.fromSnapshot),
          },
          builder: (context, params) => ImageDetailsWidget(
            chatMessage: params.getParam(
              'chatMessage',
              ParamType.Document,
            ),
          ),
        ),
        FFRoute(
          name: FreeTrialScreenWidget.routeName,
          path: FreeTrialScreenWidget.routePath,
          builder: (context, params) => FreeTrialScreenWidget(),
        ),
        FFRoute(
          name: ExploreHabitsPageWidget.routeName,
          path: ExploreHabitsPageWidget.routePath,
          builder: (context, params) => ExploreHabitsPageWidget(
            articleRef: params.getParam(
              'articleRef',
              ParamType.DocumentReference,
              isList: false,
              collectionNamePath: ['articles'],
            ),
            categoryRef: params.getParam(
              'categoryRef',
              ParamType.DocumentReference,
              isList: false,
              collectionNamePath: ['categories'],
            ),
          ),
        ),
        FFRoute(
          name: CreateHabitPageWidget.routeName,
          path: CreateHabitPageWidget.routePath,
          asyncParams: {
            'existingHabit': getDoc(['habits'], HabitsRecord.fromSnapshot),
          },
          builder: (context, params) => CreateHabitPageWidget(
            existingHabit: params.getParam(
              'existingHabit',
              ParamType.Document,
            ),
            prefillWhy: params.getParam(
              'prefillWhy',
              ParamType.String,
            ),
            prefillPrompt: params.getParam(
              'prefillPrompt',
              ParamType.String,
            ),
            prefillBehavior: params.getParam(
              'prefillBehavior',
              ParamType.String,
            ),
            prefillCelebration: params.getParam(
              'prefillCelebration',
              ParamType.String,
            ),
          ),
        )
      ].map((r) => r.toRoute(appStateNotifier)).toList(),
      observers: [routeObserver],
    );

extension NavParamExtensions on Map<String, String?> {
  Map<String, String> get withoutNulls => Map.fromEntries(
        entries
            .where((e) => e.value != null)
            .map((e) => MapEntry(e.key, e.value!)),
      );
}

extension NavigationExtensions on BuildContext {
  void goNamedAuth(
    String name,
    bool mounted, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    Object? extra,
    bool ignoreRedirect = false,
  }) =>
      !mounted || GoRouter.of(this).shouldRedirect(ignoreRedirect)
          ? null
          : goNamed(
              name,
              pathParameters: pathParameters,
              queryParameters: queryParameters,
              extra: extra,
            );

  void pushNamedAuth(
    String name,
    bool mounted, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, String> queryParameters = const <String, String>{},
    Object? extra,
    bool ignoreRedirect = false,
  }) =>
      !mounted || GoRouter.of(this).shouldRedirect(ignoreRedirect)
          ? null
          : pushNamed(
              name,
              pathParameters: pathParameters,
              queryParameters: queryParameters,
              extra: extra,
            );

  void safePop() {
    // If there is only one route on the stack, navigate to the initial
    // page instead of popping.
    if (canPop()) {
      pop();
    } else {
      go('/');
    }
  }
}

extension GoRouterExtensions on GoRouter {
  AppStateNotifier get appState => AppStateNotifier.instance;
  void prepareAuthEvent([bool ignoreRedirect = false]) =>
      appState.hasRedirect() && !ignoreRedirect
          ? null
          : appState.updateNotifyOnAuthChange(false);
  bool shouldRedirect(bool ignoreRedirect) =>
      !ignoreRedirect && appState.hasRedirect();
  void clearRedirectLocation() => appState.clearRedirectLocation();
  void setRedirectLocationIfUnset(String location) =>
      appState.updateNotifyOnAuthChange(false);
}

extension _GoRouterStateExtensions on GoRouterState {
  Map<String, dynamic> get extraMap =>
      extra != null ? extra as Map<String, dynamic> : {};
  Map<String, dynamic> get allParams => <String, dynamic>{}
    ..addAll(pathParameters)
    ..addAll(uri.queryParameters)
    ..addAll(extraMap);
  TransitionInfo get transitionInfo => extraMap.containsKey(kTransitionInfoKey)
      ? extraMap[kTransitionInfoKey] as TransitionInfo
      : TransitionInfo.appDefault();
}

class FFParameters {
  FFParameters(this.state, [this.asyncParams = const {}]);

  final GoRouterState state;
  final Map<String, Future<dynamic> Function(String)> asyncParams;

  Map<String, dynamic> futureParamValues = {};

  // Parameters are empty if the params map is empty or if the only parameter
  // present is the special extra parameter reserved for the transition info.
  bool get isEmpty =>
      state.allParams.isEmpty ||
      (state.allParams.length == 1 &&
          state.extraMap.containsKey(kTransitionInfoKey));
  bool isAsyncParam(MapEntry<String, dynamic> param) =>
      asyncParams.containsKey(param.key) && param.value is String;
  bool get hasFutures => state.allParams.entries.any(isAsyncParam);
  Future<bool> completeFutures() => Future.wait(
        state.allParams.entries.where(isAsyncParam).map(
          (param) async {
            final doc = await asyncParams[param.key]!(param.value)
                .onError((_, __) => null);
            if (doc != null) {
              futureParamValues[param.key] = doc;
              return true;
            }
            return false;
          },
        ),
      ).onError((_, __) => [false]).then((v) => v.every((e) => e));

  dynamic getParam<T>(
    String paramName,
    ParamType type, {
    bool isList = false,
    List<String>? collectionNamePath,
    StructBuilder<T>? structBuilder,
  }) {
    if (futureParamValues.containsKey(paramName)) {
      return futureParamValues[paramName];
    }
    if (!state.allParams.containsKey(paramName)) {
      return null;
    }
    final param = state.allParams[paramName];
    // Got parameter from `extras`, so just directly return it.
    if (param is! String) {
      return param;
    }
    // Return serialized value.
    return deserializeParam<T>(
      param,
      type,
      isList,
      collectionNamePath: collectionNamePath,
      structBuilder: structBuilder,
    );
  }
}

class FFRoute {
  const FFRoute({
    required this.name,
    required this.path,
    required this.builder,
    this.requireAuth = false,
    this.asyncParams = const {},
    this.routes = const [],
  });

  final String name;
  final String path;
  final bool requireAuth;
  final Map<String, Future<dynamic> Function(String)> asyncParams;
  final Widget Function(BuildContext, FFParameters) builder;
  final List<GoRoute> routes;

  GoRoute toRoute(AppStateNotifier appStateNotifier) => GoRoute(
        name: name,
        path: path,
        redirect: (context, state) {
          if (appStateNotifier.shouldRedirect) {
            final redirectLocation = appStateNotifier.getRedirectLocation();
            appStateNotifier.clearRedirectLocation();
            return redirectLocation;
          }

          if (requireAuth && !appStateNotifier.loggedIn) {
            appStateNotifier.setRedirectLocationIfUnset(state.uri.toString());
            return '/initialPage';
          }
          return null;
        },
        pageBuilder: (context, state) {
          fixStatusBarOniOS16AndBelow(context);
          final ffParams = FFParameters(state, asyncParams);
          // A document named in the URL loads before its screen builds. The phone passes
          // documents in `extra`, but a web reload keeps only the URL, and these screens
          // read their document with `!` (plan 2026-11-19, Task 14). go_router runs this
          // pageBuilder again on every rebuild, so the load lives in a page-scoped state
          // that starts it once and keeps the screen's own state.
          final page = ffParams.hasFutures
              ? _AsyncParamsPage(params: ffParams, builder: builder)
              : builder(context, ffParams);
          final child = appStateNotifier.loading
              ? Container(
                  color: FlutterFlowTheme.of(context).tertiary,
                  child: Image.asset(
                    'assets/images/Habit_Craft_Logo_File-06.png',
                    fit: BoxFit.fitWidth,
                  ),
                )
              : PushNotificationsHandler(child: page);

          final transitionInfo = state.transitionInfo;
          return transitionInfo.hasTransition
              ? CustomTransitionPage(
                  key: state.pageKey,
                  name: state.name,
                  child: child,
                  transitionDuration: transitionInfo.duration,
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) =>
                          PageTransition(
                    type: transitionInfo.transitionType,
                    duration: transitionInfo.duration,
                    reverseDuration: transitionInfo.duration,
                    alignment: transitionInfo.alignment,
                    child: child,
                  ).buildTransitions(
                    context,
                    animation,
                    secondaryAnimation,
                    child,
                  ),
                )
              : MaterialPage(
                  key: state.pageKey, name: state.name, child: child);
        },
        routes: routes,
      );
}

/// Loads a page's URL-named documents once and then builds the screen.
///
/// go_router calls every page's pageBuilder on each router rebuild, such as a push or a
/// pop over this page, and each call makes a new [FFParameters]. A new load per call
/// would show the placeholder again and rebuild the screen with its state lost. So
/// [initState] starts [FFParameters.completeFutures] once, and each later build copies
/// the loaded documents into that build's [FFParameters]. The placeholder shows only
/// until the one load completes. A changed document id in the URL starts a new load.
class _AsyncParamsPage extends StatefulWidget {
  const _AsyncParamsPage({required this.params, required this.builder});

  final FFParameters params;
  final Widget Function(BuildContext, FFParameters) builder;

  @override
  State<_AsyncParamsPage> createState() => _AsyncParamsPageState();
}

class _AsyncParamsPageState extends State<_AsyncParamsPage> {
  late FFParameters _loading;
  Map<String, dynamic>? _loaded;
  var _generation = 0;

  static Map<String, dynamic> _asyncValues(FFParameters params) =>
      Map.fromEntries(
          params.state.allParams.entries.where(params.isAsyncParam));

  void _load(FFParameters params) {
    final generation = ++_generation;
    _loading = params;
    _loaded = null;
    params.completeFutures().whenComplete(() {
      if (mounted && generation == _generation) {
        setState(() => _loaded = Map.of(params.futureParamValues));
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _load(widget.params);
  }

  @override
  void didUpdateWidget(covariant _AsyncParamsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = _asyncValues(_loading);
    final after = _asyncValues(widget.params);
    final same = before.length == after.length &&
        before.entries.every((e) => after[e.key] == e.value);
    if (!same) {
      _load(widget.params);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loaded = _loaded;
    if (loaded == null) {
      return Container(color: FlutterFlowTheme.of(context).primaryBackground);
    }
    final params = widget.params;
    params.futureParamValues.addAll(loaded);
    return widget.builder(context, params);
  }
}

class TransitionInfo {
  const TransitionInfo({
    required this.hasTransition,
    this.transitionType = PageTransitionType.fade,
    this.duration = const Duration(milliseconds: 300),
    this.alignment,
  });

  final bool hasTransition;
  final PageTransitionType transitionType;
  final Duration duration;
  final Alignment? alignment;

  static TransitionInfo appDefault() => TransitionInfo(hasTransition: false);
}

class RootPageContext {
  const RootPageContext(this.isRootPage, [this.errorRoute]);
  final bool isRootPage;
  final String? errorRoute;

  static bool isInactiveRootPage(BuildContext context) {
    final rootPageContext = context.read<RootPageContext?>();
    final isRootPage = rootPageContext?.isRootPage ?? false;
    final location = GoRouterState.of(context).uri.toString();
    return isRootPage &&
        location != '/' &&
        location != rootPageContext?.errorRoute;
  }

  static Widget wrap(Widget child, {String? errorRoute}) => Provider.value(
        value: RootPageContext(true, errorRoute),
        child: child,
      );
}

extension GoRouterLocationExtension on GoRouter {
  String getCurrentLocation() {
    final RouteMatch lastMatch = routerDelegate.currentConfiguration.last;
    final RouteMatchList matchList = lastMatch is ImperativeRouteMatch
        ? lastMatch.matches
        : routerDelegate.currentConfiguration;
    return matchList.uri.toString();
  }
}

/// Whether a practice card opened the route (`from=card`, plan 2026-11-06, Task 1): the lesson
/// screens then show the "Back to practice" bar. Any other value, or none, is the plain entry.
bool _fromCard(FFParameters params) =>
    params.getParam('from', ParamType.String) == kFromCard;

/// The screen `/`, `/homePage` and the error route open (Task 29): signed out, the login.
/// With no `next`, a sign-in from it goes to `homePage`. Signed in, the onboarding gate
/// (onboarding plan Task 9): Today once the account is onboarded, else `/onboarding`.
Widget _startScreen(AppStateNotifier appStateNotifier) {
  if (!appStateNotifier.loggedIn) return const QuietRoomLoginWidget();
  final uid = appStateNotifier.user?.uid ?? '';
  if (uid.isEmpty) return const QuietRoomTodayWidget();
  return OnboardingGate(
    key: ValueKey('onboarding-gate-$uid'),
    uid: uid,
    check: firebaseOnboardingCheck,
    child: const QuietRoomTodayWidget(),
  );
}
