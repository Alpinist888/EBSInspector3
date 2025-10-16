import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:path_provider/path_provider.dart';

import '../../widgets/alert.dart';
import '../Database/EBDatabase.dart';

Future<List<String>> getDistList(BuildContext? context) async {
  final sendAddresses = <String>[];
  var distListFound = false;
  String? distList = "";
  // Check all collections for field "DistributionList".  First found is used.
  for (String? cName in EBDatabase.collectionList) {
    if (EBDatabase.collections[cName]!.selectedRow().containsKey("DistributionList")) {
      distList = EBDatabase.collections[cName]!.selectedRow()["DistributionList"];
      if (distList!.isNotEmpty) {
        distListFound = true;
        break;
      }
    }
  }

  if (!distListFound) return [];
  var invalidList = false;
  String fld;
  String line;
  var errorLines = "";
  for (line in distList!.split("\n")) {
    if (line.trim().toLowerCase().startsWith("x,") || line.trim().toLowerCase().startsWith("x ")) continue;
    var addrFound = false;
    if (line.isNotEmpty) {
      for (fld in line.split(",")) {
        if (fld.contains("@") && fld.contains(".")) {
          sendAddresses.add(fld.trim());
          addrFound = true;
          break;
        }
      }
      if (!addrFound) {
        errorLines += "$line\n";
        invalidList = true;
      }
    }
  }
  if (invalidList) {
    await alert(context: context!, title: "Invalid distribution list", message: "Missing Email address:\n$errorLines");
    return [];
  }
  return sendAddresses;
}

String? emailField(String name) {
  var shortName = "";
  if (EBDatabase.defineVars.containsKey("#ShortName#")) shortName = "_${EBDatabase.defineVars["#ShortName#"]}";
  var varName = "settings.Email.$name$shortName";
  var varValue = EBDatabase.evaluate(varName);
  if (varValue == varName) {
    varName = "settings.Email.$name";
    varValue = EBDatabase.evaluate(varName);
  }
  return varValue;
}

Future<void> EBEmail({BuildContext? context, Uint8List? attachment, String? filename}) async {
  final attachments = <String>[];
  File? file;

  if (attachment != null) {
    final dir = await getTemporaryDirectory();
    file = File('${dir.path}/$filename');
    await file.writeAsBytes(attachment);
    attachments.add(file.absolute.path);
  }
  List<String>? toList = [];
  List<String>? ccList = [];
  List<String>? bccList = [];
  var useDistributionList = false;
  String? emailSubject = "";
  String? emailBody = "";

  if (EBDatabase.collections.containsKey("Settings")) {
    // String toListString = EBDatabase.evaluate("settings.Email.EmailTo");
    // String ccListString = EBDatabase.evaluate("settings.Email.EmailCC");
    // String bccListString = EBDatabase.evaluate("settings.Email.EmailCC");
    // String emailSubjectString = EBDatabase.evaluate("settings.Email.EmailSubject");
    // String emailBodyString = EBDatabase.evaluate("settings.Email.EmailBody");
    var toListString = emailField("EmailTo")!;
    var ccListString = emailField("EmailCC")!;
    var bccListString = emailField("EmailCC")!;
    var emailSubjectString = emailField("EmailSubject")!;
    var emailBodyString = emailField("EmailBody")!;

    if (toListString.startsWith("settings")) toListString = "";
    if (ccListString.startsWith("settings")) ccListString = "";
    if (bccListString.startsWith("settings")) bccListString = "";
    if (emailSubjectString.startsWith("settings")) emailSubjectString = "";
    if (emailBodyString.startsWith("settings")) emailBodyString = "";

    toList = toListString.split(";");
    useDistributionList = (EBDatabase.evaluate("settings.Email.UseDistributionList") == "Yes");
    ccList = ccListString.split(";");
    bccList = bccListString.split(";");
    emailSubject = emailSubjectString.replaceAll("\n", "<br />");
    emailSubject = EBDatabase.evaluate(emailSubject);
    emailBody = emailBodyString.replaceAll("\n", "<br />");
    emailBody = EBDatabase.evaluate(emailBody);
  }
  if (useDistributionList) {
    toList = await getDistList(context);
  }
  if (toList.isEmpty || (toList.length == 1 && toList[0].isEmpty)) toList = null;
  if (ccList.isEmpty || (ccList.length == 1 && ccList[0].isEmpty)) ccList = null;
  if (bccList.isEmpty || (bccList.length == 1 && bccList[0].isEmpty)) bccList = null;

  if (EBDatabase.defineVars.containsKey("#EMailList#")) {
    if (EBDatabase.defineVars["#EMailList#"]!.isNotEmpty) {
      toList = EBDatabase.defineVars["#EMailList#"]!.split(",");
    }
  }

  final email = Email(
    // recipients: toList as List<String>,
    // cc: ccList as List<String>,
    // bcc: bccList as List<String>,
    recipients: toList ?? [],
    cc: ccList ?? [],
    bcc: bccList ?? [],
    subject: emailSubject!,
    body: emailBody!,
    attachmentPaths: attachments,
    isHTML: true,
  );

  try {
    await FlutterEmailSender.send(email);

    print("EMail Success");
  } catch (error) {
    print("EMail Error: ${error.toString()}");
  }

  if (file != null) {
    await file.delete();
  }
}
