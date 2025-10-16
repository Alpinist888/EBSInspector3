import 'dart:async';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../widgets/progress.dart';

typedef GenerateFileData = Future<Uint8List> Function();

Future<bool> downloadAsZip(
  BuildContext context,
  Map<String, GenerateFileData> files, {
  String? zipFilename = 'images.zip',
  String title = 'Downloading photos',
}) async {
  final path = await getSaveLocation(suggestedName: zipFilename);
  if (path == null) {
    // Operation was canceled by the user.
    return false;
  }

  final finish = Completer<void>();
  final value = StreamController<double>();
  final message = StreamController<Widget>();

  unawaited(progress(
    context: context,
    result: finish.future,
    title: Text(title),
    value: value.stream,
    message: message.stream,
  ));

  final archive = ZipEncoder();
  final output = OutputStream();
  archive.startEncode(output, level: Deflate.NO_COMPRESSION);
  value.sink.add(0);
  var count = 0;

  for (final file in files.entries) {
    message.add(Text('Adding ${file.key}'));
    final bytes = await file.value();
    archive.addFile(ArchiveFile(file.key, 0, bytes, ArchiveFile.STORE));
    count++;
    value.sink.add(count / files.length);
  }
  archive.endEncode();

  final textFile = XFile.fromData(
    output.getBytes() as Uint8List,
    mimeType: 'application/zip',
    name: zipFilename,
  );
  await textFile.saveTo(path.path);

  finish.complete();
  return true;
}

Future<Uint8List> downloadUrl(String url) async {
  final response = await http.get(Uri.parse(url));
  return response.bodyBytes;
}
