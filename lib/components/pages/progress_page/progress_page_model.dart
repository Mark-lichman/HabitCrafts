import '/components/bottom_nav_bar_component_widget.dart';
import '/components/group_components/in_app_notification_component/in_app_notification_component_widget.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'progress_page_widget.dart' show ProgressPageWidget;
import 'package:flutter/material.dart';

class ProgressPageModel extends FlutterFlowModel<ProgressPageWidget> {
  ///  State fields for stateful widgets in this page.

  // Model for bottomNavBarComponent component.
  late BottomNavBarComponentModel bottomNavBarComponentModel;
  // Model for inAppNotificationComponent component.
  late InAppNotificationComponentModel inAppNotificationComponentModel;

  @override
  void initState(BuildContext context) {
    bottomNavBarComponentModel =
        createModel(context, () => BottomNavBarComponentModel());
    inAppNotificationComponentModel =
        createModel(context, () => InAppNotificationComponentModel());
  }

  @override
  void dispose() {
    bottomNavBarComponentModel.dispose();
    inAppNotificationComponentModel.dispose();
  }
}
