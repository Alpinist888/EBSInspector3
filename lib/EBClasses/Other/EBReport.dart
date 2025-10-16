// @formatter:off
//  https://achinthaisuru444.medium.com/sending-emails-using-flutter-f588387280db
//  https://www.iditect.com/how-to/58746254.html11

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as UI;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:exif/exif.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:image_size_getter/image_size_getter.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf_crypto/pdf_crypto.dart';
import 'package:printing/printing.dart';
import 'package:sendgrid_mailer/sendgrid_mailer.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:validators/validators.dart';

import '../../extensions.dart';
import '../../widgets/alert.dart';
import '../Compiler/EBTypes.dart';
import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';
import '../Database/EBQuery.dart';
import '../Images/EBDraw.dart';
import '../Images/EBStorage.dart';
import '../UI/EBForm.dart';
import '../form_control_widgets/html_editor.dart';
import '../form_control_widgets/zip_download.dart';
import 'EBAppController.dart';
import 'EBEmail.dart';
import 'EBUtil.dart';

Future<UI.Image> loadUiImage(String imageAssetPath) async {
  final data = await rootBundle.load(imageAssetPath);
  final completer = Completer<UI.Image>();
  UI.decodeImageFromList(Uint8List.view(data.buffer), completer.complete);
  return completer.future;
}

String sortAreaCode(String s) {
  final String part1 = s.split(".")[0];
  String part2 = "";
  if (s.contains(".")) {
    part2 = s.split(".")[1];
  }
  final String result = "${part1.padLeft(4, "0")}.${part2.padLeft(4, "0")}";
  return result;
}

void delayBlocking(Duration duration) {
  final start = DateTime.now();
  while (DateTime.now().difference(start) < duration) {
    // Busy-waiting
  }
}

class EBReport extends StatelessWidget {
  EBReport({super.key, this.templateName, this.directives});
  final String? templateName;
  final EBDirectives? directives;
  static late BuildContext alertContext;
  static bool editorTraceMode = true;
  static int breakAtDirectiveNumber = 9;
  static int breakAfterDirectiveNumber = 9999;
  static int? currentDirectiveNumber = 0;
  static Map<String, String?> queryRow = {};
  static EBDirectives? photoDownloadProcedure = [];
  static Map<String, Future<Uint8List> Function()> downloadURLs = {};
  static String? photoDownloadZipFilename = "images.zip";
  static List<String> memoryTest = [];
  static bool traceMode = false;

  PdfPreview? preview;

  @override
  Widget build(BuildContext context) {
    debugPrint("EBReport build");

    // Align parent collections
    // if (EBDatabase.collections.containsKey("Projects")) {
    //   EBDatabase.collections["Projects"].selectedRowKey = EBDatabase.collections["Inspections"].selectedRow()["ProjectID"];
    // }
    alertContext = context;
    if (EBDatabase.collections.containsKey("Inspections") &&
        templateName != "InspectionReport_Billing" &&
        templateName != "InspectionReport_Invoice" &&
        templateName != "InspectionReport_Payments") {
      if (EBDatabase.collections["Inspections"]!.selectedRowKey!.isEmpty) {
        return Center(child: Text("Please select an inspection"));
      }
      EBDatabase.collections["Inspections"]!.alignParents();
    }
    var showMenuBar = true;
    if (templateName == "HomeScreenReport") showMenuBar = false;

    return StreamBuilder<String>(
      stream: null,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          final request = snapshot.data;
        }
        var actions = <PdfPreviewAction>[
          PdfPreviewAction(
            icon: Icon(Icons.download_rounded),
            onPressed: (context, build, format) async {
              String? pdfName = "InspectionReport";
              if (EBDatabase.defineVars.containsKey("#PDFName#")) pdfName = EBDatabase.defineVars["#PDFName#"];
              if (!pdfName!.toLowerCase().endsWith(".pdf")) pdfName += ".pdf";
              final data = await build(format);
              await Printing.sharePdf(bytes: data, filename: pdfName);
            },
          ),

          // PdfPreviewAction(icon: Icon(Icons.cloud), onPressed: (context, build, format) async {
          //   final data = await build(format);
          // }),
          //
        ];

        if (kIsWeb) {
          // PHOTO DOWNLOAD BUTTON - If on browser
          actions.add(
            PdfPreviewAction(
              icon: Icon(Icons.photo_album_rounded),
              onPressed: (context, build, format) async {
                if (!(await EBUtil.isConnected())) {
                  await alert(context: context, title: "Photo download not available", message: "No Internet connection");
                  return;
                }

                // Check that there are download Photos (<PhotoDownloadProcedure> in template and photos in the report)
                if (EBReport.photoDownloadProcedure!.isEmpty) {
                  await alert(context: context, title: "Photo download is not available", message: "Not configured for your template.");
                } else {
                  await reportPreview(format, templateName, EBReport.photoDownloadProcedure);
                  if (EBReport.downloadURLs.isEmpty) {
                    await alert(context: context, title: "No photos are available for download", message: "There are no inspection photos in this report.");
                  } else {
                    await downloadAsZip(context, EBReport.downloadURLs, zipFilename: EBReport.photoDownloadZipFilename);
                    await alert(context: context, title: "Zip file ${EBReport.photoDownloadZipFilename} created.", message: "Download completed");
                  }
                }
              },
            ),
          );
        }

        if (!kIsWeb) {
          // Add EMail button if on mobile device
          actions.add(
            PdfPreviewAction(
              icon: Icon(Icons.email),
              onPressed: (context, build, format) async {
                if (!(await EBUtil.isConnected())) {
                  await alert(context: context, title: "Email not available", message: "No Internet connection");
                  return;
                }
                String? pdfName = "InspectionReport";
                if (EBDatabase.defineVars.containsKey("#PDFName#")) {
                  pdfName = EBDatabase.defineVars["#PDFName#"];
                  pdfName = EBDatabase.evaluate(pdfName);
                }
                if (!pdfName!.toLowerCase().endsWith(".pdf")) pdfName += ".pdf";
                final data = await build(format);
                //if (kReleaseMode)
                await EBEmail(context: context, attachment: data, filename: pdfName);

                // Send AquaCoast Server Email
                if (EBAuth.templateName == "aquacoast2" || (EBAuth.templateName == "mte" && !kReleaseMode)) {
                  final project = EBDatabase.collections["Projects"]!.selectedRow();
                  final inspection = EBDatabase.collections["Inspections"]!.selectedRow();
                  var insNumber = EBDatabase.evaluate("#inspection.InspectionNumber.paddedInt#")!;
                  insNumber = "#$insNumber";
                  final insDate = EBDatabase.evaluate("#inspection.InspectionDate.sortDate#");
                  final pdfName = "${project["ProjectNumber"]} ${project["ProjectName"]} Report $insNumber $insDate";

                  final mailer = Mailer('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'); // Max Aussem SendGrid account
                  final fromAddress = Address("jmaybee@eBusiness-solutions.ca");
                  final serverEmail = EBDatabase.evaluate("settings.Preferences.ServerEmail")!;
                  var toAddress = Address(serverEmail);
                  toAddress = Address("jmaybee@eBusiness-Solutions.ca");
                  final subject = "Test"; //pdfName;
                  final content = Content('text/plain', "");
                  final personalization = Personalization([toAddress]);
                  final pdfBase64 = base64Encode(data);

                  final att = Attachment(pdfBase64, pdfName, type: 'application/pdf', disposition: 'attachment');

                  final email = Email([personalization], fromAddress, subject, content: [content]);
                  //final email = Email([personalization], fromAddress, subject, content: [content], attachments: [att]);
                  await mailer.send(email).then((result) {
                    debugPrint("---- Server Email sent");
                  }).catchError((error, stack) {
                    debugPrint("---- Failed to send server EMail: $error\n$stack");
                  });
                  await Future.delayed(Duration(milliseconds: 1000));
                  debugPrint("Done");
                }
              },
            ),
          );
        }
        if (directives!.isNotEmpty) actions = [];

        Widget previewWidget = PdfPreview(
          canChangeOrientation: false,
          canChangePageFormat: false,
          allowSharing: false,
          allowPrinting: false, //showMenuBar,
          maxPageWidth: 800.0,
          actions: actions,
          //dpi: 150,
          build: ((format) => reportPreview(format, templateName, directives) as FutureOr<Uint8List>) as FutureOr<Uint8List> Function(PdfPageFormat),
        );
        if (!kIsWeb) previewWidget = InteractiveViewer(maxScale: 4.0, child: previewWidget);
        return previewWidget;
      },
    );
  }
}

Future<Uint8List> reportPreview(PdfPageFormat format, templateName, directives) async {
  var pageSize = {"width": 8.5, "height": 11.0};
  final margins = {"left": 0.3, "right": 0.4, "top": 1.4, "bottom": 0.8};
  var indents = {"left": 0.0, "right": 0.0};
  var cursor = {"x": .3, "y": .4};
  final defineDirectives = <String, dynamic>{};
  var pageMask = <Map<dynamic, dynamic>>[];
  final savedCursors = <String, Map<String, double>>{};
  Map<String, double> p1, p2, p3, p4;
  double? lastLineHeight = 0.3;
  var keepTogetherTestActive = false;
  double? keepTogetherMaxPosition = 0;
  final setValues = {};
  var lastImageLocation = {"x": 0.0, "y": 0.0, "width": 6.0, "height": 4.0};
  var moveToPage = 0;
  var bulletNumber = 0;
  var bullet2Number = 0;
  final speedTrace = false;
  final tableCalc = <String, double>{};
  int watchCount = 0;

  if (speedTrace) print("${DateTime.now()} Start");
  final fonts = <String, EBDirective>{};
  fonts["karla"] = {};
  fonts["karla"]!["regular"] = pw.Font.ttf(await rootBundle.load('assets/fonts/karla.regular.ttf'));
  fonts["karla"]!["bold"] = pw.Font.ttf(await rootBundle.load('assets/fonts/karla.bold.ttf'));
  fonts["karla"]!["italic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/karla.italic.ttf'));
  fonts["karla"]!["bolditalic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/karla.bolditalic.ttf'));

  fonts["montserrat"] = {};
  fonts["montserrat"]!["regular"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Montserrat-Thin.ttf'));
  fonts["montserrat"]!["bold"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Montserrat-Bold.ttf'));
  fonts["montserrat"]!["italic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Montserrat-Italic.ttf'));
  fonts["montserrat"]!["bolditalic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Montserrat-BoldItalic.ttf'));

  fonts["notosans"] = {};
  fonts["notosans"]!["regular"] = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Regular.ttf'));
  fonts["notosans"]!["bold"] = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Bold.ttf'));
  fonts["notosans"]!["italic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-Italic.ttf'));
  fonts["notosans"]!["bolditalic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSans-BoldItalic.ttf'));

  fonts["veronaserial"] = {};
  fonts["veronaserial"]!["regular"] = pw.Font.ttf(await rootBundle.load('assets/fonts/VeronaSerial-Regular.ttf'));
  fonts["veronaserial"]!["bold"] = pw.Font.ttf(await rootBundle.load('assets/fonts/VeronaSerial-Bold.ttf'));
  fonts["veronaserial"]!["italic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/VeronaSerial-Regular.ttf'));
  fonts["veronaserial"]!["bolditalic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/VeronaSerial-Regular.ttf'));

  // Google ttf fonts
  // courier   - https://fonts.google.com/specimen/Courier+Prime?query=courier
  // Helvetica - https://fonts.google.com/specimen/Arimo?query=arimo
  // Times     - https://fonts.google.com/specimen/Tinos
  // Arial     - https://fonts.google.com/specimen/Roboto?query=roboto

  fonts["courier"] = {};
  fonts["courier"]!["regular"] = pw.Font.ttf(await rootBundle.load('assets/fonts/CourierPrime-Regular.ttf'));
  fonts["courier"]!["bold"] = pw.Font.ttf(await rootBundle.load('assets/fonts/CourierPrime-Bold.ttf'));
  fonts["courier"]!["italic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/CourierPrime-Italic.ttf'));
  fonts["courier"]!["bolditalic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/CourierPrime-BoldItalic.ttf'));

  fonts["helvetica"] = {};
  fonts["helvetica"]!["regular"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Arimo-Regular.ttf'));
  fonts["helvetica"]!["bold"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Arimo-Bold.ttf'));
  fonts["helvetica"]!["italic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Arimo-Italic.ttf'));
  fonts["helvetica"]!["bolditalic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Arimo-BoldItalic.ttf'));

  fonts["times"] = {};
  fonts["times"]!["regular"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Tinos-Regular.ttf'));
  fonts["times"]!["bold"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Tinos-Bold.ttf'));
  fonts["times"]!["italic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Tinos-Italic.ttf'));
  fonts["times"]!["bolditalic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Tinos-BoldItalic.ttf'));

  fonts["arial"] = {};
  fonts["arial"]!["regular"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  fonts["arial"]!["bold"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
  fonts["arial"]!["italic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Italic.ttf'));
  fonts["arial"]!["bolditalic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-BoldItalic.ttf'));
  // fonts["fff"] = {};
  // fonts["fff"]["regular"] = pw.Font.ttf(await rootBundle.load('assets/fonts/ggg-Regular.ttf'));
  // fonts["fff"]["bold"] = pw.Font.ttf(await rootBundle.load('assets/fonts/ggg-Bold.ttf'));
  // fonts["fff"]["italic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/ggg-Regular.ttf'));
  // fonts["fff"]["bolditalic"] = pw.Font.ttf(await rootBundle.load('assets/fonts/ggg-Regular.ttf'));

  //font1 ??= await PdfGoogleFonts.openSansRegular();  // GoogleFonts won't work offline

  // This is a "cludgy" approach to solving the RAM requirement for merged PDF content in the New Construction Pre-Roof report
  // This logic checks the InspectionType to determine if the RAMPreRoofPages2To5.pdf is required.
  PdfDocument doc;
  PdfPage page;

  EBUtil.addBreadcrumb('EBReport: Generating $templateName');

  if (EBAuth.templateName == "roofassetNewCons" && EBDatabase.evaluate("inspection.InspectionType") == "Pre-Roof") {
    final existing = await rootBundle.load('assets/images/RAMPreRoofPages2To5.pdf');
    final pdoc = pw.Document.load(PdfDocumentParser(existing.buffer.asUint8List()));
    doc = pdoc.document;
    page = PdfPage(doc, pageFormat: PdfPageFormat.letter, index: 0);
  } else {
    doc = PdfDocument(pageMode: PdfPageMode.outlines);
    page = PdfPage(doc, pageFormat: PdfPageFormat.letter);
    //page = PdfPage(doc, pageFormat: PdfPageFormat(4.0 * 72.0, 11.0 * 72.0));
  }

  var canvas = page.getGraphics();
  final r = EBDraw();
  r.pdfPage = page;
  r.pdfCanvas = page.getGraphics();
  r.drawToPDF = true;

  final pageCanvas = [];
  pageCanvas.add(canvas);
  EBDatabase.defineVars["#PageNumber#"] = "1";
  if (speedTrace) print("${DateTime.now()} Setup completed");
  void moveTop() {
    cursor = {"x": margins["left"]! + indents["left"]!, "y": margins["top"]! + indents["right"]!};
  }

  void moveTo(double x, double y) {
    canvas.moveTo(x * 72, (11.0 - y) * 72);
  }

  void moveDown(d) {
    cursor["y"] = cursor["y"]! + d;
  }

  void drawLine(EBDirective directive) {
    final x1 = double.parse(directive["from"].split(",")[0]);
    final y1 = double.parse(directive["from"].split(",")[1]);
    final x2 = double.parse(directive["to"].split(",")[0]);
    final y2 = double.parse(directive["to"].split(",")[1]);

    //if (keepTogetherTestActive) {
    //  keepTogetherMaxPosition = max(keepTogetherMaxPosition, cursor["y"] + height);
    //} else {
    canvas.moveTo(x1 * 72, (11.0 - y1) * 72);
    canvas.lineTo(x2 * 72, (11.0 - y2) * 72);
    canvas.setLineWidth(directive["linewidth"]);
    canvas.setStrokeColor(EBUtil.cvtPDFColor(directive["linecolor"], 1.0));
    canvas.strokePath();
    //}
  }

  void drawBox(EBDirective directive) {
    final width = double.parse(EBDatabase.evaluate(directive["width"].toString())!);

    double height;
    if (directive["height"].toString().toLowerCase() == "#memoheight#") {
      height = double.parse(EBDatabase.defineVars["#MemoHeight#"]!);
    } else if (directive["height"].toString().toLowerCase() == "#memoreportheight#") {
      height = double.parse(EBDatabase.defineVars["#MemoReportHeight#"]!);
    } else {
      height = directive["height"];
    }
    final p1 = cursor;
    final Map<String, double> p2 = {"x": p1["x"]! + width, "y": p1["y"]! + height};

    // A box is drawn as a horizontal line with the line height set to the box height
    final double x1 = min(p1["x"]!, p2["x"]!);
    final double y1 = min(p1["y"]!, p2["y"]!);
    final double x2 = max(p1["x"]!, p2["x"]!);
    final double y2 = max(p1["y"]!, p2["y"]!);

    if (keepTogetherTestActive) {
      keepTogetherMaxPosition = max(keepTogetherMaxPosition!, cursor["y"]! + height);
    } else {
      canvas.saveContext();
      canvas.setGraphicState(PdfGraphicState(opacity: directive["opacity"]));
      canvas.moveTo(x1 * 72, (11.0 - y1) * 72);
      canvas.lineTo(x2 * 72, (11.0 - y1) * 72);
      canvas.lineTo(x2 * 72, (11.0 - y2) * 72);
      canvas.lineTo(x1 * 72, (11.0 - y2) * 72);
      canvas.lineTo(x1 * 72, (11.0 - y1) * 72);
      final fill = EBUtil.cvtPDFColor(directive["fillcolor"], .1);
      canvas.setFillColor(EBUtil.cvtPDFColor(directive["fillcolor"], .1)); //directive["opacity"]));
      canvas.fillPath();

      canvas.moveTo(x1 * 72, (11.0 - y1) * 72);
      canvas.lineTo(x2 * 72, (11.0 - y1) * 72);
      canvas.lineTo(x2 * 72, (11.0 - y2) * 72);
      canvas.lineTo(x1 * 72, (11.0 - y2) * 72);
      canvas.lineTo(x1 * 72, (11.0 - y1) * 72);
      canvas.setLineWidth(directive["linewidth"]);
      canvas.setStrokeColor(EBUtil.cvtPDFColor(directive["linecolor"], .1)); //1.0));
      canvas.strokePath();
      canvas.restoreContext();
    }
  }

  void startNewPage() {
    page = PdfPage(doc, pageFormat: PdfPageFormat.letter);
    canvas = page.getGraphics();
    pageCanvas.add(canvas);
    cursor = {"x": 0.0, "y": 0.0};
    r.pdfCanvas = canvas;
    final pageNumber = (int.parse(EBDatabase.defineVars["#PageNumber#"]!) + 1).toString();
    EBDatabase.defineVars["#PageNumber#"] = pageNumber;
  }

  double textWidth(EBDirective directive) {
    final double? width = directive["width"] * 72.0;
    var weight = pw.FontWeight.normal;

    if (directive["bold"]) weight = pw.FontWeight.bold;

    // color, bgColor, align and underline don't affect the size and are set to defaults.
    final color = PdfColors.black;
    PdfColor? bgColor; //PdfColors.white;
    final align = pw.Alignment.topLeft;
    final underline = pw.TextDecoration.none;
    final text = EBDatabase.evaluate(directive["data"])!;
    final size = pw.Widget.measure(
      pw.Container(
        margin: pw.EdgeInsets.only(top: 0, left: 0),
        alignment: align,
        height: directive["fontsize"],
        color: bgColor, // background
        child: pw.Text(
          text,
          style: pw.TextStyle(fontSize: directive["fontsize"], fontWeight: weight, color: color, decoration: underline),
          textAlign: pw.TextAlign.left,
        ),
      ),
      canvas: canvas,
      page: page,
    );
    return size.x / 72;
  }

  pw.TextStyle textStyle(EBDirective directive) {
    // Set fontName, fontSize, color, weight, underline from directive
    String? fontName = directive["fontname"].toLowerCase();

    pw.Font fontNormal, fontBold, fontItalic, fontBoldItalic;
    if (!fonts.containsKey(fontName)) {
      print("*** Invalid font = $fontName - Helvetica used");
      fontName = "helvetica";
    }
    if (fonts.containsKey(fontName)) {
      fontNormal = fonts[fontName]!["regular"];
      fontBold = fonts[fontName]!["bold"];
      fontItalic = fonts[fontName]!["italic"];
      fontBoldItalic = fonts[fontName]!["bolditalic"];
    } else {
      print("*** Invalid font = $fontName - Helvetica used");
      fontNormal = pw.Font.helvetica();
      fontBold = pw.Font.helveticaBold();
      fontItalic = pw.Font.helveticaOblique();
      fontBoldItalic = pw.Font.helveticaBoldOblique();
    }

    final double? fontSize = directive["fontsize"];
    final color = EBUtil.cvtPDFColor(directive["fontcolor"], 1.0);

    var weight = pw.FontWeight.normal;
    if (directive["bold"]) weight = pw.FontWeight.bold;

    var underline = pw.TextDecoration.none;
    if (directive["underline"]) underline = pw.TextDecoration.underline;

    var italic = pw.FontStyle.normal;
    if (directive["italic"]) italic = pw.FontStyle.italic;

    return pw.TextStyle(
      fontNormal: fontNormal,
      fontBold: fontBold,
      fontItalic: fontItalic,
      fontBoldItalic: fontBoldItalic,
      fontSize: fontSize,
      fontStyle: italic,
      color: color,
      fontWeight: weight,
      decoration: underline,
    );
  }

  void drawText(EBDirective directive) {
    //, pw.Font font
    if (keepTogetherTestActive) return;
    final bgColor = EBUtil.cvtPDFColor(directive["backgroundcolor"], .1);
    var align = pw.Alignment.topLeft;
    if (directive["align"].toLowerCase() == "center") align = pw.Alignment.topCenter;
    if (directive["align"].toLowerCase() == "right") align = pw.Alignment.topRight;
    double? width = directive["width"] * 72.0;
    if (width == 0) {
      width = textWidth(directive) * 72.0 + 1.0; // 1.0 is added due to apparent defect in _textWidth. "N/A" got truncated to "N/" in C9 QA report.
    }
    var text = EBDatabase.evaluate(directive["data"])!;
    text = text.replaceAll("’", "'").replaceAll("”", '"');
    if (directive.containsKey("prefix")) text = EBDatabase.evaluate(directive["prefix"])! + text;
    if (directive.containsKey("suffix")) text = text + EBDatabase.evaluate(directive["suffix"])!;
    String? link = "";
    if (directive.containsKey("link")) link = directive["link"];
    //final Uint8List fontData = File('open-sans.ttf').readAsBytesSync();
    //final Uint8List fontData = File('NotoSans-Regular.ttf').readAsBytesSync();
    //final ttf = pw.Font.ttf(fontData.buffer.asByteData());
    pw.RichText child;

    if (link!.isEmpty) {
      child = pw.Text(text, style: textStyle(directive));
    } else {
      child = pw.RichText(text: pw.TextSpan(text: text, annotation: pw.AnnotationUrl(link), style: textStyle(directive)));
    }

    pw.Widget.draw(
      pw.Container(
        margin: pw.EdgeInsets.only(top: 0, left: 0),
        alignment: align,
        width: width,
        height: directive["fontsize"] * 1.2,
        color: bgColor,
        child: child,

        // child: pw.Opacity(
        //   opacity: .5,
        //   child: child),

        // child: pw.Stack(
        //   alignment: align,
        //   children: [
        //     pw.Opacity(
        //       opacity: .5, //bgColor.alpha,
        //       child: pw.Container(
        //         color: bgColor,
        //       ),
        //     ),
        //     pw.Text(text, style: textStyle(directive)),
        //   ],
        // ),

        //   child: pw.Stack(
        //     alignment: align,
        //     children: [
        //       pw.Opacity(
        //         opacity: bgColor.alpha,
        //         child: pw.Text(
        //           text,// style: textStyle(directive)
        //           ),

        //         ),
        //     ],
        //   ),
        // ),
      ),
      offset: PdfPoint(cursor["x"]! * 72, (11.0 - cursor["y"]!) * 72),
      canvas: canvas,
      page: page,
      constraints: pw.BoxConstraints(maxWidth: width!, maxHeight: directive["fontsize"]),
    );
    //canvas.restoreContext();
    cursor["x"] = cursor["x"]! + width / 72.0;
  }

  Map<String, double> memoSize(EBDirective directive) {
    final double width = directive["width"];
    var weight = pw.FontWeight.normal;
    if (directive["bold"]) weight = pw.FontWeight.bold;

    // color, bgColor, align and underline don't affect the size and are set to defaults.
    final color = PdfColors.black;
    final bgColor = PdfColors.white;
    final textAlign = pw.TextAlign.left;
    final underline = pw.TextDecoration.none;

    final text = EBDatabase.evaluate(directive["data"])!;

    final size = pw.Widget.measure(
      pw.Container(
        margin: pw.EdgeInsets.only(top: 0, left: 0),
        width: width * 72.0,
        color: bgColor,
        child: pw.Text(
          text,
          //style: pw.TextStyle(fontSize: directive["fontsize"], fontWeight: weight, color: color, decoration: underline), textAlign: textAlign)),
          style: textStyle(directive),
          textAlign: textAlign,
        ),
      ),

      //child: pw.Text(text + " ",
      //    style: textStyle(directive), textAlign: textAlign)),
      canvas: canvas,
      page: page,
      constraints: pw.BoxConstraints(maxWidth: width * 72.0),
    );
    return {"width": size.x / 72, "height": size.y / 72};
  }

  Future<EBDirective> memoSizeHTML(EBDirective directive) async {
    final double width = directive["width"];
    var weight = pw.FontWeight.normal;
    if (directive["bold"]) weight = pw.FontWeight.bold;

    // color, bgColor, align and underline don't affect the size and are set to defaults.
    final color = PdfColors.black;
    final bgColor = PdfColors.white;
    final textAlign = pw.TextAlign.left;
    final underline = pw.TextDecoration.none;

    final text = EBDatabase.evaluate(directive["data"]);

    final size = pw.Widget.measure(
      pw.Container(
        margin: pw.EdgeInsets.only(top: 0, left: 0),
        width: width * 72.0,
        color: bgColor,
        child: await drawHtml(text, style: textStyle(directive), textAlign: textAlign),
      ),
      canvas: canvas,
      page: page,
      constraints: pw.BoxConstraints(maxWidth: width * 72.0),
    );
    return {"width": size.x / 72, "height": size.y / 72};
  }

  Future<Map<String, dynamic>> imageSize0(EBDirective directive, pw.ImageProvider image) async {
    var photoName = directive["name"];
    if (photoName.contains("#")) photoName = EBDatabase.evaluate(photoName);
    // final imageData = EBDatabase.images[photoName]["image"];
    //final image = pw.MemoryImage(imageData.buffer.asUint8List());
    // final image = pw.MemoryImage(imageData);

    final double? width = directive["width"] * 72.0;
    final weight = pw.FontWeight.normal;

    final size = pw.Widget.measure(
      pw.Container(
        width: directive["width"] * 72.0,
        height: directive["height"] * 72.0,
        margin: pw.EdgeInsets.only(top: 0, left: 0),
        child: pw.Image(image),
        // pw.Placeholder(),
      ),
      canvas: canvas,
      page: page,
      //constraints: pw.BoxConstraints(maxWidth: 200),
    );
    return {"width": size.x / 72, "height": size.y / 72};
  }

  Uint8List rotateUint8List(Uint8List uint8List, int width, int height) {
    final rotatedData = Uint8List(uint8List.length);

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final newIndex = x * height + (height - y - 1);
        final currentIndex = y * width + x;
        rotatedData[newIndex] = uint8List[currentIndex];
      }
    }

    return rotatedData;
  }

  Uint8List rotateImage(Uint8List imageData, int width, int height, int degrees) {
    if (degrees % 90 != 0 || degrees < 0 || degrees > 270) {
      throw ArgumentError('Degrees must be 0, 90, 180, or 270');
    }

    final rotatedImageData = List<int>.filled(imageData.length, 0);

    for (var x = 0; x < width; x++) {
      for (var y = 0; y < height; y++) {
        final sourceIndex = x + y * width;
        int destIndex;

        switch (degrees) {
          case 90:
            destIndex = (width - y - 1) + x * height;
            break;
          case 180:
            destIndex = (width - x - 1) + (height - y - 1) * width;
            break;
          case 270:
            destIndex = y + (height - x - 1) * width;
            break;
          default:
            destIndex = sourceIndex;
            break;
        }

        rotatedImageData[destIndex] = imageData[sourceIndex];
      }
    }

    return Uint8List.fromList(rotatedImageData);
  }

  Future<void> drawImage(EBDirective directive) async {
    EBAppController.debugActive = true;
    pw.ImageProvider image;

    // allocatedWidth & allocatedHeight - The size provided in the directive
    // imageWidth & imageHeight         - The size of the image, obtained from the url
    // renderedWidth, renderedHeight    - The rendered size when the image is scaled within the allocated size.
    final double allocatedWidth = directive["width"];
    final double allocatedHeight = directive["height"];
    double? renderedWidth = directive["width"];
    double? renderedHeight = directive["height"];
    double imageWidth;
    double imageHeight;
    var imageName = EBDatabase.evaluate(directive["data"])!;
    var url = imageName;
    final storageName = imageName.filenameFromUrl();
    final s = EBStorage();

    if (url.startsWith("size:")) {
      final iPt = url.indexOf(";");
      url = url.substring(iPt + 1);
    }

    Uint8List? u8List;
    if (EBDatabase.online) {
      if (EBStorage.cache.containsKey("${storageName}xxxxx")) {
        u8List = EBStorage.cache[storageName];
        image = pw.MemoryImage(u8List!);
        //print("--- $storageName retrieved from cache");
      } else {
        image = await networkImage(url);
        final response = await http.get(Uri.parse(url));
        u8List = response.bodyBytes;
        //EBStorage.cache[storageName] = u8List;
      }
    } else {
      imageName = imageName.filenameFromUrl();

      u8List = await s.getFromDevicePhotos(imageName);
      image = pw.MemoryImage(u8List);
    }

    // Display EXIF Orientation
    final dateMap = <XFile, String>{};
    final exif = await readExifFromBytes(u8List);

    final imageSize = ImageSizeGetter.getSizeResult(MemoryInput(u8List)).size;
    imageWidth = imageSize.width.toDouble();
    imageHeight = imageSize.height.toDouble();
    if ("${exif["Image Orientation"]}".contains("Rotated")) {
      final iSave = imageHeight;
      imageHeight = imageWidth;
      imageWidth = iSave;
    }

    final imgAspect = imageHeight / imageWidth;
    final allocatedAspect = allocatedHeight / allocatedWidth;

    imageName = imageName.filenameFromUrl();
    if (allocatedAspect > imgAspect) {
      // Reduce height
      renderedHeight = allocatedWidth * imgAspect;
      renderedWidth = allocatedWidth;
    } else {
      // Reduce width
      renderedWidth = allocatedHeight / imgAspect;
      renderedHeight = allocatedHeight;
    }

    // Set left and top margins based on align
    var leftMargin = 0.0;
    var topMargin = 0.0;

    switch (directive["align"].toLowerCase()) {
      case "left":
        leftMargin = 0;
        break;

      case "center":
        leftMargin = (allocatedWidth - renderedWidth) / 2;
        topMargin = (allocatedHeight - renderedHeight) / 2;
        break;

      case "right":
        leftMargin = allocatedWidth - renderedWidth;
        break;

      case "top":
        topMargin = 0;
        break;

      case "bottom":
        topMargin = allocatedHeight - renderedHeight;
        break;
    }
    pw.Widget imageWidget = pw.Image(image);
    bool? rotatePortrait = false;
    if (directive.containsKey("rotateportrait")) {
      rotatePortrait = directive["rotateportrait"];
    }
    var imageRotate = 0;
    if ("${exif["Image Orientation"]}".startsWith("Rotated 90") && rotatePortrait!) {
      imageRotate = 1;
      if ("${exif["Image Orientation"]}".startsWith("Rotated 90 CCW")) imageRotate = -1;

      imageWidget = pw.Transform.rotate(angle: (-90 * (3.141592653589793 / 180)) * imageRotate, child: imageWidget);
    }

    double? renderingX, renderingY;

    // Adjust for margins
    renderingX = cursor["x"]! + leftMargin;
    renderingY = cursor["y"]! + topMargin;

    // The image location and size is saved for markup.
    lastImageLocation = {"x": renderingX, "y": renderingY, "width": renderedWidth, "height": renderedHeight};

    // Disable markup for rotated photos
    if (imageRotate != 0) {
      lastImageLocation = {"x": 12.0, "y": 0, "width": renderedWidth, "height": renderedHeight};
    }
    EBDatabase.defineVars["#ImageHeight#"] = "$renderedHeight";
    EBDatabase.defineVars["#ImageWidth#"] = "$renderedWidth";
    EBDatabase.defineVars["#ImageLeft#"] = "${renderingX - margins["left"]!}";
    EBDatabase.defineVars["#ImageBottom#"] = "${renderingY + renderedHeight - margins["top"]!}";

    // Adjust to image height & flip to PDF co-ordinates with 0,0 at bottom left.
    renderingY += renderedHeight;
    renderingY = 11.0 - renderingY;

    if (imageRotate != 0) {
      // Rotated images need to be adjusted.
      // The following values are specific to ILD-NZ and set by trial & error
      renderedWidth *= 1.3;
      renderedHeight *= 1.3;
      renderingX += .5;
      renderingY -= .4;
    }

    if (keepTogetherTestActive) {
      keepTogetherMaxPosition = max(keepTogetherMaxPosition!, cursor["y"]! + renderedHeight);
    } else {
      pw.Widget.draw(
        pw.Container(width: renderedWidth * 72.0, height: renderedHeight * 72.0, margin: pw.EdgeInsets.only(top: 0, left: 0), child: imageWidget),
        canvas: canvas,
        offset: PdfPoint(renderingX * 72.0, renderingY * 72.0),
        page: page,
        //constraints: pw.BoxConstraints(maxWidth: 200),
      );
    }
  }

  Future<void> drawMemo(EBDirective directive1) async {
    final directive = EBDirective.from(directive1); // Copied since it may be modified
    double? width = directive["width"] * 72.0;
    final double? height = directive["height"] * 72.0;

    final color = EBUtil.cvtPDFColor(directive["fontcolor"], 1.0);
    final bgColor = EBUtil.cvtPDFColor(directive["backgroundcolor"], 1.0);

    var align = pw.TextAlign.left;
    if (directive["align"].toLowerCase() == "center") align = align = pw.TextAlign.center;
    if (directive["align"].toLowerCase() == "right") align = align = pw.TextAlign.right;
    if (directive["align"].toLowerCase() == "justify") align = align = pw.TextAlign.justify;

    var text = EBDatabase.evaluate(directive["data"])!;
    if (text.startsWith("<h>")) {
      text = text.substring(3).trim();
      directive["bold"] = true;
    }
    if (text.startsWith("<b>")) {
      text = text.substring(3).trim();
      directive["bold"] = true;
    }
    if (directive["align"].toLowerCase() == "justify") {
      text = text.replaceAll(String.fromCharCode(10), "");
      text = text.replaceAll(String.fromCharCode(13), "");
    }
    text = text.replaceAll("’", "'").replaceAll("”", '"');

    if (keepTogetherTestActive) {
      keepTogetherMaxPosition = max(keepTogetherMaxPosition!, cursor["y"]! + height! / 72.0);
    } else if (directive["tabs"].isNotEmpty) {
      if (text.trim().endsWith(",")) text = text.substring(0, text.length - 1);
      final double? xLeft = cursor["x"];
      final double? y = cursor["y"];
      final List<String> tabStops = directive["tabs"].split(",");
      final nStops = tabStops.length;
      final errorMessages = "";
      for (var line in text.split("\n")) {
        var showCheckMark = true;

        if (line.trim().toLowerCase().startsWith("x ")) {
          line = line.substring(2).trim();
          showCheckMark = false;
        }
        if (line.trim().toLowerCase().startsWith("x,")) {
          line = line.substring(2).trim();
          showCheckMark = false;
        }
        if (showCheckMark && EBAuth.accountName == "Group 161") {
          final u8List = (await rootBundle.load("assets/images/checkMark.png")).buffer.asUint8List();
          final pw.ImageProvider image = pw.MemoryImage(u8List);
          final pw.Widget imageWidget = pw.Image(image);

          final double renderingX = margins["left"]! + .1;
          final renderingY = 11.0 - cursor["y"]! - .15;
          pw.Widget.draw(
            pw.Container(width: 10.0, height: 10.0, margin: pw.EdgeInsets.only(top: 0.0, left: 0.0), child: imageWidget),
            canvas: canvas,
            offset: PdfPoint(renderingX * 72.0, renderingY * 72.0),
            page: page,
          );
        }

        if (line.trim().isEmpty) continue;
        // if (line.split(",").length < nStops) {
        //   errorMessages += "$line\n";
        //   continue;
        // }
        var iCol = 0;
        var tabText = <String>[];
        if (line.split(",").length > nStops) {
          // If there are more columns than tabs provided in the drawMemo directive, then combine the first columns
          // allowing for comma in a name.
          if (line.split(",").length > nStops) {
            var combined = "";
            for (var n = 0; n < line.split(",").length - nStops + 1; n++) {
              if (combined.isNotEmpty) combined += ",";
              combined += line.split(",")[n];
            }

            tabText = [combined];
            for (var n = line.split(",").length - nStops + 1; n < line.split(",").length; n++) {
              tabText.add(line.split(",")[n]);
            }
          }
        } else {
          tabText = [];
          for (var text in line.split(",")) {
            tabText.add(text);
          }
        }

        for (var nTab = 0; nTab < tabStops.length; nTab++) {
          if (tabText.length - 1 < nTab) break;
          if (tabText[nTab].isEmpty) continue;
          double x;
          if (tabStops[nTab].toLowerCase().contains("r")) {
            align = pw.TextAlign.right;
            tabStops[nTab] = tabStops[nTab].toLowerCase().replaceAll("r", "");
            x = 0.0;
            width = double.parse(tabStops[nTab]) * 72.0;
          } else {
            x = xLeft! + double.parse(tabStops[nTab]);
          }
          pw.Widget.draw(
            pw.Container(
              margin: pw.EdgeInsets.only(top: 0, left: 0),
              width: width,
              height: height,
              color: bgColor,
              child: pw.Text(tabText[nTab], style: textStyle(directive), textAlign: align),
            ),
            offset: PdfPoint(x * 72, (11.0 - y!) * 72 - height!),
            canvas: canvas,
            page: page,
            constraints: pw.BoxConstraints(maxWidth: width!),
          );
          iCol += 1;
        }
      }
      if (errorMessages.isNotEmpty) {
        await alert(
          context: EBReport.alertContext,
          title: "Lines in the Distribution List must have ${nStops - 1} commas\nFollowing lines contain errors:",
          message: errorMessages,
        );
      }
    } else {
      // Not tabs
      double? cursorText = cursor["x"];
      if (directive.containsKey("bullets")) {
        if (text.trim().startsWith("- ") || text.trim().startsWith("-- ")) {
          double? cursorBullet = cursor["x"];
          final List<String> parts = directive["bullets"].split(",");
          final String bulletImageFile = parts[0];
          final indent1 = double.parse(parts[1]);
          final indent2 = double.parse(parts[2]);

          if (text.startsWith("- ")) {
            cursorBullet = cursor["x"]! + indent1;
            cursorText = cursorBullet + .25;
          } else {
            cursorBullet = cursor["x"]! + indent2;
            cursorText = cursorBullet + .25;
          }
          final double? cursorSave = cursor["x"];
          cursor["x"] = cursorBullet;
          cursor["y"] = cursor["y"]! + .03; // Required to align the bullet with the text
          directive["width"] -= cursorText;

          ///print("--- bulletImageFile= '$bulletImageFile'");
          if (bulletImageFile == "-") {
            ///print("---- '-' bullet");
          } else {
            await drawImage({"action": "drawimage", "data": "accountimages.$bulletImageFile", "width": .08, "height": .08, "align": "left", "opacity": 1.0});
          }
          width = width! - cursorText;
          cursor["y"] = cursor["y"]! - .03;
          cursor["x"] = cursorSave!;
          text = text.trim().substring(2).trim(); // Remove the "- "
        }
      } else if (directive.containsKey("numericbullets")) {
        if (text.trim().startsWith("- ") || text.trim().startsWith("-- ")) {
          String bulletText;
          double? cursorBullet = cursor["x"];
          final List<String> parts = directive["numericbullets"].split(",");
          final indent1 = double.parse(parts[0]);
          final indent2 = double.parse(parts[1]);

          if (text.startsWith("- ")) {
            cursorBullet = cursor["x"]! + indent1;
            cursorText = cursorBullet + .25;
            bulletNumber += 1;
            bulletText = "$bulletNumber";
            bullet2Number = 0;
          } else {
            cursorBullet = cursor["x"]! + indent2;
            cursorText = cursorBullet + .45;
            bullet2Number += 1;
            bulletText = "$bulletNumber.$bullet2Number";
            final bulletValue = bulletNumber + bullet2Number / 10;
            bulletText = "$bulletValue";
          }
          final double? cursorSave = cursor["x"];
          cursor["x"] = cursorBullet;
          // Draw the Bullet number
          pw.Widget.draw(
            pw.Container(
              margin: pw.EdgeInsets.only(top: 0, left: 0),
              width: 40,
              height: height,
              color: bgColor,
              child: pw.Text(bulletText, style: textStyle(directive), textAlign: align),
            ),
            offset: PdfPoint(cursorBullet * 72, (11.0 - cursor["y"]!) * 72 - height!),
            canvas: canvas,
            page: page,
            constraints: pw.BoxConstraints(maxWidth: .5),
          );
          width = width! - cursorText;
          cursor["x"] = cursorSave!;
          text = text.trim().substring(2).trim(); // Remove the "- "
        }
      } else if (directive.containsKey("bulletindent")) {
        if (text.contains(".")) {
          final iPt = text.indexOf(".");
          final prefix = text.substring(0, iPt).trim();
          if (iPt < 10 && isNumeric(prefix)) {
            final theRest = text.substring(iPt + 1).trim();

            final textDir = EBDirective.from(directive);
            textDir["data"] = "$prefix.  ";
            textDir["width"] = directive["bulletindent"];
            textDir["align"] = "right";
            final saveX = cursor["x"]!;
            final saveY = cursor["y"]!;
            cursor["y"] = cursor["y"]! + .2; // _drawText aligns bottom. _drawMemo aligns top.
            drawText(textDir);
            cursor["x"] = saveX;
            cursor["y"] = saveY;
            cursorText = cursorText! + directive["bulletindent"];
            text = theRest;
            width = width! - (directive["bulletindent"]! * 72.0);
            debugPrint("w=${width / 72.0}");
          }
        }
      }
      bool? drawHTML = false;
      if (directive.containsKey("html")) drawHTML = directive["html"];

      if (drawHTML!) {
        pw.Widget.draw(
          pw.Container(
            margin: pw.EdgeInsets.only(top: 0, left: 0),
            //alignment: align,
            width: width,
            height: height,
            color: bgColor,
            child: await drawHtml(text, style: textStyle(directive), textAlign: align),
          ),
          offset: PdfPoint(cursorText! * 72, (11.0 - cursor["y"]!) * 72 - height!),
          canvas: canvas,
          page: page,
          constraints: pw.BoxConstraints(maxWidth: width!),
        );
      } else {
        // directive["fontname"] = "helvetica";  Removed 06-05-2025 to fix PacInt formatting
        pw.Widget.draw(
          pw.Container(
            margin: pw.EdgeInsets.only(top: 0, left: 0),
            //alignment: align,
            width: width,
            height: height,
            color: bgColor,
            child: pw.Text(text, style: textStyle(directive), textAlign: align),
          ),
          offset: PdfPoint(cursorText! * 72, (11.0 - cursor["y"]!) * 72 - height!),
          canvas: canvas,
          page: page,
          constraints: pw.BoxConstraints(maxWidth: width!),
        );
      }
    }
  }

  Future<bool> processSharedDirective(EBDirective directive) async {
    // ============ processSharedDirectives ============================================
    // if (EBReport.editorTraceMode) {
    //   final firestore = FirebaseFirestore.instance;
    //   final DocumentReference fsRequest = FirebaseFirestore.instance.collection("requests").doc("EditorTraceRequest");
    //   await fsRequest.update({"DirectiveNumber": directive["dirnum"]});
    //   //await Future.delayed(Duration(milliseconds: 500));
    // }

    switch (directive["action"].toLowerCase()) {
      case "memorytest":
        EBReport.memoryTest = [];
        for (var n = 1000; n < 1000 + directive["size"]; n++) {
          EBReport.memoryTest.add("$n" * 250); // 1k
        }
        break;

      case "setpagesize":
        pageSize = {"width": directive["width"], "height": directive["height"]};
        break;

      case "setmargins":
        if (directive.containsKey("left")) margins["left"] = directive["left"];
        if (directive.containsKey("right")) margins["right"] = directive["right"];
        if (directive.containsKey("top")) margins["top"] = directive["top"];
        if (directive.containsKey("bottom")) margins["bottom"] = directive["bottom"];
        //checkMarginsAndIndent("SetMargins");
        break;

      case "setindent":
        indents = {"left": directive["left"], "right": directive["right"]};
        //checkMarginsAndIndent("SetIndent");
        break;

      case "movetop":
        cursor = {"x": margins["left"]! + indents["left"]!, "y": margins["top"]!};
        break;

      case "movebottom":
        cursor = {"x": margins["left"]! + indents["left"]!, "y": pageSize["height"]! - margins["bottom"]!};
        break;

      case "moveup":
        cursor["y"] = cursor["y"]! - directive["distance"];
        break;

      case "movedown":
        double distance;
        if (directive["distance"].toString().toLowerCase() == "#memoheight#") {
          distance = double.parse(EBDatabase.defineVars["#MemoHeight#"]!);
        } else if (directive["distance"].toString().toLowerCase() == "#memoreportheight#") {
          distance = double.parse(EBDatabase.defineVars["#MemoReportHeight#"]!);
        } else if (directive["distance"].toString().toLowerCase() == "#imageheight#") {
          distance = double.parse(EBDatabase.defineVars["#ImageHeight#"]!);
        } else if (directive["distance"].toString().toLowerCase() == "#imagebottom#") {
          distance = double.parse(EBDatabase.defineVars["#ImageBottom#"]!);
        } else {
          distance = directive["distance"];
        }
        cursor["y"] = cursor["y"]! + distance;
        break;

      case "moveleft":
        if (directive.containsKey("distance")) {
          cursor["x"] = cursor["x"]! - directive["distance"];
        } else {
          cursor["x"] = margins["left"]! + indents["left"]!;
        }
        break;

      case "moveright":
        cursor["x"] = cursor["x"]! + directive["distance"];
        break;

      case "moveabsolute":
        cursor = {"x": directive["across"], "y": directive["down"]};
        break;

      case "startnewline":
        cursor["y"] = cursor["y"]! + directive["spacing"] * lastLineHeight * 1.1;
        break;

      case "savecursor":
        savedCursors[directive["name"]] = Map<String, double>.from(cursor);
        break;

      case "savemaxcursor":
        final String name = directive["name"]!;
        if (!savedCursors.containsKey(name)) {
          savedCursors[name] = {"x": 0.0, "y": 0.0};
        }
        if (cursor["y"]! > savedCursors[name]!["y"]!) {
          savedCursors[name] = Map.from(cursor);
        }
        break;

      case "restorecursor":
        final String? name = directive["name"];
        if (savedCursors.containsKey(name)) {
          cursor = Map<String, double>.from(savedCursors[name]!);
        } else {
          print("*** RestoreCursor error - invalid name = '$name' ***");
        }
        break;

      case "movetopage":
        moveToPage = int.parse(EBDatabase.evaluate(directive["page"])!) - 1;
        canvas = pageCanvas[moveToPage];
        break;

      case "movetonextpage":
        double? within = 0;
        if (directive["within"].toString().toLowerCase() == "#memoheight#") {
          within = double.parse(EBDatabase.defineVars["#MemoHeight#"]!);
        } else if (directive["within"].toString().toLowerCase() == "#memoreportheight#") {
          within = double.parse(EBDatabase.defineVars["#MemoReportHeight#"]!);
        } else {
          within = directive["within"];
        }

        if (within! > 0) {
          EBDatabase.defineVars["#NewPageStarted#"] = "No";

          if (cursor["y"]! > pageSize["height"]! - margins["bottom"]! - within) {
            EBDatabase.defineVars["#NewPageStarted#"] = "Yes";
          }
        } else {
          EBDatabase.defineVars["#NewPageStarted#"] = "Yes";
        }

        if (EBDatabase.defineVars["#NewPageStarted#"] == "Yes") {
          moveToPage += 1;
          canvas = pageCanvas[moveToPage];
        }
        break;

      case "define":
        String? val = "";
        if (directive.containsKey("value")) val += directive["value"];
        if (directive.containsKey("data")) val += EBDatabase.evaluate(directive["data"])!;
        if (directive.containsKey("prefix")) val = EBDatabase.evaluate(directive["prefix"])! + val;
        if (directive.containsKey("suffix")) val += EBDatabase.evaluate(directive["suffix"])!;
        if (directive.containsKey("add")) {
          val = (double.parse(val) + double.parse(EBDatabase.evaluate(directive["add"])!)).toStringAsFixed(directive["decimals"].toInt());
        }
        String? name = "";
        if (directive.containsKey("name")) name = directive["name"];
        val = val.replaceAll("''", "'").replaceAll('""', '"').replaceAll("'", "%qt");
        val = val.replaceAll('"', "%dqt").replaceAll("–", "-").replaceAll("*cr*", "\n");

        if (directive.containsKey("evaluate")) {
          if (directive["evaluate"].isNotEmpty) {
            val = EBDatabase.evaluate(EBDatabase.defineVars[directive["evaluate"]]);
            val = EBDatabase.evaluate(val);
          }
        }

        if (directive.containsKey("pad")) {
          if (val!.length < directive["pad"]) val = "0$val";
          if (val.length < directive["pad"]) val = "0$val";
          if (val.length < directive["pad"]) val = "0$val";
        }

        if (name!.isNotEmpty) {
          EBDatabase.defineVars[name] = val;
        } else {
          print("**** Define error - no name provided $directive ***");
        }

        break;

      case "set":
        for (var key in directive.keys) {
          if (key != "action") setValues[key] = directive[key];
        }
        break;

      case "settracevars":
        EBDatabase.defineVars["#@pageSize#"] = "PageSize: $pageSize";
        EBDatabase.defineVars["#@margins#"] = "Margins: $margins";
        EBDatabase.defineVars["#@indents#"] = "Indents: $indents";
        EBDatabase.defineVars["#@cursor#"] = "Cursor: $cursor";
        EBDatabase.defineVars["#@lastImageLocation#"] = "LastLocn: $lastImageLocation";
        break;

      case "push":
        EBDatabase.stackVals.add(directive["value"]);
        break;

      case "pop":
        EBDatabase.defineVars[directive["name"]] = EBDatabase.stackVals.removeLast();
        break;

      case "delay":
        await Future.delayed(Duration(seconds: directive["seconds"]));
        break;

      case "print":
        debugPrint(EBDatabase.evaluate(directive["data"]));
        break;

      case "expect":
        for (var key in directive.keys) {
          if (key == "action") continue;
          EBAppController.expectValues[key] = directive[key];
        }
        break;

      case "startdiagnostics":
        diagnosticsEnabled = true;
        break;

      case "enddiagnostics":
        diagnosticsEnabled = false;
        break;

      case "loginspection":
        final inspection = EBDatabase.collections["Inspections"]!;

        // Check if previously logged
        if (inspection.selectedRow().containsKey("@InspectionLogged")) {
          if (inspection.selectedRow()["@InspectionLogged"]!.isNotEmpty) break;
        }
        final row = inspection.selectedRow();
        final c = EBDatabase.collections["Settings"]!;
        for (var row2 in c.rows) {
          if (row2["SettingName"] == "InspectionLog") {
            final description = EBDatabase.evaluate(directive["description"]);
            final nRemaining = double.parse(row2["Remaining"]!) - 1;

            var dateTime = "${DateTime.now()}";
            if (dateTime.contains(".")) dateTime = dateTime.substring(0, dateTime.indexOf("."));
            final newLog = "$dateTime $description Remaining = $nRemaining\n${row2["InspectionLog"]}";
            await c.update({"SettingID": row2["SettingID"]!, "InspectionLog": newLog, "Remaining": "$nRemaining"});
            row["@InspectionLogged"] = dateTime;
            await inspection.update(row.cast());
          }
        }
        break;

      case "photodownloadprocedure":
        EBReport.photoDownloadProcedure = directive["directives"];
        EBReport.photoDownloadZipFilename = EBDatabase.evaluate(directive["zipfilename"]);
        EBReport.downloadURLs = {};
        break;

      case "photodownload":
        final nDownload = "${int.parse(EBDatabase.evaluate("#RepeatCount#")!) + 1}";
        final name = EBDatabase.evaluate(directive["filename"]);
        var url = EBDatabase.evaluate(directive["url"])!;
        if (url.startsWith("size:")) {
          final iPt = url.indexOf(";");
          url = url.substring(iPt + 1);
        }
        var filetype = ".jpg";
        if (url.contains(".png")) filetype = ".png";
        EBReport.downloadURLs["$name$filetype"] = () => downloadUrl(url);
        break;

      case "trace":
        if (directive.containsKey("createlog")) {
          String msg = "Generated by createLog directive";
          if (directive.containsKey("message")) msg = directive["message"];
          EBUtil.createLogEntry(msg);
          break;
        }

        if (directive.containsKey("message")) {
          EBUtil.directiveAddBreadcrumb(EBDatabase.evaluate(directive["message"])!);
        }
        if (directive.containsKey("on")) {
          EBReport.traceMode = true;
        }
        if (directive.containsKey("off")) {
          EBReport.traceMode = false;
        }
        break;

      default:
        return false;
    }
    return true;
  }

  Future<bool> processRenderingDirective(EBDirective directive) async {
    String action = directive["action"].toLowerCase();
    if (EBReport.editorTraceMode && action.startsWith("draww") && !directive["action"].startsWith("move")) {
      final firestore = FirebaseFirestore.instance;
      final DocumentReference fsRequest = FirebaseFirestore.instance.collection("requests").doc("EditorTraceRequest");
      await fsRequest.update({"DirectiveNumber": directive["dirnum"]});
      EBReport.currentDirectiveNumber = directive["dirnum"];
      // await Future.delayed(Duration(milliseconds: 200));
    }

    // Convert drawLineLeft | Right | Up | Down | Across to   drawLine from=x1,y1  to=x2,y2
    String? from, to;
    var distance = 0.0;
    if (directive.containsKey("distance")) {
      if (directive["distance"].toString().toLowerCase() == "#memoheight#") {
        distance = double.parse(EBDatabase.defineVars["#MemoHeight#"]!);
      } else if (directive["distance"].toString().toLowerCase() == "#memoreportheight#") {
        distance = double.parse(EBDatabase.defineVars["#MemoReportHeight#"]!);
      } else {
        distance = directive["distance"];
      }
    }

    from = "${cursor["x"]}, ${cursor["y"]}";
    late EBDirective drawLineDirective;
    if (action.startsWith("drawline")) {
      switch (action) {
        case "drawlineright":
          to = "${cursor["x"]! + distance},${cursor["y"]}";
          break;

        case "drawlineleft":
          to = "${cursor["x"]! - distance},${cursor["y"]}";
          break;

        case "drawlineup":
          to = "${cursor["x"]},${cursor["y"]! - distance}";
          break;

        case "drawlinedown":
          to = "${cursor["x"]},${cursor["y"]! + distance}";
          if (keepTogetherTestActive) keepTogetherMaxPosition = max(keepTogetherMaxPosition!, cursor["y"]! + distance);
          break;

        case "drawlineacross":
          from = "${margins["left"]! + indents["left"]!}, ${cursor["y"]}";
          to = "${pageSize["width"]! - margins["right"]! - indents["right"]!},${cursor["y"]}";
          break;

        case "drawline":
          from = directive["from"];
          to = directive["to"];
          break;
      }
      action = "drawline";
      drawLineDirective = Map.from(directive);
      drawLineDirective["action"] = "drawline";
      drawLineDirective["from"] = from;
      drawLineDirective["to"] = to;
    }

    switch (action) {
      case "drawline":
        if (keepTogetherTestActive) break;
        r.directives = [drawLineDirective];
        r.setPoints();
        r.drawPDF();
        cursor = {"x": double.parse(drawLineDirective["to"].split(",")[0]), "y": double.parse(drawLineDirective["to"].split(",")[1])};
        break;

      case "drawimage":
        final imageName = EBDatabase.evaluate(directive["data"]);
        if (speedTrace) print("${DateTime.now()} DrawImage-1 $imageName");
        await drawImage(directive);
        if (speedTrace) print("${DateTime.now()} DrawImage-2 $imageName");
        break;

      case "drawrect":
        if (keepTogetherTestActive) break;
        final directive2 = EBDirective.from(directive);
        if (directive["from"] == "*") {
          directive2["from"] = "${cursor["x"]},${cursor["y"]}";
          final xDistance = double.parse(directive2["to"].split(",")[0]);
          final yDistance = double.parse(directive2["to"].split(",")[1]);
          directive2["to"] = "${cursor["x"]! + xDistance},${cursor["y"]! + yDistance}";
        }
        r.directives = [directive2];
        r.setPoints();
        r.drawPDF();
        break;

      case "drawarrow":
        if (keepTogetherTestActive) break;
        r.directives = [directive];
        r.setPoints();
        r.drawPDF();
        break;

      case "drawbox":
        if (keepTogetherTestActive) break;
        for (String attr in directive.keys) {
          if (directive[attr] is! String) continue;
          directive[attr] = EBDatabase.evaluate(directive[attr]);
        }
        drawBox(directive);
        break;

      case "drawpolygon":
        if (keepTogetherTestActive) break;
        r.directives = [directive];
        r.setPoints();
        r.drawPDF();
        break;

      case "drawcircle":
        if (keepTogetherTestActive) break;
        final drawDirective = EBDirective.from(directive);
        if (drawDirective["center"] == "*") {
          drawDirective["center"] = "${cursor["x"]},${cursor["y"]}";
        }
        if (!keepTogetherTestActive) {
          r.directives = [drawDirective];
          r.setPoints();
          r.drawPDF();
        }
        break;

      case "drawphotolocn":
        if (keepTogetherTestActive) break;
        final drawDirective = EBDirective.from(directive);
        if (directive.containsKey("colorset")) {
          final List<String> colorSet = EBDatabase.evaluate(directive["colorset"])!.split("/");
          if (colorSet.length == 2) {
            drawDirective["fontcolor"] = colorSet[0];
            drawDirective["fillcolor"] = colorSet[1];
          }
        }

        if (drawDirective["location"] == "*") {
          drawDirective["location"] = "${cursor["x"]},${cursor["y"]}";
        }
        if (!keepTogetherTestActive) {
          r.directives = [drawDirective];
          r.setPoints();
          r.drawPDF();
        }
        break;

      case "drawphotolocns":
        if (keepTogetherTestActive) break;
        // Get child rows
        final collection = EBDatabase.collections[directive["collection"]]!;
        String? parentKeyName, parentKeyValue, selectedRowKeySave, fieldName, matchVal;
        final currentInspectionNumber = EBDatabase.collections["Inspections"]!.selectedRow()["InspectionNumber"];
        var photoRows = <Map<String, String>>[];

        if (collection.isChild) {
          parentKeyName = collection.parent!.keyName;
          parentKeyValue = collection.parent!.selectedRowKey;

          for (Map<String, String?> row in collection.rows) {
            if (row["Used"] == "No") continue;
            if (row[parentKeyName] == parentKeyValue) {
              if (directive["currentinspectiononly"]) {
                if (row["InspectionNumber"] == currentInspectionNumber) {
                  photoRows.add(row.cast());
                }
              } else {
                photoRows.add(row.cast());
              }
            }
          }
        } else {
          photoRows = collection.rows.cast();
        }

        // Sort on @Seq
        photoRows = photoRows.sortByProperty("@Seq").cast();
        selectedRowKeySave = collection.selectedRowKey;

        var markupDirectives = <EBDirective>[];

        for (var row in photoRows) {
          if (directive["currentphotoonly"]) {
            if (row["PhotoID"] != collection.selectedRowKey) continue;
          }
          if (directive["filter"].length > 0) {
            final List<String> parts = directive["filter"].split("=");
            if (parts.length == 2) {
              if (row[parts[0]] != parts[1]) continue;
            }
          }
          final dir = EBDirective.from(directive);
          dir["action"] = "drawphotolocn";
          // Get the text (PhotoNumber), location and direction from the Photos row
          var notPositioned = false;
          if (!row.containsKey("PhotoLocation")) {
            row["PhotoLocation"] = "";
            notPositioned = true;
          }
          if (row["PhotoLocation"] == null) notPositioned = true;
          if (row["PhotoLocation"]!.isEmpty) notPositioned = true;
          if (!row.containsKey("PhotoDirection")) {
            row["PhotoDirection"] = "";
            notPositioned = true;
          }

          if (row["PhotoDirection"] == null) notPositioned = true;
          if (row["PhotoDirection"]!.isEmpty) notPositioned = true;
          // If the photo x or y < 26 then it is an unplaced photo.
          if (!notPositioned && row.containsKey("PhotoLocation")) {
            if (row["PhotoLocation"]!.isNotEmpty) {
              if (double.parse(row["PhotoLocation"]!.split(",")[0]) < 26) notPositioned = true;
              if (double.parse(row["PhotoLocation"]!.split(",")[1]) < 15) notPositioned = true;
            }
          }
          if (notPositioned) continue;

          if (dir["colormacro"].isNotEmpty) {
            var colorMacro = "?${row["PhotoType"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            if (EBAuth.templateName!.startsWith("mte") || EBAuth.templateName!.startsWith("nrh") || EBAuth.templateName!.startsWith("bha")) {
              colorMacro = "?${row["@GroupNumber"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            } else if (EBAuth.templateName == "pretium") {
              colorMacro = "?${row["Priority"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            } else if (EBAuth.templateName!.startsWith("pacint")) {
              colorMacro = "?${row["@DisplayInGroupNumber"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            } else if (EBAuth.templateName == "apex") {
              colorMacro = "?${row["PhotoType"]};${EBDatabase.evaluate(directive["colormacro"])!}";
            }
            final colorSet = EBDatabase.evaluate(colorMacro)!;
            if (colorSet.contains("/")) {
              dir["fontcolor"] = colorSet.split("/")[0];
              dir["fillcolor"] = colorSet.split("/")[1];
            }
          }

          dir["text"] = (directive["numberingfield"].length > 0) ? row[dir["numberingfield"]] : row["PhotoNumber"];
          dir["location"] = row["PhotoLocation"];
          dir["direction"] = double.parse(row["PhotoDirection"]!);
          //dir["sourcecollection"] = directive["collection"];
          //dir["id"] = row[EBDatabase.collections[directive["collection"]].keyName];
          markupDirectives.add(dir);
        }

        double? x, y, width, height;
        //if (directive["aligntoimage"]) {
        x = lastImageLocation["x"];
        y = lastImageLocation["y"];
        width = lastImageLocation["width"];
        height = lastImageLocation["height"];

        //} else {
        //  x = cursor["x"];
        //  y = cursor["y"];
        //  width = directive["width"];
        //  height = directive["height"];
        //}
        final adj = Offset(x! * 72.0, y! * 72.0);
        markupDirectives = EBUtil.scaleToMarkup(markupDirectives, width);
        for (var dir in markupDirectives) {
          EBUtil.adjustPoint(dir, "location", adj);
        }

        r.directives = markupDirectives;
        r.setPoints();
        r.drawPDF();
        break;

      case "drawmarkup":
        var markupDirectives = <EBDirective>[];
        final sourceName = "";
        if (directive.containsKey("directives")) {
          markupDirectives = directive["directives"];
        } else if (directive.containsKey("data")) {
          final json = EBDatabase.evaluate(directive["data"])!;
          if (json.startsWith("v02.")) break;
          if (json.isNotEmpty && !json.startsWith("photo.")) markupDirectives = EBUtil.decodeJson(json);
        }

        if (markupDirectives.isNotEmpty) {
          double? x, y, width, height;
          if (directive["aligntoimage"]) {
            x = lastImageLocation["x"];
            y = lastImageLocation["y"];
            width = lastImageLocation["width"];
            height = lastImageLocation["height"];
          } else {
            x = cursor["x"];
            y = cursor["y"];
            width = directive["width"];
            height = directive["height"];
          }
          final adj = Offset(x! * 72.0, y! * 72.0);
          markupDirectives = EBUtil.scaleToMarkup(markupDirectives, width);
          final EBDirective markupDirective = markupDirectives[0];

          for (var dir in markupDirectives) {
            EBUtil.adjustPoint(dir, "from", adj);
            EBUtil.adjustPoint(dir, "to", adj);
            EBUtil.adjustPoint(dir, "center", adj);
            EBUtil.adjustPoint(dir, "location", adj);
            EBUtil.adjustPoint(dir, "points", adj);
          }
          if (!keepTogetherTestActive) {
            r.directives = markupDirectives;
            r.setPoints();
            r.drawPDF();
          }
        }
        break;

      case "drawtext":
        if (directive.containsKey("page")) canvas = pageCanvas[directive["page"]];
        if (directive["underlinewidth"]) {
          final drawLineDirective = <String, dynamic>{};
          drawLineDirective["action"] = "drawline";
          final double x1 = cursor["x"]!;
          final double x2 = cursor["x"]! + directive["width"];
          final double y = cursor["y"]! + .04;
          drawLineDirective["from"] = "$x1,$y";
          drawLineDirective["to"] = "$x2,$y";
          drawLineDirective["linecolor"] = "Black";
          drawLineDirective["linewidth"] = .5;
          r.directives = [drawLineDirective];
          r.setPoints();
          r.drawPDF();
        }
        drawText(directive); // , font
        lastLineHeight = directive["fontsize"] * .02;
        break;

      case "drawtable":
        int? startRowNumber = 0;
        int? maxRowCount = 999;
        if (directive.containsKey("start")) startRowNumber = directive["start"];
        if (directive.containsKey("max")) maxRowCount = directive["max"];
        final double? rowHeight = directive["rowheight"];
        final textDir = <String, dynamic>{
          "at": 0.0,
          "backgroundcolor": "white",
          "align": "Center",
          "fontsize": 14.0,
          "bold": false,
          "fontname": "helvetica",
          "fontcolor": "Black",
          "underline": false,
          "italic": false,
          "opacity": .1,
        };
        final lineDir = <String, dynamic>{"at": 0.0, "from": "", "to": "", "linecolor": "black", "linewidth": directive["linewidth"]};
        String? rowKeys = directive["rowkeys"];

        // Check if there is a memo column, and set memoField if there is
        String? memoField = "";
        double? memoWidth = 0.0;
        String? memoFontName = "Helvetica"; //"Arial";
        double? memoFontSize;
        bool? memoBold = false;
        bool? memoUnderline = false;
        bool? memoItalic = false;
        for (EBDirective col in directive["directives"]) {
          if (col["memo"]) {
            memoField = col["data"];
            memoWidth = col["width"];
            memoFontName = col["fontname"];
            memoFontSize = col["fontsize"];
            memoBold = col["bold"];
            memoUnderline = col["underline"];
            memoItalic = col["italic"];
          }
        }

        final totalHeight = 0.0;
        final rowHeights = <double>[];
        final c = EBDatabase.collections[directive["collection"]];
        final margin = .05;
        double? memoHeight;
        var totalMemoHeight = 0.0;
        if (memoField!.isNotEmpty) {
          var nRows1 = 0;
          for (final row in c!.rows.sortByProperty(directive["sort"])) {
            if (row[c.parent!.keyName] != c.parent!.selectedRow()[c.parent!.keyName]) continue;
            if (row["RepairType"]!.isEmpty) continue;
            if (nRows1 < startRowNumber!) {
              nRows1 += 1;
              continue;
            }
            if (memoField.isNotEmpty) {
              c.selectedRowKey = row[c.keyName];
              final data = EBDatabase.evaluate(memoField);
              memoHeight = memoSize({
                    "width": memoWidth,
                    "bold": memoBold,
                    "underline": memoUnderline,
                    "italic": memoItalic,
                    "data": data,
                    "fontsize": memoFontSize,
                    "fontname": memoFontName,
                  })["height"]! +
                  2 * margin;
              if (memoHeight < rowHeight!) memoHeight = rowHeight;
              rowHeights.add(memoHeight);
              totalMemoHeight += memoHeight;
            } else {
              rowHeights.add(rowHeight!);
            }
            nRows1 += 1;
            if (nRows1 == maxRowCount) break;
          }
        }

        final roofSections = <String, String>{};
        if (rowKeys!.isNotEmpty) {
          // Create mapping from the modified row keys to the original values for the report.
          rowKeys = EBDatabase.evaluate("$rowKeys.replaceSpecialChars");
          final orig = EBDatabase.evaluate(directive["rowkeys"])!.split(",");
          final repl = rowKeys!.split(",");
          for (var i = 0; i < orig.length; i++) {
            roofSections[repl[i]] = orig[i];
          }
        }

        final String? headingFillColor = directive["headingfillcolor"].toLowerCase();

        // Get the table width and set totalRow
        var totalWidth = 0.0;
        var includeTotalRow = false;
        for (EBDirective col in directive["directives"]) {
          totalWidth += col["width"];
          if (col["total"]) includeTotalRow = true;
        }
        // Set number of data rows
        int? nRows = 0;
        if (rowKeys.isEmpty) {
          for (var row in c!.rows) {
            if (row[c.parent!.keyName] != c.parent!.selectedRow()[c.parent!.keyName]) continue;
            if (row["RepairType"]!.isEmpty) continue;
            nRows = nRows! + 1;
          }
          if (startRowNumber! > 0) nRows = nRows! - startRowNumber;
          if (nRows! > maxRowCount!) nRows = maxRowCount;
        } else {
          nRows = EBDatabase.evaluate(rowKeys)!.split(",").length;
        }

        final xLeft = cursor["x"]!;
        final xRight = xLeft + totalWidth;
        final yTop = cursor["y"]!;
        double yBottom;
        if (memoField.isNotEmpty) {
          yBottom = yTop + directive["headinglines"] * rowHeight + totalMemoHeight;
        } else {
          yBottom = yTop + (directive["headinglines"] + nRows) * rowHeight;
        }

        if (keepTogetherTestActive) {
          cursor["y"] = yBottom;
          break;
        }

        // Draw colors
        cursor["x"] = xLeft;
        cursor["y"] = yTop;
        final boxDirective = <String, dynamic>{};

        // Heading
        if (headingFillColor != "white") {
          boxDirective["height"] = directive["headinglines"] * rowHeight;
          boxDirective["width"] = totalWidth;
          boxDirective["fillcolor"] = headingFillColor;
          boxDirective["linecolor"] = headingFillColor;
          boxDirective["linewidth"] = directive["linewidth"];
          drawBox(boxDirective);
        } else {
          // Columns
          boxDirective["height"] = yBottom - yTop;
          boxDirective["linecolor"] = directive["linecolor"];
          boxDirective["linewidth"] = directive["linewidth"];
          cursor["x"] = xLeft;
          cursor["y"] = yTop;
          for (EBDirective col in directive["directives"]) {
            boxDirective["width"] = col["width"];
            boxDirective["fillcolor"] = col["fillcolor"];
            boxDirective["opacity"] = col["opacity"];
            drawBox(boxDirective);
            cursor["x"] = cursor["x"]! + col["width"];
          }
        }

        // Top line
        lineDir["from"] = "$xLeft,$yTop";
        lineDir["to"] = "$xRight,$yTop";
        drawLine(lineDir);

        // Line below heading
        var y = yTop + directive["headinglines"] * rowHeight;
        lineDir["from"] = "$xLeft,$y";
        lineDir["to"] = "$xRight,$y";
        drawLine(lineDir);

        final lineBottom = yBottom + (includeTotalRow ? rowHeight! : 0.0);

        // Left side Line
        lineDir["from"] = "$xLeft,$yTop";
        lineDir["to"] = "$xLeft,$lineBottom";
        drawLine(lineDir);
        // Draw lines on right side of each column
        var x = xLeft;
        for (EBDirective col in directive["directives"]) {
          x += col["width"];
          lineDir["from"] = "$x,$yTop";
          lineDir["to"] = "$x,$lineBottom";
          drawLine(lineDir);
        }

        // Draw lines under each data rows
        y = yTop + directive["headinglines"] * rowHeight;
        var nRow = 0;
        for (var n = 0; n < nRows; n++) {
          if (memoField.isNotEmpty) {
            y += rowHeights[nRow];
          } else {
            y += rowHeight!;
          }

          lineDir["from"] = "$xLeft,$y";
          lineDir["to"] = "$xRight,$y";
          drawLine(lineDir);
          nRow += 1;
        }

        // Draw line under total row
        if (includeTotalRow) {
          lineDir["from"] = "$xLeft,$lineBottom";
          lineDir["to"] = "$xRight,$lineBottom";
          drawLine(lineDir);
        }

        // Draw heading rows
        double? xSave;
        var xColLeft = xLeft;
        cursor["x"] = xLeft + margin;
        cursor["y"] = yTop + .8 * rowHeight!;
        String? hdg, hdg1, hdg2;
        bool sepLine;
        for (EBDirective col in directive["directives"]) {
          hdg = col["heading"];
          hdg2 = "";
          sepLine = false;

          if (hdg!.contains(",")) {
            hdg1 = hdg.split(",")[0];
            hdg2 = hdg.split(",")[1];
          } else if (hdg.contains("/")) {
            hdg1 = hdg.split("/")[0];
            hdg2 = hdg.split("/")[1];
            sepLine = true;
          } else {
            hdg1 = hdg;
            hdg2 = "";
          }

          x += col["width"];
          final adjust = .02; // Adjust to get the 2 heading lines closer together
          textDir["backgroundcolor"] = (headingFillColor == "white") ? col["fillcolor"] : headingFillColor;
          textDir["data"] = hdg1;
          textDir["align"] = "Center";
          textDir["width"] = col["width"] - margin * 2.0;
          textDir["fontsize"] = col["fontsize"];
          xSave = cursor["x"];
          cursor["y"] = cursor["y"]! + adjust;
          if (sepLine) cursor["y"] = cursor["y"]! - .03;
          drawText(textDir);
          cursor["y"] = cursor["y"]! - adjust;
          if (sepLine) cursor["y"] = cursor["y"]! + .03;
          cursor["x"] = xSave!;

          if (hdg2.isNotEmpty) {
            textDir["data"] = hdg2;
            xSave = cursor["x"];
            cursor["y"] = cursor["y"]! + rowHeight;
            cursor["y"] = cursor["y"]! - adjust;
            drawText(textDir);
            cursor["y"] = cursor["y"]! + adjust;
            cursor["x"] = xSave!;
            cursor["y"] = cursor["y"]! - rowHeight;
            if (sepLine) {
              lineDir["from"] = "$xColLeft,${yTop + rowHeight}";
              lineDir["to"] = "${xColLeft + col["width"]},${yTop + rowHeight}";
              drawLine(lineDir);
            }
          }
          cursor["x"] = xSave + col["width"];
          xColLeft += col["width"];
        }
        // Draw data rows
        final formatCurrency = NumberFormat.simpleCurrency(decimalDigits: 0);

        final columnTotals = [];
        cursor["y"] = yTop + (directive["headinglines"] + .8) * rowHeight;
        var nTotalCol = 0;
        String? digits;
        for (var n = 0; n <= directive["directives"].length + 2; n++) {
          columnTotals.add(0.0);
        }

        String fieldName;
        String? data;
        if (rowKeys.isNotEmpty) {
          // The table data is in the form, using keys that have a prefix, such A_RoofType for roof section A.
          // The rowKeys attribute provides a list of row keys, such as inspection.RoofSections
          final row = c!.selectedRow();
          for (var rowKey in rowKeys.split(",")) {
            cursor["x"] = xLeft + margin; // Move to left margin for start of next row
            nTotalCol = 0;
            for (EBDirective col in directive["directives"]) {
              // Draw color
              // canvas.saveContext();
              // canvas.setGraphicState(PdfGraphicState(opacity: .5));
              // double x1, y1, x2, y2;
              // x1 = cursor["x"];
              // y1 = cursor["y"];
              // x2 = x1 + .2;
              // y2 = y1 + .2;
              // canvas.moveTo(x1 * 72, (11.0 - y1) * 72);
              // canvas.lineTo(x2 * 72, (11.0 - y1) * 72);
              // canvas.lineTo(x2 * 72, (11.0 - y2) * 72);
              // canvas.lineTo(x1 * 72, (11.0 - y2) * 72);
              // canvas.lineTo(x1 * 72, (11.0 - y1) * 72);
              // canvas.setFillColor(EBUtil.cvtPDFColor(col["fillcolor"], .1)); //col["opacity"]));
              // canvas.fillPath();
              // canvas.restoreContext();

              textDir["backgroundcolor"] = col["fillcolor"];
              textDir["opacity"] = col["opacity"];
              fieldName = "${rowKey}_${col["data"]}";
              data = "";
              if (col["data"].toLowerCase() == "calc") {
                data = "${tableCalc[roofSections[rowKey]!.trim()]}";
                if (col["currency"]) data = formatCurrency.format(double.parse(data));
              } else if (row.containsKey(fieldName)) {
                data = row[fieldName];
                if (data!.isNotEmpty) {
                  if (col["currency"]) data = formatCurrency.format(double.parse(data));
                } else {
                  data = "\$0";
                }
              } else if (col["data"].toLowerCase() == "rowkey") {
                data = roofSections[rowKey];
              } else {
                data = "\$0";
              }
              textDir["data"] = data;
              textDir["align"] = col["align"];
              textDir["width"] = col["width"] - margin * 2.0;
              textDir["fontsize"] = col["fontsize"];
              xSave = cursor["x"];
              drawText(textDir);
              cursor["x"] = xSave! + col["width"];

              if (col["total"]) {
                digits = textDir["data"].replaceAll("\$", "").replaceAll(",", "");
                if (digits!.isNotEmpty) {
                  columnTotals[nTotalCol] += double.parse(digits);
                }
              }
              nTotalCol += 1;
            }
            cursor["y"] = cursor["y"]! + rowHeight;
          }
        } else {
          var nRow = 0;
          for (final row in c!.rows.sortByProperty(directive["sort"])) {
            if (row[c.parent!.keyName] != c.parent!.selectedRow()[c.parent!.keyName]) continue;
            if (row["RepairType"]!.isEmpty) continue;
            if (nRow < startRowNumber!) {
              nRow += 1;
              continue;
            }
            c.selectedRowKey = row[c.keyName];
            cursor["x"] = xLeft + margin; // Move to left margin for start of next row
            nTotalCol = 0;
            String? data;
            for (EBDirective col in directive["directives"]) {
              textDir["backgroundcolor"] = col["fillcolor"];
              textDir["opacity"] = col["opacity"];
              data = EBDatabase.evaluate(col["data"]);
              textDir["data"] = data;
              textDir["align"] = col["align"];
              textDir["width"] = col["width"] - margin * 2.0;
              textDir["fontsize"] = col["fontsize"];
              xSave = cursor["x"];

              if (col["memo"]) {
                final double? ySave = cursor["y"];
                //cursor["y"] -= rowHeights[nRow];
                cursor["y"] = cursor["y"]! - .12;
                //textDir["height"] = _memoSize({"width": col["width"], "bold": false, "data": data, "fontsize": col["fontsize"]})["height"];
                col["fontname"] = "helvetica";
                col["width"] -= margin * 2.0;
                textDir["height"] = memoSize(col)["height"];
                col["width"] += margin * 2.0;
                textDir["fontname"] = "helvetica";
                textDir["fontcolor"] = "Black";
                textDir["bold"] = false;
                textDir["tabs"] = "";
                await drawMemo(textDir);
                cursor["y"] = ySave!;
              } else {
                drawText(textDir);
              }
              cursor["x"] = xSave! + col["width"];
              if (col["total"]) {
                digits = textDir["data"].replaceAll("\$", "").replaceAll(",", "");
                if (digits!.isNotEmpty) {
                  columnTotals[nTotalCol] += double.parse(digits);
                }
              }
              nTotalCol += 1;
            }
            if (memoField.isNotEmpty) {
              cursor["y"] = cursor["y"]! + rowHeights[nRow - startRowNumber];
            } else {
              cursor["y"] = cursor["y"]! + rowHeight;
            }
            nRow += 1;
            if (nRow == maxRowCount) break;
          }
        }

        // Display totals
        if (includeTotalRow) {
          cursor["x"] = xLeft + margin;
          nTotalCol = 0;
          for (EBDirective col in directive["directives"]) {
            xSave = cursor["x"];
            if (col["total"]) {
              textDir["backgroundcolor"] = "White";
              textDir["data"] = "${columnTotals[nTotalCol]}";
              if (col["currency"]) textDir["data"] = formatCurrency.format(double.parse(textDir["data"]));
              if (col["commas"]) textDir["data"] = formatCurrency.format(double.parse(textDir["data"])).replaceAll("\$", "");
              textDir["align"] = col["align"]; // "Right";
              textDir["width"] = col["width"] - margin * 2.0;
              textDir["fontsize"] = col["fontsize"];
              drawText(textDir);
            }
            cursor["x"] = xSave! + col["width"];
            nTotalCol += 1;
          }
        }
        break;

      case "setmemoheight":
        final double margin = directive["margin"];
        double? memoHeight;
        final double? width = directive["width"] - 2 * margin;
        final dir2 = EBDirective.from(directive);
        if (directive["border"] && directive["height"] == 0) {
          final margin = .07;
          dir2["width"] -= 2 * margin; // Adjust width for border to get correct height calc
          memoHeight = memoSize(dir2)["height"]! + 2 * margin;
        } else {
          bool? useHTML = false;
          if (directive.containsKey("html")) useHTML = directive["html"];
          if (useHTML!) {
            memoHeight = (await memoSizeHTML(dir2))["height"] + 2 * margin;
          } else {
            memoHeight = memoSize(dir2)["height"]! + 2 * margin;
          }
        }
        // #MemoHeight# - The full memo height
        // #MemoReportHeight# - The height of the memo that fits on current page
        if (directive.containsKey("height")) {
          if (memoHeight! < directive["height"]) memoHeight = directive["height"];
        }
        EBDatabase.defineVars["#MemoHeight#"] = memoHeight!.toStringAsPrecision(3);
        final double remainingSpace = pageSize["height"]! - margins["bottom"]! - cursor["y"]! - directive["bottommargin"];
        if (memoHeight > remainingSpace) memoHeight = remainingSpace;
        if (memoHeight < dir2["height"]) memoHeight = dir2["height"];
        EBDatabase.defineVars["#MemoReportHeight#"] = memoHeight!.toStringAsPrecision(3);
        break;

      default:
        return false;
        break;
    }
    return true;
  }

  Future<void> processDirective(directive) async {
    final data = directive['data'] != null ? 'data=${directive['data']}' : '';
    await Sentry.configureScope((scope) {
      scope.setContexts('processing', 'Processing directive ${directive["action"]} $data');
    });

    if (EBReport.traceMode && directive["action"] != "trace") {
      String msg = "${directive["dirnum"]}: ${directive["action"]}";
      if (directive.containsKey("data")) {
        msg += " data=${directive["data"]}";
        final String eval = EBDatabase.evaluate(directive["data"])!;
        if (eval != directive["data"]) msg += " Eval=$eval";
      }

      if (directive.containsKey("name")) msg += " name=${directive["name"]}";
      if (directive.containsKey("value")) msg += " value=${directive["value"]}";
      EBUtil.directiveAddBreadcrumb(msg);
    }
    diagnosticsActiveDirective = directive["action"];
    if (directive["action"].startsWith("db")) {
      EBDatabase.run([directive]);
      return;
    }

    if (directive["action"].startsWith("draww")) {
      if (watchCount > 40) return;
      String data = "";
      if (directive.containsKey("data")) data = directive["data"];

      delayBlocking(Duration(milliseconds: 1000));
      watchCount += 1;
    }

    // Convert #MemoHeight to numeric
    //for (String attrName in directive.keys) {
    //  if (directive[attrName] is String) {
    //    if (directive[attrName].toLowerCase() == "#memoheight#") {
    //      directive[attrName] = double.parse(EBDatabase.defineVars["#MemoHeight#"]);
    //    }
    //  }
    //}
    double atVal;

    if (directive["at"] != null) {
      if (directive["at"].toString().toLowerCase() == "#imageleft#") {
        //String temp = EBDatabase.defineVars[directive["at"]]!;
        //debugPrint("===== $temp");
        //debugPrint("----- ${temp.length}");
        //temp = temp.replaceAll(" ", "");
        //debugPrint("----- ${temp.length}");
        //debugPrint("----- ${isNumeric(temp)}  ${isFloat(temp)}");
        atVal = double.parse(EBDatabase.defineVars[directive["at"]]!);
        //debugPrint("----- Ok");
      } else {
        if ("${directive["at"]}" == "null") {
          debugPrint("====11 ${directive["action"]}  ${directive["data"]}  ${directive["at"].runtimeType}");
          directive["at"] = "0";
        }
        atVal = directive["at"];
      }
      try {
        cursor["x"] = margins["left"]! + indents["left"]! + atVal;
      } catch (e) {
        debugPrint("==== Error: $e\n$directive");
      }
    }

    if (directive.containsKey("linewidth")) canvas.setLineWidth(directive["linewidth"]);

    //PdfColor color = EBUtil.cvtPDFColor(directive["linecolor"], directive["opacity"]);
    final color = EBUtil.cvtPDFColor("Black", 1.0);
    canvas.setStrokeColor(color);
    //debugPrint("xxxxxxx Fix EBReport.1450");

    // If page is before the current page, then only StartNewPage needs to be processed
    if (await processSharedDirective(directive)) return;

    // drawPageMask uses _processDirective(), so it must be in the following switch statement to support the recursive calls.
    final String action = directive["action"].toLowerCase();
    // drawMemo was moved out of _processRenderingDirectives since it needs to call _processDirectives for memo page break drawing pageMask.
    // And _processRenderingDirectives can't call _processDirectives before it is declared.
    if ((action.startsWith("draw") || action == "setmemoheight") && action != "drawpagemask" && action != "drawmemo") {
      if (await processRenderingDirective(directive)) {
        return;
      }
    }

    switch (directive["action"].toLowerCase()) {
      case "crash":
        String msg = directive["message"];
        msg = EBDatabase.evaluate(msg)!;
        debugPrint("*** Crash directive $msg");
        throw StateError(msg); // Crash for Sentry testing.
        break;

      case "drawmemo":
        bulletNumber = 1;
        if (directive["border"]) {
          // If border is required, then the width and height are for the border
          // The and the memo size is reduced by the border width
          final margin = .07;
          directive["linewidth"] = .5;
          final double? heightSave = directive["height"];
          final double? widthSave = directive["width"];
          if (directive["height"] == 0) {
            // Set box height based on the memo height
            directive["width"] -= 2 * margin; // Adjust width for border to get correct height calc
            directive["height"] = memoSize(directive)["height"]! + 2 * margin;
            directive["width"] += 2 * margin;
          }

          final boxDirective = EBDirective.from(directive);
          boxDirective["linecolor"] = "Black";
          boxDirective["fillcolor"] = "white";
          boxDirective["opacity"] = 0.0;
          if (!directive["hidden"]) drawBox(boxDirective);

          // Draw memo within the box
          cursor["x"] = cursor["x"]! + margin;
          cursor["y"] = cursor["y"]! + margin;
          directive["width"] -= 2 * margin;
          directive["height"] -= 2 * margin;
          if (!directive["hidden"]) await drawMemo(directive);
          cursor["x"] = cursor["x"]! - margin;
          cursor["y"] = cursor["y"]! + directive["height"] + margin;
          directive["height"] = heightSave;
          directive["width"] = widthSave;
        } else {
          List<String> paragraphs;
          // Paragraphs are split out for justify align and for end of page check, if the height is not given
          String? text = "";
          if (directive.containsKey("value")) text = directive["value"];
          text = text! + EBDatabase.evaluate(directive["data"])!;

          // Add \n at end if not present
          if (text.isNotEmpty) {
            final lastChar = text.substring(text.length - 1);
            if (lastChar != "\n") text += "\n";
          } else {
            text = "\n";
          }
          if (directive["height"] == 0) {
            paragraphs = text.split("\n");
          } else {
            paragraphs = [text];
          }
          final directive2 = EBDirective.from(directive);
          final double margin = directive2["margin"];
          directive2["width"] -= 2 * margin;
          cursor["x"] = cursor["x"]! + margin;
          if (directive2["height"] > 0) directive2["height"] -= 2 * margin;
          cursor["y"] = cursor["y"]! + margin;
          bool? overflow = false;
          for (var paragraph in paragraphs) {
            if (overflow!) {
              EBDatabase.defineVars["#ReportPageOverflowText#"] = "${EBDatabase.defineVars["#ReportPageOverflowText#"]!}$paragraph\n";
              continue;
            }
            if (paragraph.trim().isEmpty) {
              cursor["y"] = cursor["y"]! + directive["fontsize"] / 72.0;
              continue;
            }
            directive2["data"] = paragraph;

            if (directive["height"] == 0) {
              // If bulletIndent specified and this text starts with 9., then
              //  - Remove the numeric.
              //  - Get size with the remaining width.

              bool heightSet = false;
              if (paragraph.contains(".")) {
                final iPt = paragraph.indexOf(".");
                final prefix = paragraph.substring(0, iPt).trim();
                final bool hasNumericPrefix = iPt < 10 && isNumeric(prefix);
                if (directive.containsKey("bulletindent") && hasNumericPrefix) {
                  final Map<String, dynamic> directive3 = Map.from(directive2);
                  final theRest = paragraph.substring(iPt + 1).trim();
                  directive3["data"] = theRest;
                  directive3["width"] = directive2["width"] - directive["bulletindent"];
                  directive2["height"] = memoSize(directive3)["height"];
                  debugPrint("===== memoSize $theRest \n]n w=${directive3["width"]}  h=${directive2["height"]}");
                  heightSet = true;
                }
              }
              if (!heightSet) {
                directive2["height"] = memoSize(directive2)["height"];
              }
            }

            if (!directive["hidden"]) {
              //Map mSize = _memoSize({"width": directive2["width"], "bold": directive2["bold"], "data": paragraph, "fontsize": directive2["fontsize"]});
              final mSize = memoSize(directive2);

              if (cursor["y"]! > pageSize["height"]! - margins["bottom"]! - mSize["height"]! - directive["overflowbottommargin"]) {
                if (!keepTogetherTestActive) {
                  overflow = directive["overflow"];
                  if (overflow!) {
                    EBDatabase.defineVars["#ReportPageOverflow#"] = "Yes";
                    EBDatabase.defineVars["#ReportPageOverflowText#"] = "";
                  } else {
                    // Preserve left indent
                    final double? xSave = cursor["x"];
                    startNewPage();
                    // Draw page mask
                    for (var directive2 in pageMask) {
                      await processDirective(directive2);
                    }
                    cursor["x"] = xSave!;
                    cursor["y"] = margins["top"]!;
                  }
                }
              }
              await drawMemo(directive2);
            }
            if (directive["tabs"].isNotEmpty) {
              // If tab stops are used, then the vertical spacing can be defined in lineSpacing
              double spacing = directive2["height"];
              if (directive.containsKey("linespacing")) {
                spacing = directive["linespacing"];
              }
              cursor["y"] = cursor["y"]! + spacing;
            } else {
              cursor["y"] = cursor["y"]! + directive2["height"];
            }
          }
        }
        break;

      case "startnewpage":
        double? within = 0;
        var msg = "cursor[y]=${cursor["y"]}, within=${directive["within"]}, minimumPageContent=${directive["minimumpagecontent"]},";
        msg += "#MemoHeight#=${EBDatabase.defineVars["#MemoHeight#"]}}";
        diagnostics("StartNewPage", msg);

        if (directive["within"] is String) {
          within = 0.0;
          if (directive["within"].toLowerCase() == "#memoheight#") {
            within = double.parse(EBDatabase.defineVars["#MemoHeight#"]!);
          } else if (directive["within"].toLowerCase() == "#memoreportheight#") {
            within = double.parse(EBDatabase.defineVars["#MemoReportHeight#"]!);
          } else if (directive["within"].contains("#")) {
            final String? varName = directive["within"];
            if (EBDatabase.defineVars.containsKey(varName)) {
              final varValue = EBDatabase.evaluate(varName)!;
              if (isNumeric(varValue) || isFloat(varValue)) {
                within = double.parse(varValue);
              } else {
                debugPrint("Error: Non-numeric value for $varName = $varValue in StartNewPage within attribute");
              }
            }
          } else {
            debugPrint("Error: Non-numeric value for StartNewPage within attribute");
          }
        } else {
          within = directive["within"];
        }

        if (within! > 0) {
          // If 'within' is specified, then page eject is only done if within the specified distance of end of page
          EBDatabase.defineVars["#NewPageStarted#"] = "No";
          final double remainingSpace = pageSize["height"]! - margins["bottom"]! - cursor["y"]!;
          diagnostics("StartNewPage", "--- within test: remaining=$remainingSpace < within=$within will start new page");
          if (remainingSpace > within) return;

          // If there isn't enough space for the required 'within' distance, then
          // check minimumPageContent (if provided) before starting a new page
          double? minimumPageContent = 0;
          if (directive.containsKey("minimumpagecontent")) {
            minimumPageContent = directive["minimumpagecontent"];
          }
          final double pageContent = cursor["y"]! - margins["top"]!;
          diagnostics("StartNewPage", "--- minimumPageContent test: pageContent=$pageContent > $minimumPageContent will start new page");
          if (pageContent < minimumPageContent!) return;

          // If minimum page content requirement is met, then start new page
          EBDatabase.defineVars["#NewPageStarted#"] = "Yes";
        }
        startNewPage();

        //for (var directive2 in pageMask) { // Null-Safe change
        for (var directive2 in pageMask) {
          await processDirective(directive2);
        }
        cursor["x"] = margins["left"]! + indents["left"]!;
        cursor["y"] = margins["top"]!;
        break;

      //case "definedirectives":
      //  defineDirectives[directive["name"].toLowerCase()] = directive["directives"];
      //  break;

      case "rundirectives":
        if (!defineDirectives.containsKey(directive["name"].toLowerCase())) {
          print("*** Invalid runDirectives name '${directive["name"]}");
          return;
        }

        for (EBDirective directive in defineDirectives[directive["name"].toLowerCase()]) {
          await processDirective(directive);
        }
        break;

      case "definepagemask":
        pageMask = directive["directives"];
        break;

      case "drawpagemask":
        if (pageMask.isEmpty) {
          print("*** Invalid drawPageMask - pageMask not defined");
        } else {
          for (var directive in pageMask) {
            await processDirective(directive);
          }
        }
        break;

      case "if":
        var execute = false;

        if (directive.containsKey("runningtest")) {
          execute = (EBDatabase.defineVars["#RunningTest#"] == (directive["runningtest"] ? "Yes" : "No"));
        } else if (directive.containsKey("empty")) {
          execute = EBDatabase.evaluate(directive["empty"])!.isEmpty;
        } else if (directive.containsKey("notempty")) {
          execute = EBDatabase.evaluate(directive["notempty"])!.isNotEmpty;
        } else if (directive["form"]) {
          execute = false;
        } else if (directive["report"]) {
          execute = true;
        } else if (directive.containsKey("var")) {
          execute = (directive["var"] == EBForm.varValue);
        } else if (directive.containsKey("condition")) {
          final String exp = directive["condition"];
          String operator;
          if (exp.contains("!=")) {
            operator = "!=";
          } else if (exp.contains("=")) {
            operator = "=";
          } else {
            print("*** Invalid condition expression = $exp ***");
            return;
          }

          var val1 = exp.split(operator)[0];
          var val2 = exp.split(operator)[1];
          val1 = EBDatabase.evaluate(val1)!.trim().toLowerCase();
          val2 = EBDatabase.evaluate(val2)!.trim().toLowerCase();
          execute = (operator == "=" && val1 == val2) || (operator == "!=" && val1 != val2);
        } else {
          execute = false;
          if (directive.keys.length == 1) {
            final String? expr1 = directive.keys[0];
            final String? expr2 = directive[expr1];
            execute = (EBDatabase.evaluate(expr1) == EBDatabase.evaluate(expr2));
          } else {
            print("*** EBReport - Invalid if statement = $directive ***");
          }
        }

        EBForm.lastIfResult = execute;
        if (execute) {
          for (EBDirective dir in directive["directives"]) {
            await processDirective(dir);
          }
        }
        break;

      case "else":
        if (!EBForm.lastIfResult) {
          for (EBDirective dir in directive["directives"]) {
            await processDirective(dir);
          }
        }
        break;

      case "setvar":
        if (directive.containsKey("data")) {
          EBForm.varValue = double.parse(EBDatabase.evaluate(directive["data"])!);
        } else if (directive.containsKey("value")) {
          EBForm.varValue = double.parse(directive["value"]);
        } else {
          EBForm.varValue = 1.0;
        }
        break;

      case "incvar":
        EBForm.varValue += 1.0;
        break;

      case "setcondition":
        EBForm.ifCondition = true;
        break;

      case "clearcondition":
        EBForm.ifCondition = false;
        break;

      case "ifcondition":
        break;

      case "keeptogether":
        keepTogetherTestActive = true;
        keepTogetherMaxPosition = cursor["y"];
        final cursorSave = Map.from(cursor);
        for (EBDirective dir in directive["directives"]) {
          await processDirective(dir);
          keepTogetherMaxPosition = max(keepTogetherMaxPosition!, cursor["y"]!);
        }
        keepTogetherTestActive = false;
        cursor = Map.from(cursorSave);

        if (keepTogetherMaxPosition! > (pageSize["height"]! - margins["bottom"]!)) {
          startNewPage();
          for (var dir2 in pageMask) {
            await processDirective(dir2);
          }
          cursor["x"] = margins["left"]! + indents["left"]!;
          cursor["y"] = margins["top"]!;
        }

        for (EBDirective dir in directive["directives"]) {
          await processDirective(dir);
        }
        break;

      case "testfornewpage":
        keepTogetherTestActive = true;
        keepTogetherMaxPosition = cursor["y"];
        final cursorSave = Map.from(cursor);

        for (EBDirective dir in directive["directives"]) {
          await processDirective(dir);
          keepTogetherMaxPosition = max(keepTogetherMaxPosition!, cursor["y"]!);
        }
        keepTogetherTestActive = false;
        cursor = Map.from(cursorSave);

        EBDatabase.defineVars["#NewPageStarted#"] = "No";
        if (keepTogetherMaxPosition! > (pageSize["height"]! - margins["bottom"]!)) {
          EBDatabase.defineVars["#NewPageStarted#"] = "Yes";
        }
        break;

      case "calcheight":
        keepTogetherTestActive = true;
        keepTogetherMaxPosition = cursor["y"];
        final double? startY = cursor["y"];
        final cursorSave = Map.from(cursor);

        for (EBDirective dir in directive["directives"]) {
          await processDirective(dir);
          keepTogetherMaxPosition = max(keepTogetherMaxPosition!, cursor["y"]!);
        }

        EBDatabase.defineVars[directive["name"]] = (cursor["y"]! - startY!).toStringAsFixed(2);
        keepTogetherTestActive = false;
        cursor = Map.from(cursorSave);
        break;

      case "ifempty":
        if (directive["data"].trim().isEmpty) {
          for (EBDirective repeatDir in directive["directives"]) {
            await processDirective(repeatDir);
          }
        }
        break;

      case "ifnotempty":
        if (directive["data"].trim().isNotEmpty) {
          for (EBDirective repeatDir in directive["directives"]) {
            await processDirective(repeatDir);
          }
        }
        break;

      case "repeat":
        var repeatCount = 0;

        String? queryRepeat = "";
        if (directive.containsKey("query")) {
          queryRepeat = directive["query"];
        }

        if (queryRepeat!.isNotEmpty) {
          switch (directive["query"]) {
            case "BillingReport":
              final query = EBQuery("Inspections");
              query.loadAllRowsWithParentFields();
              //query.sortOnText("InspectionNumber", true);
              query.sortOnDate("InspectionDate", true);
              query.sortOnText("InspectionType", true);
              query.sortOnText("ProjectNumber", true);
              query.sortOnText("ClientName", true);
              query.applyFilters();

              final settingBillingMonth = EBDatabase.evaluate("settings.Preferences.ReportBillingMonth");

              for (var row in query.rows) {
                if (row["BillingMonth"] != settingBillingMonth) continue;
                EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
                EBDatabase.defineVars["#RepeatCount1#"] = (repeatCount + 1).toString();
                EBReport.queryRow = row;
                for (EBDirective repeatDir in directive["directives"]) {
                  await processDirective(repeatDir);
                }
                repeatCount += 1;
              }
              break;

            case "InvoiceReport":
              final query = EBQuery("Inspections");
              query.loadAllRowsWithParentFields();
              query.sortOnText("InspectionType", true);
              query.sortOnText("ProjectNumber", true);
              query.sortOnDate("InspectionDate", true);
              query.applyFilters();

              final settingBillingMonth = EBDatabase.evaluate("settings.Preferences.BillingMonth");

              for (var row in query.rows) {
                if (row["BillingMonth"] != settingBillingMonth) continue;
                EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
                EBDatabase.defineVars["#RepeatCount1#"] = (repeatCount + 1).toString();
                EBReport.queryRow = row;
                for (EBDirective repeatDir in directive["directives"]) {
                  await processDirective(repeatDir);
                }
                repeatCount += 1;
              }
              break;

            case "PaymentsReport":
              final query = EBQuery("Inspections");
              query.loadAllRowsWithParentFields();
              query.sortOnDate("InspectionDate", true);
              query.sortOnText("InspectionType", true);
              query.sortOnText("ProjectNumber", true);
              query.sortOnText("ClientName", true);
              query.sortOnText("ReportedBy", true);
              query.applyFilters();

              final settingBillingMonth = EBDatabase.evaluate("settings.Preferences.ReportBillingMonth");

              for (var row in query.rows) {
                if (row["BillingMonth"] != settingBillingMonth) continue;
                EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
                EBDatabase.defineVars["#RepeatCount1#"] = (repeatCount + 1).toString();
                EBReport.queryRow = row;
                for (EBDirective repeatDir in directive["directives"]) {
                  await processDirective(repeatDir);
                }
                repeatCount += 1;
              }
              break;

            default:
              debugPrint("Invalid query name = ${directive["query"]}");
            //await alert(context: alertContext, title: "Invalid query name = ${directive["query"]}", message: "Error");
          }
          break;
        }

        if (directive.containsKey("collection")) {
          final bool? forExpression = directive.containsKey("for");
          final repeatCollection = EBDatabase.collections[directive["collection"]]!;
          final selectedSave = repeatCollection.selectedRowKey;
          EBDirectives? repeatRows = [];

          // If child collection, include only child rows
          if (repeatCollection.isChild) {
            final parentKeyName = repeatCollection.parent!.keyName;
            final parentKeyValue = repeatCollection.parent!.selectedRowKey;

            for (Map<String, dynamic> row in repeatCollection.rows) {
              if (row[parentKeyName] == parentKeyValue) {
                if (forExpression! && row.containsKey("Used")) {
                  if (row["Used"] != "Yes") continue;
                }
                repeatRows.add(row.cast());
              }
            }
          } else {
            repeatRows = repeatCollection.rows;
          }

          // Sort repeat rows if sort field provided
          var sortField = repeatCollection.sequence;
          if (directive["sort"].isNotEmpty) sortField = directive["sort"];
          if (sortField == "AreaCode") {
            String areaName = "";
            String sectionNumber = "";
            for (var repeatRow in repeatRows) {
              areaName = sortAreaCode(repeatRow["AreaName"]);
              sectionNumber = sortAreaCode(repeatRow["SectionNumber"]);
              repeatRow["AreaSortValue"] = "$areaName.$sectionNumber";
            }

            sortField = "AreaSortValue";
          }

          if (sortField!.isNotEmpty) {
            if (directive["sort"].toLowerCase().endsWith("(desc)")) {
              sortField = sortField.substring(0, sortField.length - 6);
              repeatRows = repeatRows.sortByPropertyDesc(sortField);
            } else {
              repeatRows = repeatRows.sortByProperty(sortField);
            }
          }

          repeatCount = 0;
          String? breakOnValue = "";
          String? lastBreakOnValue = "xxxxxx";
          var isBreak = "No";
          EBDatabase.defineVars["#isBreak#"] = "No";
          for (var repeatRow in repeatRows) {
            EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
            EBDatabase.defineVars["#RepeatCount1#"] = (repeatCount + 1).toString();
            if (repeatCount > directive["max"]) break;
            repeatCollection.selectedRowKey = repeatRow[repeatCollection.keyName];
            if (directive.containsKey("breakon")) {
              breakOnValue = EBDatabase.evaluate(directive["breakon"]);
              isBreak = "No";
              if (breakOnValue != lastBreakOnValue) {
                isBreak = "Yes";
                lastBreakOnValue = breakOnValue;
              }
              EBDatabase.defineVars["#isBreak#"] = isBreak;
            }
            for (EBDirective repeatDir in directive["directives"]) {
              await processDirective(repeatDir);
            }
            repeatCount += 1;
          }
          repeatCollection.selectedRowKey = selectedSave;
        } else if (directive.containsKey("stack")) {
          // for (int i=0; i<EBDatabase.stackVals.length; i++) {
          //
          //
          // if (directive["stack"].toLowerCase() == "first") {
          //   for (int repeatCount=1; repeatCount <= directive["count"]; repeatCount++) {
          //     EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
          //     EBAppController.repeatCount = repeatCount;
          //     for (Map repeatDir in directive["directives"]) {
          //       await _processDirective(repeatDir);
          //     }
          //   }
          // } else {
          //
          // }
        } else if (directive.containsKey("count")) {
          // for (int repeatCount = 1; repeatCount <= directive["count"]; repeatCount++) {
          //   EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
          //   for (Map repeatDir in directive["directives"]) {
          //     await _processDirective(repeatDir);
          //   }
          // }

          var repeatDirectives = <EBDirective>[];
          for (var repeatCount = 1; repeatCount <= directive["count"]; repeatCount++) {
            repeatDirectives = [];
            final repeatString = "$repeatCount";
            for (EBDirective dir in directive["directives"]) {
              final dir2 = EBDirective.from(dir);

              for (var key in dir2.keys) {
                if (dir2[key] is String) {
                  dir2[key] = dir2[key].replaceAll("#RepeatCount#", repeatString);
                }
              }
              repeatDirectives.add(dir2);
            }
            for (var repeatDir in repeatDirectives) {
              await processDirective(repeatDir);
            }
          }
        } else if (directive["allpages"]) {
          EBDatabase.defineVars["#NumberOfPages#"] = pageCanvas.length.toString();
          for (var iPage = 0; iPage < pageCanvas.length; iPage++) {
            //if (iPage == 0) continue;
            EBDatabase.defineVars["#PageNumber#"] = (iPage + 1).toString();
            canvas = pageCanvas[iPage];
            for (EBDirective dir in directive["directives"]) {
              await processDirective(dir);
            }
          }
        } else if (directive["groups"]) {
          final photos = EBDatabase.collections["Photos"]!;
          for (var groupNumber in photos.groupNames.keys) {
            EBDatabase.defineVars["#GroupName#"] = photos.groupNames[groupNumber];
            EBDatabase.defineVars["#GroupNumber#"] = "$groupNumber";
            for (EBDirective dir in directive["directives"]) {
              await processDirective(dir);
            }
          }
        } else if (directive["csv"].isNotEmpty) {
          final List<String> csvValues = EBDatabase.evaluate(directive["csv"])!.split(",");
          for (var csvItem in csvValues as Iterable<String>) {
            EBDatabase.defineVars["#csvItem#"] = csvItem.trim();
            for (EBDirective dir in directive["directives"]) {
              await processDirective(dir);
            }
          }
        } else if (directive["memolines"].isNotEmpty) {
          final List<String> memoLines = EBDatabase.evaluate(directive["memolines"])!.split("\n");
          var repeatCount = 0;
          for (var memoLine in memoLines) {
            if (memoLine.trim().isNotEmpty) {
              repeatCount += 1;

              // Deep copy directives and replace #memoLine#
              final directives2 = <EBDirective>[];

              EBDirective dir2;
              for (EBDirective dir in directive["directives"]) {
                EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
                dir2 = Map.from(dir);
                if (dir2.containsKey("data")) {
                  dir2["data"] = dir2["data"].replaceAll("#memoLine#", memoLine);
                  dir2["data"] = dir2["data"].replaceAll("#RepeatCount#", repeatCount.toString());
                }
                if (dir2.containsKey("condition")) {
                  dir2["condition"] = dir2["condition"].replaceAll("#RepeatCount#", repeatCount.toString());
                }
                directives2.add(dir2);
              }
              for (EBDirective dir in directives2) {
                await processDirective(dir);
              }
            }
          }
        } else if (directive["paragraphs"].isNotEmpty) {
          final List<String> memoLines = EBDatabase.evaluate(directive["paragraphs"])!.split("\n");

          if (memoLines[memoLines.length - 1].isNotEmpty) memoLines.add("\n"); // Add a blank line at end to terminate last paragraph
          var repeatCount = 0;
          var started = false;
          var thisParagraph = "";
          for (var memoLine in memoLines) {
            if (memoLine.isEmpty && !started) continue; // Skip initial blank lines.
            if (memoLine.trim().isNotEmpty) {
              started = true;
              thisParagraph += "$memoLine\n";
            } else {
              if (thisParagraph.isNotEmpty) {
                repeatCount += 1;

                // Deep copy directives and replace #paragraph#
                final directives2 = <EBDirective>[];

                EBDirective dir2;
                for (EBDirective dir in directive["directives"]) {
                  EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
                  dir2 = Map.from(dir);
                  if (dir2.containsKey("data")) {
                    dir2["data"] = dir2["data"].replaceAll("#paragraph#", thisParagraph);
                    dir2["data"] = dir2["data"].replaceAll("#RepeatCount#", repeatCount.toString());
                  }
                  if (dir2.containsKey("condition")) {
                    dir2["condition"] = dir2["condition"].replaceAll("#RepeatCount#", repeatCount.toString());
                  }
                  directives2.add(dir2);
                }
                for (EBDirective dir in directives2) {
                  await processDirective(dir);
                }
                thisParagraph = "";
              }
            }
          }
        } else if (directive.containsKey("untilwithin")) {
          double? untilWithin = 0.0;
          if (directive["untilwithin"] is String) {
            if (directive["untilwithin"].toLowerCase() == "#memoheight#") {
              untilWithin = double.parse(EBDatabase.defineVars["#MemoHeight#"]!);
            } else if (directive["untilwithin"].toLowerCase() == "#memoreportheight#") {
              untilWithin = double.parse(EBDatabase.defineVars["#MemoReportHeight#"]!);
            } else if (directive["untilwithin"].contains("#")) {
              final String? varName = directive["untilwithin"];
              if (EBDatabase.defineVars.containsKey(varName)) {
                final varValue = EBDatabase.defineVars[varName]!;
                if (isNumeric(varValue) || isFloat(varValue)) {
                  untilWithin = double.parse(varValue);
                } else {
                  debugPrint("Error: Non-numeric value for $varName = $varValue in Repeat untilWithin attribute");
                }
              }
            } else {
              debugPrint("Error: Non-numeric value for StartNewPage untilWithin attribute");
            }
          } else {
            untilWithin = directive["untilwithin"];
          }

          final double reqdY = pageSize["height"]! - margins["bottom"]! - untilWithin!;

          // Note - If the cursor isn't moved down in the Repeat loop this hangs!!
          var maxRepeats = 0;
          while (cursor["y"]! < reqdY) {
            // Deep copy directives and replace #paragraph#
            final directives2 = <EBDirective>[];

            EBDirective dir2;
            for (EBDirective dir in directive["directives"]) {
              EBDatabase.defineVars["#RepeatCount#"] = repeatCount.toString();
              dir2 = Map.from(dir);
              if (dir2.containsKey("data")) {
                dir2["data"] = dir2["data"].replaceAll("#RepeatCount#", repeatCount.toString());
              }
              directives2.add(dir2);
            }
            for (EBDirective dir in directives2) {
              await processDirective(dir);
            }
            maxRepeats += 1;
            if (maxRepeats == 1000) {
              debugPrint("**** Error: Repeat untilWithin stopped after 1000 loops. Cursor not advancing.");
              break;
            }
          }
        }
        break;

      case "execute":
        for (EBDirective executeDir in EBAppController.compiledTemplate[directive["section"]]!) {
          await processDirective(executeDir);
        }
        break;

      case "skip":
        // Nothing required.
        break;

      case "tablecalc":
        final keysList = EBDatabase.evaluate(directive["keys"])!.split(",");
        var n = 0;
        for (var key in keysList) {
          keysList[n] = keysList[n].trim();
          n += 1;
          tableCalc[key.trim()] = 0.0;
        }
        final c = EBDatabase.collections[directive["collection"]]!;
        final String? fieldName = directive["field"];
        final String? keyName = directive["key"];

        for (var row in c.rows) {
          if (row[c.parent!.keyName] != c.parent!.selectedRow()[c.parent!.keyName]) continue;
          if (row.containsKey(fieldName) && row.containsKey(keyName)) {
            if (keysList.contains(row[keyName])) {
              if (tableCalc.containsKey(row[keyName])) {
                if (row[fieldName] == null || row[fieldName] == "") row[fieldName!] = "0.0";
                tableCalc[row[keyName]!] = tableCalc[row[keyName]]! + double.parse(row[fieldName]!);
              }
            }
          }
        }
        break;

      case "alert":
        final String title = EBDatabase.evaluate(directive["heading"])!;
        final String message = EBDatabase.evaluate(directive["message"])!;
        await alert(context: EBReport.alertContext, title: title, message: message);
        break;

      default:
        print("*** EBReport - Invalid directive $directive ");
        break;
    }
  }

  if (directives.length == 0) {
    directives = EBAppController.compiledTemplate[templateName];
  }

  // AutoExecute
  if (EBAppController.compiledTemplate.containsKey("AutoExecute")) {
    for (EBDirective autoDir in EBAppController.compiledTemplate["AutoExecute"]!) {
      await processDirective(autoDir);
    }
  }

  if (EBAppController.compiledTemplate.containsKey("ReportAutoExecute")) {
    for (EBDirective autoDir in EBAppController.compiledTemplate["ReportAutoExecute"]!) {
      await processDirective(autoDir);
    }
  }

  EBUtil.addBreadcrumb('EBReport: Processing ${directives.length} directives');

  for (EBDirective directive in directives) {
    if (directive["action"] == "exit") break;
    await processDirective(directive);
    //if (EBReport.currentDirectiveNumber >= EBReport.breakAtDirectiveNumber) {
    //  print("===== Break current=${EBReport.currentDirectiveNumber}  break=${EBReport.breakAtDirectiveNumber}");
    // break;
    //}
  }

  if (speedTrace) print("${DateTime.now()} Saving");
  EBUtil.addBreadcrumb('EBReport: Saving PDF $templateName');

  final doc1 = await doc.save();

  //
  if (EBAuth.templateName!.startsWith("cloud9")) {
    // Upload to Storage
    final s = EBStorage();
    final project = EBDatabase.collections["Projects"]!.selectedRow();
    final inspection = EBDatabase.collections["Inspections"]!.selectedRow();
    final reportName = inspection["InspectionID"];
    EBStorage.bucketName = "cloud9_Shared";
    await s.saveToOnlineDatabase(doc1, "_pdf$reportName.pdf");
    EBStorage.bucketName = EBAuth.templateName;

    // Add to or update ReportViewers collection
    String? clientName = "";
    var projectName = "";
    String? inspectionNumber = "";
    var location = "";
    var inspectionType = "";

    switch (EBAuth.templateName) {
      case "cloud9_rca":
        clientName = project["ClientCompany"];
        projectName = "";
        location = "${inspection["PropertyAddress"]}, ${inspection["City"]} ${inspection["Province"]}";
        inspectionType = "RCA";
        break;

      case "cloud9_qa":
        clientName = project["ClientName"];
        projectName = "";
        inspectionNumber = inspection["InspectionNumber"];
        location = "${project["Address"]}, ${project["City"]} ${project["Province"]}";
        inspectionType = "QA";
        break;

      case "cloud9_ir":
        clientName = project["ClientCompany"];
        projectName = "";
        location = "${inspection["PropertyAddress"]}, ${inspection["City"]} ${inspection["Province"]}";
        inspectionType = "IR";
        break;
    }
    String? pdfName = "";
    if (EBDatabase.defineVars.containsKey("#PDFName#")) {
      pdfName = EBDatabase.evaluate(EBDatabase.defineVars["#PDFName#"]);
    }

    final newRow = <String, String?>{
      "ClientName": clientName,
      "ProjectName": projectName,
      "InspectionNumber": inspectionNumber,
      "Location": location,
      "InspectionDate": inspection["InspectionDate"],
      "InspectionType": inspectionType,
      "ReportID": reportName,
      "ClientUsers": "",
      "PDFName": pdfName,
    };

    var found = false;
    var row = <String, String?>{};
    for (row in EBDatabase.collections["ReportViewers"]!.rows) {
      if (row["ReportID"] == reportName) {
        found = true;
        break;
      }
    }
    if (found) {
      newRow["ReportViewerID"] = row["ReportViewerID"];
      await EBDatabase.collections["ReportViewers"]!.update(newRow);
    } else {
      await EBDatabase.collections["ReportViewers"]!.add(newRow);
    }
  }
  EBUtil.addBreadcrumb('EBReport: Completed');
  if (speedTrace) print("${DateTime.now()} Completed $templateName");
  return doc1;
}
