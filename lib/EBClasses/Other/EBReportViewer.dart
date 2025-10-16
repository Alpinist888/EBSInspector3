// @formatter:off
//  https://achinthaisuru444.medium.com/sending-emails-using-flutter-f588387280db
//  https://www.iditect.com/how-to/58746254.html11

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../Database/EBAuth.dart';
import '../Database/EBDatabase.dart';
import '../Images/EBStorage.dart';

class EBReportViewer extends StatelessWidget {
  EBReportViewer({super.key, this.templateName, this.savedReportName});
  final String? templateName;
  final String? savedReportName;

  PdfPreview? preview;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String>(
        stream: null,
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            final request = snapshot.data;
          }
          final actions = <PdfPreviewAction>[
            PdfPreviewAction(
                icon: Icon(Icons.download_rounded),
                onPressed: (context, build, format) async {
                  String? pdfName = "InspectionReport";
                  if (EBDatabase.collections["ReportViewers"]!.selectedRow().containsKey("PDFName")) {
                    pdfName = EBDatabase.collections["ReportViewers"]!.selectedRow()["PDFName"];
                  }
                  //if (!pdfName.toLowerCase().endsWith(".pdf")) pdfName += ".pdf";
                  final data = await build(format);
                  await Printing.sharePdf(bytes: data, filename: pdfName!);
                }),

            // PdfPreviewAction(icon: Icon(Icons.cloud), onPressed: (context, build, format) async {
            //   final data = await build(format);
            // }),
            //
          ];

          final Widget previewWidget = PdfPreview(
            canChangeOrientation: false,
            canChangePageFormat: false,
            allowSharing: false,
            allowPrinting: false,
            maxPageWidth: 800.0,
            actions: actions,
            build: (format) => reportPreview(format, savedReportName),
          );

          return previewWidget;
        });
  }
}

Future<Uint8List> reportPreview(PdfPageFormat format, savedReportName) async {
  final s = EBStorage();
  EBStorage.bucketName = "cloud9_Shared";
  final repFromStorage = await s.getOnlineDatabase(savedReportName);
  Loader.dismissLoader();
  if (repFromStorage == null) {
    return Uint8List(0);
  }
  EBStorage.bucketName = EBAuth.templateName;
  return repFromStorage;
}

class Loader {
  static BuildContext? _loaderContext;
  static Future<void> showLoader(BuildContext context, {String? message}) {
    _loaderContext = context;
    return showDialog(
      context: context,
      barrierDismissible: false,
      // ignore: deprecated_member_use
      builder: (context) => WillPopScope(
        onWillPop: () async => false,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            if (message != null) ...[
              const SizedBox(
                height: 8,
              ),
              Text(
                message,
                style: Theme.of(context).textTheme.titleLarge!.copyWith(
                      color: Colors.white,
                    ),
              ),
            ]
          ],
        ),
      ),
    );
  }

  static void dismissLoader() {
    if (_loaderContext == null) {
      return;
    }
    Navigator.pop(_loaderContext!);
    _loaderContext = null;
  }
}
