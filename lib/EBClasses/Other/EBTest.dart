import 'dart:convert';
import 'package:flutter/services.dart';
import '../Compiler/EBCompile.dart';
import '../Compiler/EBTypes.dart';
//import 'EBPreprocess.dart';

//TODO: Check for valid action
//TODO: Move #dictionary processing into this file (from EBCompile) ??

class EBTest {
  // ========================= compileTests(filename) =============================================
  static Future<void> compileTest(String testFile) async {
    late String msg;
    final contents = await rootBundle.loadString("assets/tests/$testFile");

    for (var line in contents.split("\n")) {
      if (line.startsWith("//")) continue;
      if (line.isEmpty) continue;
      final iPt = line.indexOf(" //");
      if (iPt > -1) line = line.substring(0, iPt + 1);

      //TODO: Set sectionName and sectionType (in 2 places)
      //String compiled = EBCompile.compileDirective(line, "", "");
      final compiled = "";

      if (compiled.isNotEmpty) {
        print("--- $compiled");
      } else {
        print("-err ${EBCompile.directiveError}");
      }

      final EBDirective directive = json.decode(compiled);
      final String? testNumber = directive["#"];
      final String? testDirectives = directive["directives"];

      String? expectError = directive["expecterror"];
      String? expectSuccess = directive["expectsuccess"];

      // Defaults are set to "none" in dictionary
      //if (expectError == "none" && expectSuccess == "none") {
      expectError ??= "";
      expectSuccess ??= "";
      if (expectError.isEmpty && expectSuccess.isEmpty) {
        msg +=
            "*** Invalid test '$testNumber' - Must provide expectError or expectSuccess ***\n";
      }
      //if (expectError != "none" && expectSuccess != "none") {
      if (expectError.isNotEmpty && expectSuccess.isNotEmpty) {
        msg +=
            "*** Invalid test '$testNumber' - Should not define BOTH expectError AND expectSuccess ***\n";
      }

      //String result = EBCompile.compileDirective(testDirectives, "", "");
      final result = "";
      final err = EBCompile.directiveError;

      if (err.isNotEmpty) {
        // === Error occurred.

        if (expectError.isNotEmpty) {
          // An error was expected - Check the message
          if (err.startsWith(expectError)) {
            msg += "Test #$testNumber ok.\n";
          } else {
            msg +=
                "Test #$testNumber fail. Directive= $testDirectives\n--- Error:    $err\n--- Expected: $expectError\n";
          }
        } else {
          // An error was not expected.
          msg +=
              "Test #$testNumber fail. Directive= $testDirectives\n--- Error:    $err\n--- Expected: $expectSuccess\n";
        }
      } else {
        // === Success
        if (expectError.isEmpty) {
          // Success was not expected
          msg +=
              "Test #$testNumber fail. Directive= $testDirectives\n--- Result:    $result\n--- Expected: $expectError\n";
        } else {
          // Success was expected - Check the result
          if (result == expectSuccess) {
            msg += "Test #$testNumber ok.\n";
          } else {
            msg +=
                "Test #$testNumber fail. Directive= $testDirectives\n--- Result:   $result\n--- Expected: $expectSuccess\n";
          }
        }
      }
    }
    print("\nCOMPILE TEST RESULTS:\n=====================\n$msg");
  }

  //static void runPreProcessTests(String testFile) async {
  // print("Running pre-process tests...");
  // String contents = await rootBundle.loadString("assets/tests/$testFile");
  //
  // String source = "";
  // String expectedResult = "";
  // String actualResult = "";
  // bool inSource = false;
  // bool inExpectedResult = false;
  //
  // for (String line in contents.split("\n")) {
  //   line = line.trim();
  //
  //   // Remove comments and blank lines
  //   if (line.startsWith("//")) continue;
  //   if (line.length == 0) continue;
  //   int iPt = line.indexOf("//");
  //   if (iPt > -1) line = line.substring(0, iPt).trim();
  //
  //   if (line.trim().toLowerCase() == "#source") {
  //     inSource = true;
  //   } else if (line.trim().toLowerCase() == "#expectedresult") {
  //     inExpectedResult = true;
  //     inSource = false;
  //   } else if (line.trim().toLowerCase().startsWith("#runtest")) {
  //     String testName = (line.trim() + "  ").substring(8).trim();
  //     //actualResult = EBPreprocess.replaceVars(source);
  //     if (actualResult == expectedResult) {
  //       print("*** Success - $testName ***");
  //     } else {
  //       print("*** Error - $testName ***");
  //       listLines("=== SOURCE:", source);
  //       listLines("=== EXPECTED RESULT:", expectedResult);
  //       listLines("=== ACTUAL RESULT:", actualResult);
  //     }
  //     inSource = false;
  //     inExpectedResult = false;
  //     source = "";
  //     expectedResult = "";
  //   } else if (inSource) {
  //     source += line + "\n";
  //   } else if (inExpectedResult) {
  //     expectedResult += line + "\n";
  //   } else {
  //     print("*** Unexpected line '$line'");
  //   }
  // }
  //}

// TODO: Set EBCollection.fields from forms

  //static runDatabaseTests(testFile) async {
  // print("Running database from $testFile...");
  // String contents = await rootBundle.loadString("assets/tests/$testFile");
  // contents = EBUtil.removeComments(contents);
  //
  // List directives = [];
  // //EBLirectiveList directives = EBCompile.compile(contents, "Procedures");
  // //if (EBCompile.compileErrors.length > 0) {
  // //  print("\nCOMPILE ERRORS DURING COMPILE OF DATABASE TEST FILE $testFile\n${EBCompile.compileErrors}");
  // //}
  //
  // EBCollection projects = EBDatabase.collections["Projects"];
  //
  // for (EBDirective directive in directives) {
  //
  //   switch (directive["action"]) {
  //
  //     case "dbmode":
  //       break;
  //
  //     case "dbopen":
  //       break;
  //
  //     case "dbadd":
  //       print("FIELDS: ${projects.fieldNames}");
  //       Map<String, String> newRow = {};
  //
  //       for (String key in directive.keys) {
  //         if (key == "action") continue;
  //         //key = correctFieldNameCase(key);
  //         newRow[key] = directive[key];
  //       }
  //       projects.add(newRow);
  //       break;
  //
  //     case "dbupdate":
  //       break;
  //
  //     case "dbdelete":
  //       break;
  //
  //     case "dblist":
  //       EBDatabase.list();
  //       break;
  //
  //     case "dbexpect":
  //       EBDatabase.list();
  //       break;
  //
  //     default:
  //       print("**** Invalid directive ${directive["action"]}");
  //   }
  // }
  //}

  // static runReportTests(testFile) async {
  //
  // }
  //
  // static listLines(hdg, s) {
  //   String msg = "";
  //   for (String line in s.split("\n")) {
  //     msg += line + "\n";
  //   }
  //   print("\n$hdg\n$msg\n");
  // }
}
