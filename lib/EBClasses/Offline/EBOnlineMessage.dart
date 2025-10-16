import 'package:cloud_firestore/cloud_firestore.dart';

import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Other/EBUtil.dart';

class EBOnlineMessage {
  EBOnlineMessage();
  bool loggingActive = false;
  String loggingSessionKey = "";
  int logNumber = 0;
  late CollectionReference<EBDirective> fsLogging;
  String? crashMsg = "";

  void msg(String? msg) {
    if (loggingActive) {
      final key = EBUtil.generateKey();
      logNumber += 1;
      var time = "${DateTime.now()}";
      time = "${time.substring(0, time.indexOf("."))} ";
      fsLogging.doc(key).set({
        "DateTime": time,
        "LogID": key,
        "SessionID": loggingSessionKey,
        "Directive": "",
        "AccountName": EBAuth.accountName,
        "TemplateName": EBAuth.templateName,
        "UserName": EBAuth.userCredentials["UserName"],
        "LogNumber": "$logNumber",
        "Message": msg
      });
    }
    crashMsg = msg;
  }
}
