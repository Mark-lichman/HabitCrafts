import '/auth/firebase_auth/auth_util.dart';
import '/backend/backend.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/custom_code/widgets/index.dart' as custom_widgets;
import 'package:flutter/material.dart';
import 'goal_habit_list_item_model.dart';
export 'goal_habit_list_item_model.dart';

/// The signed-in user's active habits, one sliding row each.
///
/// Habits used to be grouped under a `goals` document each. That record is
/// retired, so this lists every unfinished habit of the user in one column.
class GoalHabitListItemWidget extends StatefulWidget {
  const GoalHabitListItemWidget({
    super.key,
    required this.showFinishedSnackbarAction,
    required this.showCompletedSnackbarAction,
  });

  final Future Function()? showFinishedSnackbarAction;
  final Future Function()? showCompletedSnackbarAction;

  @override
  State<GoalHabitListItemWidget> createState() =>
      _GoalHabitListItemWidgetState();
}

class _GoalHabitListItemWidgetState extends State<GoalHabitListItemWidget> {
  late GoalHabitListItemModel _model;

  @override
  void setState(VoidCallback callback) {
    super.setState(callback);
    _model.onUpdate();
  }

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => GoalHabitListItemModel());

    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.maybeDispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<HabitsRecord>>(
      stream: queryHabitsRecord(
        queryBuilder: (habitsRecord) => habitsRecord
            .where(
              'user',
              isEqualTo: currentUserReference,
            )
            .where(
              'is_finished',
              isEqualTo: false,
            ),
      ),
      builder: (context, snapshot) {
        // Customize what your widget looks like when it's loading.
        if (!snapshot.hasData) {
          return Center(
            child: SizedBox(
              width: 40.0,
              height: 40.0,
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  FlutterFlowTheme.of(context).primary,
                ),
              ),
            ),
          );
        }
        final habits = snapshot.data!;

        return Padding(
          padding: EdgeInsetsDirectional.fromSTEB(0.0, 0.0, 0.0, 5.0),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            children: List.generate(habits.length, (habitsIndex) {
              final habit = habits[habitsIndex];
              return Container(
                width: double.infinity,
                height: 80.0,
                child: custom_widgets.SlidingListItemWidget(
                  width: double.infinity,
                  height: 80.0,
                  title: habit.behavior,
                  habit: habit,
                  finishAction: () async {
                    logFirebaseEvent(
                        'GOAL_HABIT_LIST_ITEM_Container_nlja7ken_');
                    logFirebaseEvent('SlidingListItemWidget_action_block');
                    await _model.finishHabitActionBlock(
                      context,
                      habit: habit,
                    );
                    logFirebaseEvent('SlidingListItemWidget_execute_callback');
                    await widget.showFinishedSnackbarAction?.call();
                  },
                  editAction: () async {
                    logFirebaseEvent(
                        'GOAL_HABIT_LIST_ITEM_Container_nlja7ken_');
                    logFirebaseEvent('SlidingListItemWidget_action_block');
                    await _model.editHabitActionBlock(
                      context,
                      habit: habit,
                    );
                  },
                  completeAction: () async {
                    logFirebaseEvent(
                        'GOAL_HABIT_LIST_ITEM_Container_nlja7ken_');
                    logFirebaseEvent('SlidingListItemWidget_action_block');
                    await _model.completeHabitActionBlock(
                      context,
                      habit: habit,
                    );
                    logFirebaseEvent('SlidingListItemWidget_execute_callback');
                    await widget.showCompletedSnackbarAction?.call();
                  },
                ),
              );
            }).divide(SizedBox(height: 5.0)),
          ),
        );
      },
    );
  }
}
