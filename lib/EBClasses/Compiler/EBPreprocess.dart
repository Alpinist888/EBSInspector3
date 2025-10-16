import 'package:flutter/foundation.dart';

import '../../extensions.dart';
//import 'package:flutter_js/flutter_js.dart';
import '../Compiler/EBCompile.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';
import '../Other/EBAppController.dart';

class EBPreprocess {
  static Map<String, String>? globalReplaceVars;
  static String sectionName = "";
  static bool isForm = false;
  static bool isReport = false;
  static String testName = "DrawLines";

  static String selectReportBlocks(String contents) {
    final List<String> contentLines = contents.split("\n");
    String newContent = "";
    String thisLine = "";
    bool skippedBlock = false;
    bool inReportSection = false;
    bool inTest = false;
    int nSectionLine = 1;
    String thisTestName = "";

    for (var line in contentLines) {
      thisLine = line.trim().toLowerCase();

      // Detect #test and #endTest, skip #test directives
      if (thisLine.startsWith("#test")) {
        inTest = true;
        thisTestName = thisLine.trim().replaceAll("#test ", "").trim();
        continue;
      } else if (thisLine.startsWith("#endtest")) {
        inTest = false;
        continue;
      }
      if (EBAuth.templateName == "authenticate") inTest = false;

      if (!inTest && testName.isNotEmpty && EBAuth.templateName != "authenticate") continue;
      debugPrint("=== $testName $line");
      if (inTest) {
        if (testName.isEmpty) continue;
        if (thisTestName != testName) continue;
        //debugPrint("--- Execute");
        // This is the request test = continue with the line
      }

      if (thisLine.startsWith("<inspectionreport>")) {
        inReportSection = true;
      } else if (thisLine.startsWith("</inspectionreport>")) {
        inReportSection = false;
      }

      bool breakPointReached = false;
      if (inReportSection && testName.isNotEmpty) {
        if (thisLine.startsWith("// editorsection")) {
          nSectionLine = 0;
        }

        if (thisLine.startsWith("// endeditorsection")) {
          skippedBlock = false;
        }

        if (thisLine.startsWith("// =====")) {
          skippedBlock = !EBCompile.blocksToCompile.split(",").contains("$nSectionLine");
        }
        if (nSectionLine > int.parse(EBCompile.breakPoint) + 1) {
          breakPointReached = true;
          // Find watch variables

          // Find if expression
        }
        nSectionLine += 1;
      }
      if ((!inReportSection || !skippedBlock) && !breakPointReached) {
        newContent += "$line\n";
      }
    }
    return newContent;
  }

  static String mergeIncludes(String contents) {
    // This method is used recursively to allow include files with include directives
    final List<String> contentLines = contents.split("\n");
    final newLines = [];
    var currentLineNumber = 0;

    void addToNewLine(String line, int lineNumber) {
      newLines.add(line);
//      templateSourceLines.add("$filename line $lineNumber");
    }

    for (var line in contentLines as Iterable<String>) {
      currentLineNumber += 1;

      if (line.trim().toLowerCase().startsWith("#include")) {
        String param;
        String? templateName;
        String? sectionName;
        if (line.trim().toLowerCase().startsWith("#include template ")) {
          final sectionName = line.substring(18).trim();
        } else if (line.trim().toLowerCase().startsWith("#include ")) {
          param = line.trim().substring(9).trim();
          final List<String> parts = param.split(".");
          if (parts.length != 2) {
            print("*** Invalid #include - Must be in format #include template.section");
            continue;
          }
          templateName = parts[0];
          sectionName = parts[1];
        } else if (line.trim().toLowerCase().startsWith("#includetemplatesection")) {
          // This is no longer used.  Replace by #include
          param = line.trim().substring(24).trim();
          final List<String> parts = param.split(".");
          if (parts.length != 2) {
            print("*** Invalid #includeTemplateSection - Must be in format #includeTemplateSection template.section");
            continue;
          }
          templateName = parts[0];
          sectionName = parts[1];
        } else if (line.trim().toLowerCase().startsWith("#includecomponent")) {
          // This is no longer used.
          templateName = "components";
          sectionName = line.trim().substring(18).trim();
        }

        if (templateName!.isEmpty) {
          print("*** Invalid #include - Must be #includeTemplateSection or #includeComponent");
          continue;
        }

        if (!EBDatabase.templatesForIncludes.containsKey(templateName)) {
          print("*** Invalid #include - Template '$templateName' has not been loaded to templatesForIncludes (in main)");
          continue;
        }

        final templateSource = EBDatabase.templatesForIncludes[templateName]!;
        String thisSectionName;
        var includeLines = "";
        var inSection = false;

        for (var line in templateSource.split("\n")) {
          if (line.isEmpty) continue;
          if (line.startsWith("// EditorSection")) {
            thisSectionName = line.substring(17).trim();
            if (thisSectionName == sectionName) {
              inSection = true;
              continue;
            }
          } else if (line.startsWith("// EndEditorSection")) {
            if (inSection) break;
          } else {
            // Not a section start or end line
            if (inSection) includeLines += "$line\n";
          }
        }
        includeLines = includeLines.removeComments();
        newLines.addAll(includeLines.split("\n"));
      } else {
        addToNewLine(line, currentLineNumber);
      }
    }
    return newLines.join("\n");
  }

  static String replaceGlobalVars(String content) {
    String line2;
    var varName = "";
    String varValue;

    final replaceVars = <String, dynamic>{};
    final newContent = <String>[];
    var multiLine = false;

    for (var line in content.split("\n")) {
      if (line.trim().toLowerCase().startsWith("#defineglobal #")) {
        line2 = "${line.trimLeft().substring(14)}  ";
        final iPt = line2.indexOf(" ");
        varName = line2.substring(0, iPt);
        varValue = line2.substring(iPt + 1).trim();
        replaceVars[varName] = varValue;
        if (varValue.trim().isEmpty) {
          multiLine = true;
        }
      } else if (multiLine) {
        if (line.trim().toLowerCase() == "#enddefineglobal") {
          multiLine = false;
        } else {
          if (replaceVars[varName].length > 0) replaceVars[varName] += "\n";
          replaceVars[varName] += line;
        }
      } else {
        newContent.add(line);
      }
    }

    var newContentString = newContent.join("\n");
    for (var replaceValue in replaceVars.keys as Iterable<String?>) {
      newContentString = newContentString.replaceAll(replaceValue!, replaceVars[replaceValue]);
    }
    return newContentString;
  }

  static String replaceVars(String content) {
    String line2;
    var varName = "";
    String varValue;

    final replaceVars = <String, dynamic>{};
    final newContent = <String>[];
    var multiLine = false;

    for (var line in content.split("\n")) {
      if (line.trim().toLowerCase().startsWith("#define #")) {
        line2 = "${line.trimLeft().substring(8)}  ";
        final iPt = line2.indexOf(" ");
        varName = line2.substring(0, iPt);
        varValue = line2.substring(iPt + 1).trim();
        replaceVars[varName] = varValue;
        if (varValue.trim().isEmpty) {
          multiLine = true;
        } else {
          // Single line #defines can have phone: ....   else: .... selectors
          if (varValue.toLowerCase().contains("phone:") && varValue.toLowerCase().contains("else:")) {
            final iPt1 = varValue.toLowerCase().indexOf("phone:");
            final iPt2 = varValue.toLowerCase().indexOf("else:");
            if (EBAppController.isPhone) {
              varValue = varValue.substring(iPt1 + 6, iPt2).trim();
            } else {
              varValue = varValue.substring(iPt2 + 5).trim();
            }
            replaceVars[varName] = varValue;
          }
        }
      } else if (multiLine) {
        if (line.trim().toLowerCase() == "#enddefine") {
          multiLine = false;
        } else {
          if (replaceVars[varName].length > 0) replaceVars[varName] += "\n";
          replaceVars[varName] += line;
        }
      } else {
        newContent.add(line);
      }
    }

    String newContentString;
    newContentString = newContent.join("\n");
    for (String? replaceValue in replaceVars.keys) {
      newContentString = newContentString.replaceAll(replaceValue!, replaceVars[replaceValue]);
    }
    return newContentString;
  }

  static String replaceDefineDirectives(String content) {
    final defineDirectives = <String, dynamic>{};
    var defineName = "";
    var newContent = "";
    var inDefine = false;

    for (var line in content.split("\n")) {
      final lc = line.toLowerCase().trim();
      if (lc.startsWith("#enddefinedirectives")) {
        inDefine = false;
      } else if (inDefine) {
        defineDirectives[defineName] += "$line\n";
      } else if (lc.startsWith("#definedirectives")) {
        defineName = lc.substring(17).trim();
        if (defineName.isEmpty) defineName = "defaultdefinedirectivesname";
        defineDirectives[defineName] = "";
        inDefine = true;
      } else if (lc.startsWith("#rundirectives")) {
        //print("PP--- $lc");
        var restOfLine = line.trim().substring(14).trim();
        if (restOfLine.startsWith("-")) {
          defineName = "$restOfLine ".substring(1).split(" ")[0].toLowerCase();
          restOfLine = restOfLine.substring(defineName.length + 1).trim();
        } else {
          defineName = "defaultdefinedirectivesname";
        }

        String? temp = defineDirectives[defineName];
        restOfLine = restOfLine.trim();
        if (restOfLine.isNotEmpty) {
          // Parameters can be separated by ","  or  ";"
          List<String> params = restOfLine.trim().split(";");
          if (params.length < 2) {
            params = restOfLine.trim().split(",");
          }

          var iSeq = 0;
          for (var param in params as Iterable<String>) {
            iSeq += 1;
            param = param.replaceAll("''", "'");
            param = param.replaceAll('""', '"');
            param = param.replaceAll("'", "%qt");
            param = param.replaceAll('"', "%dqt");
            param = param.replaceAll("–", "-");
            temp = temp!.replaceAll("#$iSeq#", param.trim());
          }
        }
        newContent += temp!;
      } else {
        newContent += "$line\n";
      }
    }

    return newContent;
  }

  static String preProcess(String contents) {
    var currentLineNumber = 0;
    final newLines = <String>[];

    // #if variables:
    var ifBlock = false;
    var skipLines = false;

    // #repeat variables:
    //   #repeat #n# 1,5,10-15
    //   <DrawTextBox  label='Project Name#n#'        name=ProjectName#n#     labelwidth='2'  width='#w#'  /> #NextLine#
    //   #endRepeat
    var repeatBlock = false;
    var repeatVarName = "";
    var repeatValues = <String>[];
    var repeatDirectives = "";
    int? repeatStartLineNumber;

    // #runSections variables:
    var runSectionNames = [];
    var runCurrentSection = true;
    var runSectionFound = false;

    // #js variables:
    var jsBlock = false;
    var jsCommand = "";
    var jsDirectives = "";
    int jsFirstLineNumber;
    int jsLastLineNumber;

    final List<String> contentLines = contents.split("\n");

    void addToNewLine(String line, int? lineNumber) {
      newLines.add(line);
      //sectionSourceLines[sectionName].add(templateSourceLines[1]);
    }

    for (var line in contentLines as Iterable<String>) {
      // This is also done in merge.  Logic should be reviewed.  Only required once.
      if (line.toLowerCase().contains("#shareddirective") || line.toLowerCase().contains("#endshareddirective")) continue;
      currentLineNumber += 1;
      final lineLeft = line.trimLeft();

      if (lineLeft.startsWith("#if #")) {
        final varName = lineLeft.split(" ")[1];
        String? varValue;
        if (EBDatabase.defineVars.containsKey(varName)) {
          varValue = EBDatabase.defineVars[varName];
          //debugPrint("=== Checking $varName = '$varValue'");
          if (varValue!.toLowerCase() == "yes") {
            final restOfLine = line.substring(line.indexOf("<"));
            addToNewLine(restOfLine, currentLineNumber);
            //debugPrint("--- Line added = $restOfLine");
          }
        } else {
          debugPrint("=== Invalid directive:\n$line");
          for (String? key in EBDatabase.defineVars.keys) {
            debugPrint("$key");
          }
          continue;
        }
      } else if (lineLeft.startsWith("#if")) {
        ifBlock = true;
        skipLines = true;
        var restOfLine = lineLeft.substring(3).trim();

        if (restOfLine.toLowerCase().startsWith("usergroup")) {
          var singleLine = false;
          var singleLineDirective = "";

          // #if statements are single line if:
          //   - There is a directive on the line.
          //   - There is a #define on the line
          if (restOfLine.contains("<") && restOfLine.contains(">")) {
            singleLine = true;
            singleLineDirective = restOfLine.extractFrom("<");
            restOfLine = restOfLine.removeFrom("<").trim();
          }

          if (restOfLine.toLowerCase().contains("#define ")) {
            singleLine = true;
            singleLineDirective = restOfLine.extractFrom("#define");
            restOfLine = restOfLine.removeFrom("#define ").trim();
          }

          if (restOfLine.split("=").length == 2) {
            restOfLine = restOfLine.replaceAll(" ", "");
            final List<String> groupNames = restOfLine.toLowerCase().split("=")[1].split(",");
            skipLines = !groupNames.contains(EBDatabase.defineVars["#UserGroup#"]!.toLowerCase());
            if (singleLine) {
              if (!skipLines) {
                singleLineDirective = line.extractFrom("<"); // Restore case
                addToNewLine(singleLineDirective, currentLineNumber);
              }
              skipLines = false;
            }
          }
        } else if (restOfLine.toLowerCase().startsWith("developer") || restOfLine.toLowerCase().startsWith("!developer")) {
          // #if developer  and  #if !developer
          restOfLine = restOfLine.toLowerCase();
          ifBlock = true;
          skipLines = true;
          if (restOfLine.startsWith("developer") && !kReleaseMode) skipLines = false;
          if (restOfLine.startsWith("!developer") && kReleaseMode) skipLines = false;
        } else if (restOfLine.toLowerCase().startsWith("release") || restOfLine.toLowerCase().startsWith("!release")) {
          // #if release and  #if !release
          restOfLine = restOfLine.toLowerCase();
          final reqdReleaseString = restOfLine.replaceAll("!release", "").replaceAll("release", "").trim();
          final reqdRelease = double.parse(reqdReleaseString);
          ifBlock = true;
          skipLines = true;
          if (restOfLine.startsWith("release") && EBAuth.buildNumber >= reqdRelease) skipLines = false;
          if (restOfLine.startsWith("!release") && EBAuth.buildNumber < reqdRelease) skipLines = false;
        } else if (restOfLine.toLowerCase().startsWith("auth.activeprojectsonly")) {
          if (EBAuth.authForm.containsKey("ActiveProjectsOnly")) {
            if (EBAuth.authForm["ActiveProjectsOnly"] == "Yes") {
              final dir = restOfLine.extractFrom("<");
              addToNewLine(dir, currentLineNumber);
            }
          }
          skipLines = false;
        } else if (restOfLine.toLowerCase().startsWith("auth.assignedprojectsonly")) {
          if (EBAuth.authForm.containsKey("AssignedProjectsOnly")) {
            if (EBAuth.authForm["AssignedProjectsOnly"] == "Yes") {
              final dir = restOfLine.extractFrom("<");
              addToNewLine(dir, currentLineNumber);
            }
          }
          skipLines = false;
        } else if (restOfLine.toLowerCase().startsWith("urlaccount")) {
          final urlAccount = EBDatabase.defineVars["#URLAccount#"]!.toLowerCase().trim();
          restOfLine = restOfLine.toLowerCase();
          final reqdURL = restOfLine.replaceAll("urlaccount", "").trim();
          ifBlock = true;
          skipLines = true;
          if (urlAccount == reqdURL) skipLines = false;
        } else {
          print("*** Invalid #if directive = '$line'");
        }
      } else if (ifBlock) {
        if (line.trim().toLowerCase().startsWith("#endif")) {
          ifBlock = false;
          skipLines = false;
        } else {
          if (!skipLines) {
            addToNewLine(line, currentLineNumber);
          }
        }
      } else if (lineLeft.startsWith("#repeat")) {
        var iPt = line.trim().indexOf(" ");
        final restOfLine = line.substring(iPt + 1).trim();
        iPt = restOfLine.indexOf(" ");
        repeatVarName = restOfLine.substring(0, iPt);
        repeatValues = restOfLine.substring(repeatVarName.length + 1).trim().split(",");

        final expandedValues = <String>[];
        for (var v in repeatValues as Iterable<String>) {
          v = v.trim();
          final iPt = v.indexOf("-");
          if (iPt > 0) {
            final iStart = int.parse(v.substring(0, iPt));
            final iEnd = int.parse(v.substring(iPt + 1));
            for (var idx = iStart; idx <= iEnd; idx++) {
              expandedValues.add(idx.toString());
            }
          } else {
            expandedValues.add(v);
          }
        }
        repeatValues = expandedValues;
        repeatDirectives = "";
        repeatStartLineNumber = currentLineNumber + 1;
        repeatBlock = true;
      } else if (repeatBlock) {
        if (lineLeft.startsWith("#endrepeat")) {
          for (var repeatValue in repeatValues as Iterable<String>) {
            final replaceLines = repeatDirectives.replaceAll(repeatVarName, repeatValue);

            var iLine = repeatStartLineNumber!;
            for (var line in replaceLines.split("\n")) {
              addToNewLine(line, iLine);
              iLine += 1;
            }
          }
          repeatBlock = false;
        } else {
          repeatDirectives += "$line\n";
        }
      } else if (lineLeft.startsWith("#runsections ")) {
        runSectionNames = [];
        final restOfLine = lineLeft.substring(13);
        for (var val in restOfLine.split(",")) {
          runSectionNames.add(val.trim().toLowerCase());
        }
        runCurrentSection = false;
      } else if (lineLeft.startsWith("#section ")) {
        if (runSectionNames.isNotEmpty) {
          final sectionName = lineLeft.substring(9);
          if (runSectionNames.contains(sectionName)) {
            runCurrentSection = true;
            runSectionFound = true;
          } else {
            runCurrentSection = false;
          }
        }
      } else if (lineLeft.startsWith("#js ")) {
        jsCommand = line.trimLeft().substring(4);
        jsDirectives = "";
        jsFirstLineNumber = currentLineNumber + 1;
        jsBlock = true;
      } else if (jsBlock) {
        // In a #js.... #endjs block?
        if (lineLeft.startsWith("#endjs")) {
          // // Load Javascript engine and functions from publicFunctions.js
          // // NOTE: This should be done once, not with each #js directive
          // JavascriptRuntime flutterJs;
          // flutterJs = getJavascriptRuntime();
          // String jsSource = await rootBundle.loadString("assets/javascript/publicFunctions.js");
          // JsEvalResult jsResult = flutterJs.evaluate(jsSource);
          //
          // // Call the javascript function to create directives
          // jsDirectives = jsDirectives.replaceAll("\n","*cr*");
          // jsCommand = jsCommand.replaceAll("#directives#", jsDirectives);
          // jsResult = flutterJs.evaluate(jsCommand);
          // String jsResult2 = "$jsResult".replaceAll("*cr*", "\n");
          //
          // jsLastLineNumber = currentLineNumber - 1;
          //
          // int genLineNumber = jsFirstLineNumber;
          // for (String generatedLine in jsResult2.split("\n")) {
          //   addToNewLine(generatedLine, genLineNumber);
          //   genLineNumber += 1;
          //   if (genLineNumber > jsLastLineNumber) genLineNumber = jsFirstLineNumber;
          // }
          // jsBlock = false;
        } else {
          jsDirectives += "$line\n";
        }
      } else if (runCurrentSection) {
        addToNewLine(line, currentLineNumber);
      }
    }
    if (runSectionNames.isNotEmpty && !runSectionFound) {
      print("*** No 'run sections found'  run sections = '${runSectionNames.join(",")}'");
    }

    return newLines.join("\n");
  }
}
