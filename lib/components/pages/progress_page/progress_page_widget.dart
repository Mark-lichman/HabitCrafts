import '/auth/firebase_auth/auth_util.dart';
import '/backend/backend.dart';
import '/components/bottom_nav_bar_component_widget.dart';
import '/components/group_components/in_app_notification_component/in_app_notification_component_widget.dart';
import '/components/notes_modal_component/notes_modal_component_widget.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/flutter_flow_widgets.dart';
import 'dart:ui';
import '/custom_code/widgets/index.dart' as custom_widgets;
import '/index.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'progress_page_model.dart';
export 'progress_page_model.dart';

/// The habit progress screen: the habit line chart and the activity calendar.
///
/// It had a second tab, Lifestyle, with the activity list and the removed
/// habits. Life areas left the app (D12), so the screen shows the summary only.
class ProgressPageWidget extends StatefulWidget {
  const ProgressPageWidget({super.key});

  static String routeName = 'progressPage';
  static String routePath = '/progressPage';

  @override
  State<ProgressPageWidget> createState() => _ProgressPageWidgetState();
}

class _ProgressPageWidgetState extends State<ProgressPageWidget> {
  late ProgressPageModel _model;

  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _model = createModel(context, () => ProgressPageModel());

    logFirebaseEvent('screen_view',
        parameters: {'screen_name': 'progressPage'});
    WidgetsBinding.instance.addPostFrameCallback((_) => safeSetState(() {}));
  }

  @override
  void dispose() {
    _model.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    context.watch<FFAppState>();

    return GestureDetector(
      onTap: () {
        FocusScope.of(context).unfocus();
        FocusManager.instance.primaryFocus?.unfocus();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: FlutterFlowTheme.of(context).primaryBackground,
        body: Align(
          alignment: AlignmentDirectional(0.0, -1.0),
          child: Container(
            constraints: BoxConstraints(
              maxWidth: FFAppConstants.maxWidthForWeb.toDouble(),
            ),
            decoration: BoxDecoration(),
            child: Stack(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Align(
                      alignment: AlignmentDirectional(1.0, -1.0),
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                            0.0, 40.0, 10.0, 0.0),
                        child: FFButtonWidget(
                          onPressed: () async {
                            logFirebaseEvent('PROGRESS_PAGE_PAGE__BTN_ON_TAP');
                            logFirebaseEvent('Button_navigate_to');

                            context.pushNamed(ProfilePageWidget.routeName);
                          },
                          text: '',
                          icon: Icon(
                            Icons.person_2,
                            size: 15.0,
                          ),
                          options: FFButtonOptions(
                            width: 40.0,
                            height: 40.0,
                            padding: EdgeInsetsDirectional.fromSTEB(
                                8.0, 0.0, 0.0, 0.0),
                            iconPadding: EdgeInsetsDirectional.fromSTEB(
                                0.0, 0.0, 0.0, 0.0),
                            iconColor: FlutterFlowTheme.of(context).grayDark,
                            color: FlutterFlowTheme.of(context)
                                .secondaryBackground,
                            textStyle: FlutterFlowTheme.of(context)
                                .titleSmall
                                .override(
                                  font: GoogleFonts.poppins(
                                    fontWeight: FlutterFlowTheme.of(context)
                                        .titleSmall
                                        .fontWeight,
                                    fontStyle: FlutterFlowTheme.of(context)
                                        .titleSmall
                                        .fontStyle,
                                  ),
                                  color: Colors.white,
                                  letterSpacing: 0.0,
                                  fontWeight: FlutterFlowTheme.of(context)
                                      .titleSmall
                                      .fontWeight,
                                  fontStyle: FlutterFlowTheme.of(context)
                                      .titleSmall
                                      .fontStyle,
                                ),
                            elevation: 3.0,
                            borderSide: BorderSide(
                              color: Colors.transparent,
                              width: 1.0,
                            ),
                            borderRadius: BorderRadius.circular(20.0),
                          ),
                        ),
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional(0.0, 0.0),
                      child: Padding(
                        padding:
                            EdgeInsetsDirectional.fromSTEB(0.0, 30.0, 0.0, 0.0),
                        child: Text(
                          'Progress',
                          style:
                              FlutterFlowTheme.of(context).titleMedium.override(
                                    font: GoogleFonts.poppins(
                                      fontWeight: FlutterFlowTheme.of(context)
                                          .titleMedium
                                          .fontWeight,
                                      fontStyle: FlutterFlowTheme.of(context)
                                          .titleMedium
                                          .fontStyle,
                                    ),
                                    letterSpacing: 0.0,
                                    fontWeight: FlutterFlowTheme.of(context)
                                        .titleMedium
                                        .fontWeight,
                                    fontStyle: FlutterFlowTheme.of(context)
                                        .titleMedium
                                        .fontStyle,
                                  ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsetsDirectional.fromSTEB(
                            10.0, 0.0, 10.0, 0.0),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.max,
                            children: [
                              Padding(
                                padding: EdgeInsetsDirectional.fromSTEB(
                                    0.0, 10.0, 0.0, 0.0),
                                child: StreamBuilder<List<HabitsRecord>>(
                                  stream: queryHabitsRecord(
                                    queryBuilder: (habitsRecord) =>
                                        habitsRecord.where(
                                      'user',
                                      isEqualTo: currentUserReference,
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
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                              FlutterFlowTheme.of(context)
                                                  .primary,
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                    List<HabitsRecord>
                                        progressLineChartWidgetHabitsRecordList =
                                        snapshot.data!;

                                    return Container(
                                      width: double.infinity,
                                      height: 231.0,
                                      child: custom_widgets
                                          .ProgressLineChartWidget(
                                        width: double.infinity,
                                        height: 231.0,
                                        habits:
                                            progressLineChartWidgetHabitsRecordList,
                                      ),
                                    );
                                  },
                                ),
                              ),
                              Builder(
                                builder: (context) => Padding(
                                  padding: EdgeInsetsDirectional.fromSTEB(
                                      0.0, 10.0, 0.0, 0.0),
                                  child:
                                      StreamBuilder<List<UserActivityRecord>>(
                                    stream: queryUserActivityRecord(
                                      parent: currentUserReference,
                                      queryBuilder: (userActivityRecord) =>
                                          userActivityRecord.orderBy('created'),
                                    ),
                                    builder: (context, snapshot) {
                                      // Customize what your widget looks like when it's loading.
                                      if (!snapshot.hasData) {
                                        return Center(
                                          child: SizedBox(
                                            width: 40.0,
                                            height: 40.0,
                                            child: CircularProgressIndicator(
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                FlutterFlowTheme.of(context)
                                                    .primary,
                                              ),
                                            ),
                                          ),
                                        );
                                      }
                                      List<UserActivityRecord>
                                          progressCalendarWidgetUserActivityRecordList =
                                          snapshot.data!;

                                      return Container(
                                        width: double.infinity,
                                        height: 400.0,
                                        child: custom_widgets
                                            .ProgressCalendarWidget(
                                          width: double.infinity,
                                          height: 400.0,
                                          activites:
                                              progressCalendarWidgetUserActivityRecordList,
                                          displayNotesCallback: () async {
                                            logFirebaseEvent(
                                                'PROGRESS_Container_rrisgy8a_CALLBACK');
                                            logFirebaseEvent(
                                                'ProgressCalendarWidget_alert_dialog');
                                            await showDialog(
                                              context: context,
                                              builder: (dialogContext) {
                                                return Dialog(
                                                  elevation: 0,
                                                  insetPadding: EdgeInsets.zero,
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  alignment:
                                                      AlignmentDirectional(
                                                              0.0, 0.0)
                                                          .resolve(
                                                              Directionality.of(
                                                                  context)),
                                                  child: GestureDetector(
                                                    onTap: () {
                                                      FocusScope.of(
                                                              dialogContext)
                                                          .unfocus();
                                                      FocusManager
                                                          .instance.primaryFocus
                                                          ?.unfocus();
                                                    },
                                                    child:
                                                        NotesModalComponentWidget(
                                                      activityRef: FFAppState()
                                                          .tempActivityRef!,
                                                    ),
                                                  ),
                                                );
                                              },
                                            );
                                          },
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ].addToEnd(SizedBox(height: 130.0)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: AlignmentDirectional(0.0, 1.0),
                  child: Container(
                    height: 110.0,
                    decoration: BoxDecoration(),
                    child: wrapWithModel(
                      model: _model.bottomNavBarComponentModel,
                      updateCallback: () => safeSetState(() {}),
                      child: BottomNavBarComponentWidget(
                        selectedPageIndex: 2,
                        hidden: false,
                        plusButtonVisible: true,
                        plusButtonAction: () async {
                          logFirebaseEvent(
                              'PROGRESS_Container_mbql4eji_CALLBACK');
                          logFirebaseEvent('bottomNavBarComponent_navigate_to');

                          context.pushNamed(CreateHabitPageWidget.routeName);
                        },
                      ),
                    ),
                  ),
                ),
                wrapWithModel(
                  model: _model.inAppNotificationComponentModel,
                  updateCallback: () => safeSetState(() {}),
                  child: InAppNotificationComponentWidget(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
