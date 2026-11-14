import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

String? readSavedSyndicateSystemJson() => null;

Widget buildSyndicateFrame(String url) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.open_in_browser, size: 38, color: Colors.white54),
          const SizedBox(height: 10),
          const Text('O criador integrado está disponível na versão Web.'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => launchUrl(Uri.parse(url)),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Abrir no navegador'),
          ),
        ],
      ),
    );
