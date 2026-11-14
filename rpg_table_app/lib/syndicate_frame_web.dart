// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';

const _viewType = 'rpgdaglr-sindicato-iframe';
bool _registered = false;

String? readSavedSyndicateSystemJson() =>
    html.window.localStorage['sindicato_system'];

Widget buildSyndicateFrame(String url) {
  if (!_registered) {
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (viewId) {
      return html.IFrameElement()
        ..src = url
        ..title = 'Sindicato · Criador de sistemas'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%';
    });
    _registered = true;
  }
  return const HtmlElementView(viewType: _viewType);
}
