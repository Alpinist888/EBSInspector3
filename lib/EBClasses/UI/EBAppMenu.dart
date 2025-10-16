// @formatter:off

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../../main.dart';
import '../Database/EBAuth.dart';
import '../Other/EBAppController.dart';
import 'EBAppMenuItems.dart';
import 'EBAuthView.dart';

class EBAppMenu extends StatefulWidget {
  EBAppMenu({super.key});
  static int activeMenuItem = 0; // Active tab number.  Initially 0.  Updated with tab selects and appController.
  int selectedItem = 0;

  @override
  _EBAppMenuState createState() => _EBAppMenuState();
}

class _EBAppMenuState extends State<EBAppMenu> {

  @override
  void initState() {
    appController.addListener(reload);
    super.initState();
    addSentryScope();
  }

  Future<void> addSentryScope() async {
    final connectionType = await addNetworkInfoToSentry();

    Sentry.configureScope((scope) {
      scope.setTag('connection_type', connectionType);
      scope.setUser(
        SentryUser(
          id: EBAuth.userCredentials["AccountID"],
          username: EBAuth.userCredentials["UserName"],
          data: {
            'fullName': EBAuth.userCredentials['FullName'],
            'userGroup': EBAuth.userCredentials['UserGroup'],
            'templateName': EBAuth.templateName,
            'accountName': EBAuth.accountName,
          },
        ),
      );
    });
  }

  @override
  void dispose() {
    appController.removeListener(reload);
    super.dispose();
  }

  void reload() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (EBAuth.templateName == "authenticate" || EBAuth.templateName == "register" || EBAuth.templateName == "offlineLaunch") {
      return const EbAuthView();
    } else {
      if (!EBAppController.compiledTemplate.containsKey("AppMenu")) {
        print("*** EBAppMenu error - There is no 'AppMenu' section in compiled template '${EBAuth.templateName}'");
      }
      return EbAppMenuItems();
    }
  }
}
