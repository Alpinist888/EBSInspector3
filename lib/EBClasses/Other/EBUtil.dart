// @formatter:off

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_size_getter/image_size_getter.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../../extensions.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';

// For compatibility with flutter web.

// TODO: splitAndTrim(",")  - Ignore ending comma
// TODO: formatListOptionsForDisplay - ["a", "b", "c"] -->  "a, b or c"
// TODO: expandRanges  - "1, 2, 4-10, a, c" --> [1, 2, 4, 5, 6, 7, 8, 9, 10, "a", "c"]

class EBUtil {
  static Size imageSize(String fn) {
    final image = EBDatabase.preloadedImages[fn]!;
    return ImageSizeGetter.getSizeResult(MemoryInput(image)).size;
  }

  static String removeLastCharacter(String s) {
    final result = s.trim();
    return result.substring(0, result.length - 1);
  }

  // ========================= loadFileIntoSections(filename) =====================================================
  // - Loads a file for assets, removes comments and blank lines, and splits into sections.
  // - Used by EBDatabase.loadAppData and EBCompile

  static Future<Map<String, String?>> loadFileIntoSections(String filename) async {
    final content = await rootBundle.loadString("assets/testdata/$filename");
    return sectionsFromString(content);
  }

  static Map<String, String?> sectionsFromString(String content) {
    var inSection = false;
    String? sectionName;
    String? sectionContents;
    final result = <String, String?>{};

    final lines = content.removeComments().split("\n");
    // Split can leave a blank line at end
    if (lines[lines.length - 1].trim().isEmpty) lines.removeLast();

    for (var line in lines) {
      if (!inSection) {
        line = line.trim();
        sectionName = line.substring(1, line.length - 1);
        inSection = true;
        sectionContents = "";
      } else if (line.trim() == "</${sectionName!}>") {
        inSection = false;
        result[sectionName] = sectionContents;
      } else {
        sectionContents = "${sectionContents!}$line\n";
      }
    }
    return result;
  }

  // ======================== loadFileAndRemoveComments(fn) ==================================
  static Future<String> loadFileAndRemoveComments(String filename) async {
    final template = await rootBundle.loadString(filename);
    if (template.isEmpty) {
      return "";
    }

    return template.removeComments();
  }

  // EBUtil.alert(context);},
  static Future<void> alert(context, String title, String message) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false, // user must tap button!
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                Text(message),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: Text('Ok'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  static Future<bool> isConnected() async {
    final connectivityResult = await Connectivity().checkConnectivity();
    return !connectivityResult.contains(ConnectivityResult.none);
  }

  static EBDirectives decodeJson(String s) {
    if (s.isEmpty) return [];
    final dirList = (jsonDecode(s) as List<dynamic>).cast<EBDirective>();
    for (var dir in dirList) {
      for (var attrName in dir.keys) {
        if (dir[attrName] is int) dir[attrName] = dir[attrName].toDouble();
      }
    }
    return dirList;
  }

  static EBDirectives scaleToMarkup(EBDirectives directives, double? width) {
    final newDirectives = <EBDirective>[];
    for (var dir1 in directives) {
      final dir = EBDirective.from(dir1);
      scaleToMarkup2(dir, "from", width);
      scaleToMarkup2(dir, "to", width);
      scaleToMarkup2(dir, "center", width);
      scaleToMarkup2(dir, "location", width);

      if (dir.containsKey("radius")) {
        if (dir["action"] != "drawphotolocn") {
          dir["radius"] = dir["radius"] / 1000 * width;
        }
      }

      if (dir.containsKey("points")) {
        final newPoints = [];
        for (String pt in dir["points"].split(";")) {
          final x = double.parse(pt.split(",")[0]) / 1000 * width!;
          final y = double.parse(pt.split(",")[1]) / 1000 * width;
          newPoints.add("${x.toStringAsFixed(2)},${y.toStringAsFixed(2)}");
        }
        dir["points"] = newPoints.join(";");
      }
      newDirectives.add(dir);
    }
    return newDirectives;
  }

  static void scaleToMarkup2(EBDirective dir, String attr, double? width) {
    if (!dir.containsKey(attr)) return;
    final x = double.parse(dir[attr].split(",")[0]) * width! / 1000;
    final y = double.parse(dir[attr].split(",")[1]) * width / 1000;
    dir[attr] = "${x.toStringAsFixed(2)},${y.toStringAsFixed(2)}";
  }

  static EBDirectives scaleFromMarkup(EBDirectives directives, double width) {
    final widthInInches = width / 72.0;
    final newDirectives = <EBDirective>[];
    for (var dir1 in directives) {
      final dir = EBDirective.from(dir1);
      scaleFromMarkup2(dir, "from", widthInInches);
      scaleFromMarkup2(dir, "to", widthInInches);
      scaleFromMarkup2(dir, "center", widthInInches);
      scaleFromMarkup2(dir, "location", widthInInches);
      if (dir.containsKey("radius")) dir["radius"] = dir["radius"] * 1000 / widthInInches;

      if (dir.containsKey("points")) {
        final newPoints = [];
        for (String pt in dir["points"].split(";")) {
          final x = double.parse(pt.split(",")[0]) * 1000 / widthInInches;
          final y = double.parse(pt.split(",")[1]) * 1000 / widthInInches;
          newPoints.add("${x.toStringAsFixed(0)},${y.toStringAsFixed(0)}");
        }
        dir["points"] = newPoints.join(";");
      }
      newDirectives.add(dir);
    }
    return newDirectives;
  }

  static void scaleFromMarkup2(EBDirective dir, String attr, double widthInInches) {
    if (!dir.containsKey(attr)) return;
    final x = double.parse(dir[attr].split(",")[0]) * 1000 / widthInInches;
    final y = double.parse(dir[attr].split(",")[1]) * 1000 / widthInInches;
    dir[attr] = "${x.toStringAsFixed(0)},${y.toStringAsFixed(0)}";
  }

  static EBDirective scaleFromMenuButton(EBDirective dir0, double scale) {
    final dir = EBDirective.from(dir0);
    scaleFromMenuButton2(dir, "from", scale);
    scaleFromMenuButton2(dir, "to", scale);
    scaleFromMenuButton2(dir, "center", scale);
    scaleFromMenuButton2(dir, "location", scale);

    if (dir.containsKey("radius")) {
      dir["radius"] = dir["radius"] * scale;
    }

    if (dir.containsKey("points")) {
      final newPoints = [];
      for (String pt in dir["points"].split(";")) {
        final x = 200 + double.parse(pt.split(",")[0]) * scale;
        final y = 200 + double.parse(pt.split(",")[1]) * scale;
        newPoints.add("${x.toStringAsFixed(2)},${y.toStringAsFixed(0)}");
      }
      dir["points"] = newPoints.join(";");
    }
    return dir;
  }

  static void scaleFromMenuButton2(EBDirective dir, String attr, double scale) {
    if (!dir.containsKey(attr)) return;
    final x = 200 + double.parse(dir[attr].split(",")[0]) * scale;
    final y = 200 + double.parse(dir[attr].split(",")[1]) * scale;
    dir[attr] = "${x.toStringAsFixed(2)},${y.toStringAsFixed(0)}";
  }

  static Color? cvtColor(String c, double? opacity) {
    final List<String> parts = c.split(".");
    if (parts.length == 3) {
      return Color.fromARGB((255.0 * opacity!).toInt(), int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
    } else {
      switch (c.toLowerCase()) {
        case "clear":
          return null;
        case "black":
          return Colors.black.withValues(alpha: opacity!);
        case "white":
          return Colors.white.withValues(alpha: opacity!);
        case "gray":
          return Colors.grey.withValues(alpha: opacity!);
        case "lightgray":
          return Color.fromARGB(255, 220, 220, 220);
        case "red":
          return Colors.red.withValues(alpha: opacity!);
        case "green":
          return Colors.green.withValues(alpha: opacity!);
        case "lightgreen":
          return Color.fromARGB(255, 51, 255, 51);
        case "blue":
          return Colors.blue.withValues(alpha: opacity!);
        case "yellow":
          return Colors.yellow.withValues(alpha: opacity!);
        case "brown":
          return Colors.brown.withValues(alpha: opacity!);
        case "purple":
          return Colors.purple.withValues(alpha: opacity!);
        case "orange":
          //return Color.fromARGB(255, 255, 178, 102);
          return Colors.orange.withValues(alpha: opacity!);
        default:
          return Colors.black;
      }
    }
  }

  static PdfColor? cvtPDFColor(String? c, double? opacity) {
    PdfColor color;
    if (c == null) return PdfColors.black;
    final List<String> parts = c.split(".");

    if (parts.length == 3) {
      return PdfColor(double.parse(parts[0]) / 255.0, double.parse(parts[1]) / 255.0, double.parse(parts[2]) / 255.0, opacity!);
    } else {
      switch (c.toLowerCase()) {
        case "clear":
          return null;
        case "black":
          color = PdfColors.black;
          break;
        case "white":
          color = PdfColors.white;
          break;
        case "gray":
          color = PdfColors.grey;
          break;
        case "lightgray":
          color = PdfColors.grey;
          break;
        case "red":
          color = PdfColors.red;
          break;
        case "green":
          color = PdfColors.green;
          break;
        case "blue":
          color = PdfColors.blue;
          break;
        case "yellow":
          color = PdfColors.yellow;
          break;
        case "brown":
          color = PdfColors.brown;
          break;
        case "purple":
          color = PdfColors.purple;
          break;
        case "orange":
          color = PdfColors.orange;
          break;
        default:
          return PdfColors.black;
      }
      return PdfColor(color.red, color.green, color.blue, opacity!);
    }
  }

  static void adjustPoint(EBDirective dir, String? attr, Offset adj) {
    if (!dir.containsKey(attr)) return;
    String adjX;
    String adjY;
    if (attr == "points") {
      final adjPoints = [];
      for (String pt in dir["points"].split(";")) {
        adjX = (double.parse(pt.split(",")[0]) + adj.dx / 72).toStringAsFixed(2);
        adjY = (double.parse(pt.split(",")[1]) + adj.dy / 72).toStringAsFixed(2);
        adjPoints.add("$adjX,$adjY");
      }
      dir[attr!] = adjPoints.join(";");
    } else {
      final String pt = dir[attr];
      adjX = (double.parse(pt.split(",")[0]) + adj.dx / 72).toStringAsFixed(2);
      adjY = (double.parse(pt.split(",")[1]) + adj.dy / 72).toStringAsFixed(2);
      dir[attr!] = "$adjX,$adjY";
    }
  }

  static Map<String, int> getImageSize(Uint8List image) {
    final im = img.decodeImage(image)!;
    return {"width": im.width, "height": im.height};
  }

  static Future<ImageInfo> getImageInfo(Image img) async {
    final c = Completer<ImageInfo>();
    img.image.resolve(ImageConfiguration()).addListener(ImageStreamListener((ImageInfo i, bool _) {
      c.complete(i);
    }));
    return c.future;
  }

  static void displayRows(String title, EBDirectives rows, List<String> fieldNames) {
    String comma;
    var s = "\n$title\n";
    var nRow = 0;
    for (EBDirective row in rows) {
      s += "--- $nRow: {";
      comma = "";
      if (fieldNames.isNotEmpty) {
        for (var fieldName in fieldNames) {
          s += "$comma$fieldName:${row[fieldName]}";
          comma = ", ";
        }
      } else {
        for (var fieldName in row.keys) {
          s += "$comma$fieldName:${row[fieldName]}";
          comma = ", ";
        }
      }
      nRow += 1;
      s += "}\n";
    }
    print(s);
  }

  static int timeStamp() {
    return DateTime.now().toUtc().millisecondsSinceEpoch;
  }

  static String dateFromTimestamp(String millisecondsSinceEpochStr) {
    final millisecondsSinceEpoch = int.tryParse(millisecondsSinceEpochStr);
    if (millisecondsSinceEpoch == null) {
      return "";
    }
    final dateTime = DateTime.fromMillisecondsSinceEpoch(millisecondsSinceEpoch);

    // Month abbreviations
    const monthNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

    final month = monthNames[dateTime.month - 1];
    final day = dateTime.day;
    final year = dateTime.year;

    int hour = dateTime.hour;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final amPm = hour >= 12 ? 'pm' : 'am';
    if (hour > 12) {
      hour -= 12;
    } else if (hour == 0) {
      hour = 12;
    }

    return "$month $day $year  $hour:$minute$amPm";
  }

  // static  String now() {
  //   final DateTime now = DateTime.now();
  //   final DateFormat formatter = DateFormat('Hms');
  //   return formatter.format(now);
  // }

  static String generateKey() {
    final chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz1234567890";
    var s = "";
    final r = Random();
    for (var i = 0; i < 10; i++) {
      s += chars[r.nextInt(chars.length - 1)];
    }
    return s;
  }

  static void log(String msg) {
    var now = DateFormat("MMM dd hh:mm:ss a").format(DateTime.now());
    now = now.replaceAll(" PM", "pm").replaceAll(" AM", "am").replaceAll(" 0", " ");
    print("$now $msg");
  }

  // static void log(String s) {
  //   if (s.length < 90) {
  //     print("$s");
  //   } else {
  //     print(" ${s.substring(0, 90)}");
  //     print("+${s.substring(90)}");
  //   }
  // }
  static void addBreadcrumb(String msg) {
    if (EBAuth.dartBreadcrumbs) {
      Sentry.addBreadcrumb(Breadcrumb(message: msg));
    }
  }

  static void directiveAddBreadcrumb(String msg) {
    Sentry.addBreadcrumb(Breadcrumb(message: msg));
  }

  static void createLogEntry(String msg) {
    Sentry.captureMessage(msg);
  }

  static String lockedByDateTime() {
    final now = DateTime.now();
    final monthDay = DateFormat('MMM d').format(now); // e.g., Apr 16
    final hourMinute = DateFormat('h:mma').format(now).toLowerCase(); // e.g., 2:47pm
    return '$monthDay at $hourMinute';
  }

  /// Prompts the user to select a PDF file and returns the file's bytes.
  /// Returns null if the user cancels or the file is not a PDF.
  static Future<Uint8List?> pickPdfForUpload() async {
    // Open file picker for PDF files
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true, // Important to get file bytes
    );

    if (result != null && result.files.single.bytes != null) {
      final pickedFile = result.files.single;

      if (pickedFile.extension?.toLowerCase() == 'pdf') {
        return pickedFile.bytes!;
      }
    }
    return null;
  }
}
