import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:internet_file/internet_file.dart';
import 'package:pdfx/pdfx.dart';

class PDFViewer extends StatelessWidget {
  const PDFViewer({super.key, this.x, this.y, this.text, this.width, this.height, this.url});
  final double? x;
  final double? y;
  final String? text;
  final double? width;
  final double? height;
  final String? url;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: x! * 72, top: y! * 72),
      child: SizedBox(
        width: width! * 72,
        height: height! * 72,
        child: CupertinoButton(
            padding: EdgeInsets.all(2.0),
            color: CupertinoColors.activeBlue,
            disabledColor: CupertinoColors.inactiveGray,
            pressedOpacity: 0.6,
            borderRadius: const BorderRadius.all(Radius.circular(4.0)),
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => PdfViewerWidget(
                  url: url!,
                ),
              );
            }, minimumSize: Size(60, 60),
            child: Text(text!, style: TextStyle(color: CupertinoColors.white))),
      ),
    );
  }

}

class PdfViewerWidget extends StatefulWidget {
  const PdfViewerWidget({super.key, required this.url});

  final String url;

  @override
  State<PdfViewerWidget> createState() => _PdfViewerWidgetState();
}

class _PdfViewerWidgetState extends State<PdfViewerWidget> {
  late final PdfControllerPinch pdfControllerPinch;

  @override
  void initState() {
    super.initState();
    pdfControllerPinch = PdfControllerPinch(
      document: PdfDocument.openData(InternetFile.get(widget.url)),
    );
  }

  @override
  void dispose() {
    super.dispose();
    pdfControllerPinch.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 50),
        child: Column(
          children: [
            //Buttons on the top bar, close, next and previous pages
            PdfControlButtons(pdfControllerPinch: pdfControllerPinch),
            Expanded(
              child: Container(
                color: Colors.white,
                child: PdfViewPinch(
                  builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
                    options: const DefaultBuilderOptions(),
                    documentLoaderBuilder: (_) => const Center(child: CircularProgressIndicator()),
                    pageLoaderBuilder: (_) => const Center(child: CircularProgressIndicator()),
                    errorBuilder: (_, error) => Center(child: Text(error.toString())),
                  ),
                  controller: pdfControllerPinch,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PdfControlButtons extends StatelessWidget {
  const PdfControlButtons({super.key, required this.pdfControllerPinch});

  final PdfControllerPinch pdfControllerPinch;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_left),
            onPressed: () {
              pdfControllerPinch.previousPage(
                curve: Curves.linear,
                duration: const Duration(milliseconds: 250),
              );
            },
          ),
          PdfPageNumber(
            controller: pdfControllerPinch,
            builder: (_, loadingState, page, pagesCount) => Container(
              alignment: Alignment.center,
              child: Text('$page/${pagesCount ?? 0}'),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_right),
            onPressed: () {
              pdfControllerPinch.nextPage(
                curve: Curves.linear,
                duration: const Duration(milliseconds: 250),
              );
            },
          ),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}
