import 'package:flutter/material.dart';
import 'dart:typed_data';

Widget buildPdfEditorFrame(
  String url, {
  required bool isMaster,
  required String viewKey,
  required Future<void> Function(String, Uint8List) onDeliverPdf,
}) => Center(
      child: Text(
        'O editor de PDF abre na versão web.\n$url',
        textAlign: TextAlign.center,
      ),
    );

Future<void> sendPdfToEditor(String viewKey, String fileName, Uint8List bytes) async {}
