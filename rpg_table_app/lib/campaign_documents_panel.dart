import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'campaign_access_screen.dart';

const _documentAccent = Color(0xFFC8F169);
const _documentPanel = Color(0xFF191C18);
const _documentLine = Color(0xFF343A2D);

class CampaignDocumentsPanel extends StatefulWidget {
  const CampaignDocumentsPanel({
    super.key,
    required this.apiBase,
    required this.access,
    required this.onOpenPdf,
  });

  final String apiBase;
  final CampaignAccess access;
  final Future<void> Function(String fileName, Uint8List bytes) onOpenPdf;

  @override
  State<CampaignDocumentsPanel> createState() => CampaignDocumentsPanelState();
}

class CampaignDocumentsPanelState extends State<CampaignDocumentsPanel> {
  List<Map<String, dynamic>> _documents = [];
  List<Map<String, dynamic>> _players = [];
  String _recipient = 'master';
  bool _loading = true;
  bool _uploading = false;
  String? _error;

  String get _route =>
      '${widget.apiBase}/campaigns/${widget.access.campaignId}/documents';
  Map<String, String> get _headers => {
    'Authorization': 'Bearer ${widget.access.token}',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final requests = <Future<http.Response>>[
        http.get(Uri.parse(_route), headers: _headers),
      ];
      if (widget.access.isMaster) {
        requests.add(
          http.get(
            Uri.parse(
              '${widget.apiBase}/campaigns/${widget.access.campaignId}/participants',
            ),
            headers: _headers,
          ),
        );
      }
      final responses = await Future.wait(requests);
      final docs = jsonDecode(responses.first.body) as List;
      final players = widget.access.isMaster
          ? (jsonDecode(responses[1].body) as List)
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .where((item) => item['role'] == 'Jogador')
                .toList()
          : <Map<String, dynamic>>[];
      if (responses.any((response) => response.statusCode >= 400)) {
        throw Exception('Não consegui carregar os documentos desta campanha.');
      }
      if (!mounted) return;
      setState(() {
        _documents = docs
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _players = players;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _upload() async {
    if (_uploading) return;
    try {
      final selection = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (selection == null) return;
      final file = selection;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 25 * 1024 * 1024) {
        throw Exception('Escolha um PDF de até 25 MB.');
      }
      setState(() {
        _uploading = true;
        _error = null;
      });
      final request = http.MultipartRequest('POST', Uri.parse(_route))
        ..headers.addAll(_headers)
        ..fields['title'] = file.name.replaceAll(
          RegExp(r'\.pdf$', caseSensitive: false),
          '',
        )
        ..fields['assignedTo'] = _recipient
        ..files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: file.name),
        );
      final response = await http.Response.fromStream(await request.send());
      final body = jsonDecode(response.body);
      if (response.statusCode >= 400) {
        throw Exception(
          body is Map
              ? body['error'] ?? 'O envio do arquivo falhou.'
              : 'O envio do arquivo falhou.',
        );
      }
      await _load();
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_recipient == 'master'
                ? 'Rascunho privado salvo. Os jogadores não podem vê-lo.'
                : 'PDF entregue na campanha.'),
          ),
        );
    } catch (error) {
      if (mounted)
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> deliverEditedPdf(String fileName, Uint8List bytes) async {
    if (!widget.access.isMaster) throw StateError('Apenas o mestre pode entregar documentos.');
    if (bytes.isEmpty || bytes.length > 25 * 1024 * 1024) {
      throw StateError('O PDF final precisa ter até 25 MB.');
    }
    if (_uploading) throw StateError('Já existe um envio em andamento.');

    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final request = http.MultipartRequest('POST', Uri.parse(_route))
        ..headers.addAll(_headers)
        ..fields['title'] = fileName.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')
        ..fields['assignedTo'] = _recipient
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));
      final response = await http.Response.fromStream(await request.send());
      dynamic body;
      try {
        body = jsonDecode(response.body);
      } catch (_) {
        body = null;
      }
      if (response.statusCode >= 400) {
        throw StateError(body is Map ? body['error'] ?? 'A entrega do PDF falhou.' : 'A entrega do PDF falhou.');
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_recipient == 'master'
              ? 'Versão salva como rascunho privado do mestre.'
              : '“${fileName.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '')}” enviada ao jogador.')),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('Bad state: ', ''));
      rethrow;
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _download(Map<String, dynamic> document) async {
    try {
      final id = document['id'] as String;
      final response = await http.get(
        Uri.parse('$_route/$id/file'),
        headers: _headers,
      );
      if (response.statusCode >= 400)
        throw Exception('Não foi possível baixar este PDF.');
      await FilePicker.saveFile(
        fileName: document['fileName'] as String? ?? '${document['title']}.pdf',
        bytes: response.bodyBytes,
        mimeType: 'application/pdf',
      );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
    }
  }

  Future<void> _openInEditor(Map<String, dynamic> document) async {
    try {
      final response = await http.get(
        Uri.parse('$_route/${document['id']}/file'),
        headers: _headers,
      );
      if (response.statusCode >= 400)
        throw Exception('Não foi possível abrir este PDF.');
      if (widget.access.isMaster && document['assignedTo'] is String && mounted) {
        setState(() => _recipient = document['assignedTo'] as String);
      }
      await widget.onOpenPdf(
        document['fileName'] as String? ?? '${document['title']}.pdf',
        response.bodyBytes,
      );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
    }
  }

  Future<void> _delete(Map<String, dynamic> document) async {
    try {
      final response = await http.delete(
        Uri.parse('$_route/${document['id']}'),
        headers: _headers,
      );
      if (response.statusCode >= 400)
        throw Exception('Não foi possível remover o PDF.');
      await _load();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
    decoration: BoxDecoration(
      color: _documentPanel,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _documentLine),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.folder_special_outlined,
              color: _documentAccent,
              size: 17,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.access.isMaster
                    ? 'ARQUIVOS DA CAMPANHA · MESTRE'
                    : 'DOCUMENTOS ENTREGUES A VOCÊ',
                style: const TextStyle(
                  fontSize: 10,
                  letterSpacing: .9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (widget.access.isMaster) ...[
              SizedBox(
                width: 190,
                child: DropdownButton<String>(
                  isExpanded: true,
                  value:
                      _players.any((player) => player['id'] == _recipient) ||
                          _recipient == 'all' ||
                          _recipient == 'master'
                      ? _recipient
                      : 'all',
                  dropdownColor: _documentPanel,
                  hint: const Text('Destinatário'),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('Todos os jogadores'),
                    ),
                    const DropdownMenuItem(
                      value: 'master',
                      child: Text('Rascunho privado do mestre'),
                    ),
                    ..._players.map(
                      (player) => DropdownMenuItem(
                        value: player['id'] as String,
                        child: Text(
                          player['displayName'] as String,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: _uploading
                      ? null
                      : (value) => setState(() => _recipient = value ?? 'master'),
                ),
              ),
              const SizedBox(width: 7),
              OutlinedButton.icon(
                onPressed: _uploading ? null : _upload,
                icon: _uploading
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.upload_file_outlined, size: 15),
                label: Text(_uploading ? 'Enviando…' : _recipient == 'master' ? 'Guardar rascunho' : 'Entregar PDF'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _documentAccent,
                  side: const BorderSide(color: _documentLine),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  textStyle: const TextStyle(fontSize: 10),
                ),
              ),
            ],
            IconButton(
              tooltip: 'Atualizar documentos',
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 17, color: Colors.white60),
            ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              _error!,
              style: const TextStyle(color: Color(0xFFFFB4A6), fontSize: 10),
            ),
          ),
        const SizedBox(height: 7),
        SizedBox(
          height: 68,
          child: _loading
              ? const Center(
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    color: _documentAccent,
                  ),
                )
              : _documents.isEmpty
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.access.isMaster
                        ? 'Nenhum PDF na biblioteca. Envie um arquivo para guardar como rascunho ou compartilhar.'
                        : 'Nenhum documento foi entregue a você ainda.',
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _documents.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final document = _documents[index];
                    return Container(
                      width: 245,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF11130F),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: _documentLine),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.picture_as_pdf_outlined,
                            color: Color(0xFFE58C7E),
                            size: 21,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  document['title'] as String? ??
                                      'Documento PDF',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  widget.access.isMaster
                                      ? 'Para: ${document['assignedToName'] ?? 'Jogadores'}'
                                      : 'Arquivo da campanha',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: Colors.white38,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Abrir no editor PDF',
                            onPressed: () => _openInEditor(document),
                            icon: const Icon(
                              Icons.edit_document,
                              size: 17,
                              color: _documentAccent,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Baixar PDF',
                            onPressed: () => _download(document),
                            icon: const Icon(
                              Icons.download_outlined,
                              size: 17,
                              color: Colors.white70,
                            ),
                          ),
                          if (widget.access.isMaster)
                            IconButton(
                              tooltip: 'Apagar',
                              onPressed: () => _delete(document),
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 16,
                                color: Color(0xFFE58C7E),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    ),
  );
}
