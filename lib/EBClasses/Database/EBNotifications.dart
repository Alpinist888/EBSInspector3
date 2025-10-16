import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sendgrid_mailer/sendgrid_mailer.dart';
import 'package:validators/validators.dart';

import '../../extensions.dart';
import '../Other/EBAppController.dart';
import 'EBDatabase.dart';

class EBNotifications {
  String logMessage = "";

  void logMsg(String? msg) {
    // If this is the Inspection form for Aqua-coast, the use ScriptLog2
    String time;
    String logName;

    time = "${DateTime.now()}".substring(11);
    time = "${time.substring(0, time.indexOf("."))} ";
    logName = "ScriptLog";

    if (logMessage.isNotEmpty) logMessage += "\n";
    logMessage += "$time$msg";

    if (EBAppController.progressStreamControllers.containsKey(logName)) {
      EBAppController.progressStreamControllers[logName]!.add(logMessage);
    }
  }

  Future<void> checkIn() async {
    logMsg("CheckIn at ${DateTime.now()}");
  }

  Future<void> sendEmails() async {
    final nowString = "${DateTime.now()}"; //2024-03-01 08:53:17.048
    final nowHour = int.parse(nowString.substring(11, 13));
    final bool firstOfTheDay = nowHour < 12;
    debugPrint("EBNotifications.sendEmails $nowHour $firstOfTheDay");

    // Create a Map with notification data:
    //  messages[InspectorName] = {"Initiated": [
    //                                           {FileNumber:, Address: ProjectName: ReportNumber}
    //                                            ...
    //                                          ],
    //                            {"Revise":
    //                            {"Approved":
    //                            {"To Be Reviewed":
    if (!EBDatabase.collections.containsKey("Users")) {
      logMsg("Users collection is not loaded.  Please run using AcctAdmin user.");
      return;
    }
    logMsg("Start at ${DateTime.now()}");
    final emailMsg = <String, String?>{};
    emailMsg["Greeting"] = EBDatabase.evaluate("settings.Notifications.GreetingMessage");
    emailMsg["Initiated"] = EBDatabase.evaluate("settings.Notifications.InitiatedMessage");
    emailMsg["Revise"] = EBDatabase.evaluate("settings.Notifications.ReviseMessage");
    emailMsg["Approved"] = EBDatabase.evaluate("settings.Notifications.ApprovedMessage");
    emailMsg["To Be Reviewed"] = EBDatabase.evaluate("settings.Notifications.ToBeReviewedMessage");
    final managerAlertDays = int.parse(EBDatabase.evaluate("settings.Notifications.ManagerAlertDays")!);
    final bool testMode = (EBDatabase.evaluate("settings.Notifications.TestMode") == "Yes");

    final messages = <String, Map<String, List<Map<String, String?>?>>>{};

    String? name, status;
    late Map<String, String?> project;
    final managerEmail = "";
    Map<String, String?>? repData;
    final mgrData = <Map<String, String?>>[];
    for (var inspection in EBDatabase.collections["Inspections"]!.rows) {
      // Skip inspections before 2024
      final insDate = inspection["InspectionDate"]!;
      final insYear = insDate.substring(insDate.length - 4);
      if (insYear != "2024" && insYear != "2025" && insYear != "2026" && insYear != "2027" && insYear != "2028") continue; // Revise to numeric check.

      if (["Initiated", "Revise", "Approved", "To Be Reviewed"].contains(inspection["Status"])) {
        // Position Projects
        for (project in EBDatabase.collections["Projects"]!.rows) {
          if (project["ProjectID"] == inspection["ProjectID"]) break;
        }
        repData = {
          "ProjectNumber": project["ProjectNumber"],
          "Address": project["Address"],
          "ProjectName": project["ProjectName"],
          "InspectionNumber": inspection["InspectionNumber"]
        };
      }
      if (["Initiated", "Revise", "Approved"].contains(inspection["Status"])) {
        name = inspection["InspectedBy"];
        status = inspection["Status"];
        if (!messages.containsKey(name)) messages[name!] = {};
        if (!messages[name]!.containsKey(status)) messages[name]![status!] = [];
        messages[name]![status]!.add(repData);
      }

      if (inspection["Status"] == "To Be Reviewed") {
        name = inspection["ReviewedBy"];
        status = inspection["Status"];
        if (!messages.containsKey(name)) messages[name!] = {};
        if (!messages[name]!.containsKey(status)) messages[name]![status!] = [];
        messages[name]![status]!.add(repData);
      }

      if (inspection["Status"] != "Sent" && firstOfTheDay) {
        // Check if it is 3 or more working days since DateInitiated
        final nonWorkingDays = EBDatabase.evaluate("settings.Notifications.NonworkingDates");
        final initDate1 = inspection["DateInitiated"]!.sortableDate();
        final yr = initDate1.substring(0, 4);
        final mth = initDate1.substring(5, 7);
        final day = initDate1.substring(8, 10);
        var nYr = 0;
        var nMth = 0;
        var nDay = 0;
        if (isNumeric(yr)) nYr = int.parse(yr);
        if (isNumeric(mth)) nMth = int.parse(mth);
        if (isNumeric(day)) nDay = int.parse(day);
        var nElapsed = 0;
        if (nYr > 0 && nMth > 0 && nDay > 0) {
          final initDate = DateTime(nYr, nMth, nDay);
          final now = DateTime.now();
          final startOfYear = DateTime(now.year, 1, 1);
          final nInitDay = initDate.difference(startOfYear).inDays;
          final todayDayOfYear = now.difference(startOfYear).inDays;

          for (var nDay = nInitDay; nDay < todayDayOfYear; nDay++) {
            final thisDate = startOfYear.add(Duration(days: nDay));
            if (thisDate.weekday == DateTime.saturday || thisDate.weekday == DateTime.sunday) continue;
            final formattedDate = "${thisDate.year}${thisDate.month.toString().padLeft(2, '0')}${thisDate.day.toString().padLeft(2, '0')}";
            if (nonWorkingDays!.contains(formattedDate)) continue;
            nElapsed += 1;
          }
          //debugPrint("---- initDate1: $initDate1 initDate: $initDate  Init nDay: $nInitDay today nDay: $todayDayOfYear: $nDay # elapsed: $nElapsed");
        } else {
          nElapsed = 999; // Invalid DateInitiated
        }
        if (nElapsed >= managerAlertDays) {
          mgrData.add({
            "ProjectNumber": project["ProjectNumber"],
            "Address": project["Address"],
            "ProjectName": project["ProjectName"],
            "InspectionNumber": inspection["InspectionNumber"],
            "DateInitiated": inspection["DateInitiated"],
            "Status": inspection["Status"],
            "InspectedBy": inspection["InspectedBy"],
            "ReviewedBy": inspection["ReviewedBy"]
          });
        }
      }
    }

    // Send the Email messages
    // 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
    bool first;
    String? emailAddress;
    // final mailer = Mailer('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'); // Jim
    final mailer = Mailer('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'); // Max
    for (String? user in messages.keys) {
      var body = "";
      first = true;
      for (String? status in messages[user]!.keys) {
        var inspectionMsg = "";
        for (var ins in messages[user]![status]!) {
          inspectionMsg +=
              "    MTE File #${ins!["ProjectNumber"]}, Address: ${ins["Address"]}, Project Name: ${ins["ProjectName"]}, Report #:${ins["InspectionNumber"]}\n";
        }

        if (first) {
          // Get the email address from Users collection
          emailAddress = "";
          for (var userRow in EBDatabase.collections["Users"]!.rows) {
            if (userRow["FullName"] == user) {
              emailAddress = userRow["UserName"];
              break;
            }
          }
          if (emailAddress!.isEmpty) {
            logMsg("*** Missing Email address for $user");
          } else {
            body += "${emailMsg["Greeting"]!.replaceAll("#FirstName#", user!.split(" ")[0])}\n";
          }
        }
        if (emailAddress!.isNotEmpty) {
          body += "${emailMsg[status]!.replaceAll("#ReportList#", inspectionMsg)}\n";
        }
        first = false;
      }

      // Send the Email
      //var fromAddress = Address("itscallmeglitch@gmail.com");
      final fromAddress = Address("jmaybee@eBusiness-Solutions.ca");
      // testMode = true;
      final toAddress = testMode ? Address("jmaybee@ebusiness-solutions.ca") : Address(emailAddress!);
      final subject = "EBS3 Status Notification${testMode ? " to ${emailAddress!}" : ""}";
      final content = Content('text/plain', body);
      final personalization = Personalization([toAddress]);

      final email = Email(
        [personalization],
        fromAddress,
        subject,
        content: [content],
      );

      unawaited(mailer.send(email).then((result) {
        logMsg("Email sent to $user${testMode ? " (Test Mode)" : ""}");
        debugPrint("Email sent to $user${testMode ? " (Test Mode)" : ""}");
      }).catchError((error) {
        logMsg("Failed to send email: $error");
        debugPrint("Failed to send email: $error");
      }));
      await Future.delayed(Duration(milliseconds: 200));
    }

    // Send manager Email
    if (mgrData.isNotEmpty) {
      var mgrMessage = "The following inspections are overdue:\n";
      for (var ins in mgrData) {
        mgrMessage +=
            "    MTE File #${ins["ProjectNumber"]}, Initiated on: ${ins["DateInitiated"]}, Status: ${ins["Status"]}, Address: ${ins["Address"]}, Project Name: ${ins["ProjectName"]}, Report #:${ins["InspectionNumber"]}\n";
        mgrMessage += "              Reviewer: ${ins["ReviewedBy"]}, Inspector: ${ins["InspectedBy"]}\n\n";
      }

      final mgrEmail = testMode ? "jmaybee@ebusiness-solutions.ca" : EBDatabase.evaluate("settings.Notifications.ManagerEmail")!;
      final fromAddress = Address("jmaybee@eBusiness-Solutions.ca");
      final toAddress = Address(mgrEmail);
      final subject = "EBS3 Overdue inspections${testMode ? " to $mgrEmail" : ""}";
      final content = Content('text/plain', mgrMessage);
      final personalization = Personalization([toAddress]);

      final email2 = Email(
        [personalization],
        fromAddress,
        subject,
        content: [content],
      );
      unawaited(mailer.send(email2).then((result) {
        ///logMsg("Manager Email sent to $mgrEmail");
        debugPrint("Manager Email sent to $mgrEmail");
      }).catchError((error) {
        ///logMsg("Failed to send manager email: $error");
        debugPrint("Failed to send manager email: $error");
      }));
      await Future.delayed(Duration(milliseconds: 200));
    } else {
      ///logMsg("Manager Email not sent - No overdue inspections.");
      debugPrint("Manager Email not sent - No overdue inspections.");
    }
  }
}
