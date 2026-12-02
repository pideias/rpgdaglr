// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:html' as html;
import 'dart:js_util' as js_util;
import 'dart:ui_web' as ui_web;
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

final Set<String> _registeredViewTypes = {};
final Map<String, html.IFrameElement> _editorFrames = {};
final Set<String> _readyViewKeys = {};
final Map<String, Map<String, String>> _pendingPdfs = {};
final Map<String, Future<void> Function(String, Uint8List)> _pdfDeliveryHandlers = {};
bool _messageListenerRegistered = false;

Widget buildPdfEditorFrame(
  String url, {
  required bool isMaster,
  required String viewKey,
  required Future<void> Function(String, Uint8List) onDeliverPdf,
}) {
  _registerReadyListener();
  _pdfDeliveryHandlers[viewKey] = onDeliverPdf;
  final viewType = 'rpg-table-pdf-${isMaster ? 'master' : 'player'}-${viewKey.hashCode.toRadixString(16)}';
  if (_registeredViewTypes.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(
      viewType,
      (_) {
        final frame = _createFrame(url, isMaster: isMaster);
        _editorFrames[viewKey] = frame;
        return frame;
      },
    );
  }
  return HtmlElementView(key: ValueKey(viewType), viewType: viewType);
}

Future<void> sendPdfToEditor(String viewKey, String fileName, Uint8List bytes) async {
  final frame = _editorFrames[viewKey];
  if (frame == null) throw StateError('O editor PDF ainda não terminou de carregar.');
  final payload = <String, String>{
    'type': 'rpg-open-pdf',
    'fileName': fileName,
    'base64': base64Encode(bytes),
  };
  if (!_readyViewKeys.contains(viewKey)) {
    _pendingPdfs[viewKey] = payload;
    return;
  }
  _postPdf(frame, payload);
}

void _registerReadyListener() {
  if (_messageListenerRegistered) return;
  _messageListenerRegistered = true;
  html.window.onMessage.listen((event) {
    final trustedOrigin = _editorFrames.values.any(
      (frame) =>
          _frameMatchesMessage(frame, event) &&
          _frameOrigin(frame) == event.origin,
    );
    if (!trustedOrigin) return;
    final data = js_util.dartify(event.data);
    if (data is! Map) return;
    if (data['type'] == 'rpg-deliver-pdf') {
      _handleDelivery(event, data);
      return;
    }
    if (data['type'] != 'rpg-pdf-editor-ready') return;
    for (final entry in _editorFrames.entries) {
      if (!_frameMatchesMessage(entry.value, event)) continue;
      _readyViewKeys.add(entry.key);
      final pending = _pendingPdfs.remove(entry.key);
      if (pending != null) _postPdf(entry.value, pending);
      break;
    }
  });
}

// dart:html cria wrappers Dart distintos para a mesma janela do iframe, então
// `frame.contentWindow == event.source` nunca é verdadeiro. Comparamos então
// as janelas originais do JavaScript por identidade.
bool _frameMatchesMessage(html.IFrameElement frame, html.MessageEvent event) {
  final contentWindow = js_util.getProperty(frame, 'contentWindow');
  final source = js_util.getProperty(event, 'source');
  return identical(contentWindow, source);
}

Future<void> _handleDelivery(html.MessageEvent event, Map payload) async {
  String? viewKey;
  html.IFrameElement? frame;
  for (final entry in _editorFrames.entries) {
    if (!_frameMatchesMessage(entry.value, event)) continue;
    viewKey = entry.key;
    frame = entry.value;
    break;
  }
  if (viewKey == null || frame == null) return;
  if (_frameOrigin(frame) != event.origin) return;

  var success = false;
  var errorMessage = 'Não foi possível entregar o PDF.';
  try {
    final fileName = payload['fileName'];
    final encoded = payload['base64'];
    if (fileName is! String || !fileName.toLowerCase().endsWith('.pdf') || encoded is! String || encoded.length > 36_000_000) {
      throw StateError('O arquivo enviado é inválido ou excede o limite de 25 MB.');
    }
    final bytes = Uint8List.fromList(base64Decode(encoded));
    if (bytes.length > 25 * 1024 * 1024) throw StateError('O PDF pode ter até 25 MB.');
    final handler = _pdfDeliveryHandlers[viewKey];
    if (handler == null) throw StateError('A tela da campanha não está pronta para receber o documento.');
    await handler(fileName, bytes);
    success = true;
  } catch (error) {
    errorMessage = error.toString().replaceFirst('Bad state: ', '');
  }

  frame.contentWindow?.postMessage(
    <String, Object>{
      'type': 'rpg-pdf-delivery-result',
      'success': success,
      'error': errorMessage,
    },
    _frameOrigin(frame),
  );
}

void _postPdf(html.IFrameElement frame, Map<String, String> payload) {
  frame.contentWindow?.postMessage(payload, _frameOrigin(frame));
}

String _frameOrigin(html.IFrameElement frame) {
  final src = frame.src;
  if (src == null || src.isEmpty) return '';
  return Uri.parse(src).origin;
}

html.IFrameElement _createFrame(String url, {required bool isMaster}) =>
    html.IFrameElement()
      ..src = url
      ..title = isMaster ? 'Documentos do mestre' : 'Documentos do jogador'
      ..allow = 'clipboard-read; clipboard-write'
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%';
