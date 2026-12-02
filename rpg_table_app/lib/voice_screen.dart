import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const _voiceAccent = Color(0xFF00D2FF);
const _voicePanel = Color(0xFF0F1320);
const _voiceLine = Color(0xFF252B3A);

class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key, required this.apiBase, required this.campaignId, required this.token, required this.displayName});
  final String apiBase, campaignId, token;
  final String displayName;

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoicePeer {
  _VoicePeer({
    required this.id,
    required this.name,
    required this.participantId,
    required this.connection,
    required this.renderer,
    required this.volume,
    required this.outputMuted,
  });

  final String id;
  final String name;
  final String participantId;
  final RTCPeerConnection connection;
  final RTCVideoRenderer renderer;
  final List<RTCIceCandidate> pendingCandidates = [];
  double volume;
  bool muted = false;
  bool outputMuted;
  bool connected = false;
}

class _VoiceScreenState extends State<VoiceScreen> {
  final Map<String, _VoicePeer> _peers = {};
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  MediaStream? _localStream;
  Future<void> _messageQueue = Future<void>.value();
  String? _error;
  String _status = 'Desconectado';
  bool _connecting = false;
  bool _connected = false;
  bool _muted = false;
  bool _manualLeave = false;

  Uri _signalingUri(String ticket) {
    final api = Uri.parse(widget.apiBase);
    return Uri(
      scheme: api.scheme == 'https' ? 'wss' : 'ws',
      host: api.host,
      port: api.hasPort ? api.port : null,
      path: '/ws/voice',
      queryParameters: {'ticket': ticket},
    );
  }

  @override
  void dispose() {
    _manualLeave = true;
    unawaited(_subscription?.cancel() ?? Future<void>.value());
    unawaited(_channel?.sink.close() ?? Future<void>.value());
    unawaited(_disposeMedia());
    super.dispose();
  }

  Future<void> _connect() async {
    if (_connecting || _connected) return;
    setState(() {
      _connecting = true;
      _error = null;
      _status = 'Solicitando acesso ao microfone…';
    });

    try {
      if (kIsWeb && !Uri.base.isScheme('https') && Uri.base.host != 'localhost' && Uri.base.host != '127.0.0.1') {
        throw Exception('O navegador exige HTTPS para liberar o microfone neste endereço.');
      }
      final ticketResponse = await http.post(
        Uri.parse('${widget.apiBase}/campaigns/${widget.campaignId}/voice-ticket'),
        headers: {'Authorization': 'Bearer ${widget.token}'},
      ).timeout(const Duration(seconds: 8));
      final ticketBody = jsonDecode(ticketResponse.body) as Map<String, dynamic>;
      if (ticketResponse.statusCode >= 400) {
        throw Exception(ticketBody['error'] ?? 'Não consegui validar o acesso à sala de voz.');
      }
      final ticket = ticketBody['ticket'] as String;
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });
      final channel = WebSocketChannel.connect(_signalingUri(ticket));
      _channel = channel;
      await channel.ready;
      _subscription = channel.stream.listen(
        (message) {
          _messageQueue = _messageQueue
              .then((_) => _handleMessage(message))
              .catchError((Object error) => _showError(error.toString()));
        },
        onError: (Object error, StackTrace stackTrace) => _handleConnectionLost(error.toString()),
        onDone: () => _handleConnectionLost(),
      );
      _send({
        'type': 'join',
        'roomId': widget.campaignId,
        'name': widget.displayName,
      });
      if (mounted) setState(() => _status = 'Conectando à sala…');
    } catch (error) {
      await _disposeMedia();
      _showError(error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _handleMessage(dynamic raw) async {
    final text = raw is String ? raw : utf8.decode(raw as List<int>);
    final message = jsonDecode(text) as Map<String, dynamic>;
    switch (message['type']) {
      case 'room-joined':
        final participants = message['participants'] as List? ?? const [];
        for (final participant in participants) {
          final item = Map<String, dynamic>.from(participant as Map);
          await _ensurePeer(
            item['id'] as String,
            item['name'] as String? ?? 'Aventureiro',
            participantId: item['participantId'] as String?,
          );
        }
        if (mounted) {
          setState(() {
            _connected = true;
            _status = 'Voz conectada';
          });
        }
        break;
      case 'peer-joined':
        await _ensurePeer(
          message['id'] as String,
          message['name'] as String? ?? 'Aventureiro',
          participantId: message['participantId'] as String?,
          makeOffer: true,
        );
        break;
      case 'offer':
        await _answerOffer(message);
        break;
      case 'answer':
        await _acceptAnswer(message);
        break;
      case 'ice-candidate':
        await _acceptCandidate(message);
        break;
      case 'mute':
        final peer = _peers[message['from'] as String?];
        if (peer != null && mounted) setState(() => peer.muted = message['muted'] == true);
        break;
      case 'peer-left':
        await _removePeer(message['id'] as String? ?? '');
        break;
      case 'error':
        _showError(message['message'] as String? ?? 'Não foi possível entrar na sala.');
        break;
    }
  }

  Future<_VoicePeer> _ensurePeer(
    String id,
    String name, {
    String? participantId,
    bool makeOffer = false,
  }) async {
    final existing = _peers[id];
    if (existing != null) return existing;

    final stableParticipantId = participantId ?? id;
    final preferences = await SharedPreferences.getInstance();
    final preferenceKey = _outputPreferenceKey(stableParticipantId);
    final savedVolume = preferences.getDouble('${preferenceKey}_volume') ?? 1;
    final savedMuted = preferences.getBool('${preferenceKey}_muted') ?? false;

    final connection = await createPeerConnection({
      'sdpSemantics': 'unified-plan',
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
    });
    final renderer = RTCVideoRenderer();
    await renderer.initialize();
    final peer = _VoicePeer(
      id: id,
      name: name,
      participantId: stableParticipantId,
      connection: connection,
      renderer: renderer,
      volume: savedVolume.clamp(0, 1).toDouble(),
      outputMuted: savedMuted,
    );
    _peers[id] = peer;

    connection.onIceCandidate = (candidate) {
      if (candidate.candidate == null) return;
      _send({'type': 'ice-candidate', 'target': id, 'candidate': candidate.toMap()});
    };
    connection.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        renderer.srcObject = event.streams.first;
        unawaited(_applyPeerOutput(peer));
      }
      if (mounted) setState(() => peer.connected = true);
    };
    connection.onConnectionState = (state) {
      final connected = state == RTCPeerConnectionState.RTCPeerConnectionStateConnected;
      if (mounted) {
        setState(() {
          peer.connected = connected;
          if (connected) _status = 'Voz conectada';
        });
      }
    };

    final localStream = _localStream;
    if (localStream != null) {
      for (final track in localStream.getAudioTracks()) {
        await connection.addTrack(track, localStream);
      }
    }

    if (makeOffer) {
      final offer = await connection.createOffer({'offerToReceiveAudio': true, 'offerToReceiveVideo': false});
      await connection.setLocalDescription(offer);
      _send({'type': 'offer', 'target': id, 'offer': offer.toMap()});
    }
    if (mounted) setState(() {});
    return peer;
  }

  Future<void> _answerOffer(Map<String, dynamic> message) async {
    final id = message['from'] as String?;
    if (id == null) return;
    final peer = await _ensurePeer(
      id,
      message['name'] as String? ?? 'Aventureiro',
      participantId: message['participantId'] as String?,
    );
    final offer = Map<String, dynamic>.from(message['offer'] as Map);
    await peer.connection.setRemoteDescription(RTCSessionDescription(offer['sdp'] as String?, offer['type'] as String?));
    await _flushCandidates(peer);
    final answer = await peer.connection.createAnswer();
    await peer.connection.setLocalDescription(answer);
    _send({'type': 'answer', 'target': id, 'answer': answer.toMap()});
  }

  Future<void> _acceptAnswer(Map<String, dynamic> message) async {
    final id = message['from'] as String?;
    final peer = id == null ? null : _peers[id];
    if (peer == null) return;
    final answer = Map<String, dynamic>.from(message['answer'] as Map);
    await peer.connection.setRemoteDescription(RTCSessionDescription(answer['sdp'] as String?, answer['type'] as String?));
    await _flushCandidates(peer);
  }

  Future<void> _acceptCandidate(Map<String, dynamic> message) async {
    final id = message['from'] as String?;
    final peer = id == null ? null : _peers[id];
    final data = message['candidate'];
    if (peer == null || data is! Map) return;
    final candidateData = Map<String, dynamic>.from(data);
    final candidate = RTCIceCandidate(
      candidateData['candidate'] as String?,
      candidateData['sdpMid'] as String?,
      (candidateData['sdpMLineIndex'] as num?)?.toInt(),
    );
    if (await peer.connection.getRemoteDescription() == null) {
      peer.pendingCandidates.add(candidate);
    } else {
      await peer.connection.addCandidate(candidate);
    }
  }

  Future<void> _flushCandidates(_VoicePeer peer) async {
    for (final candidate in peer.pendingCandidates) {
      await peer.connection.addCandidate(candidate);
    }
    peer.pendingCandidates.clear();
  }

  void _send(Map<String, Object?> message) {
    final channel = _channel;
    if (channel == null) return;
    try {
      channel.sink.add(jsonEncode(message));
    } catch (_) {
      _showError('A conexão de sinalização foi encerrada.');
    }
  }

  String _outputPreferenceKey(String participantId) =>
      'homedice_voice_output_${widget.campaignId}_$participantId';

  Future<void> _applyPeerOutput(_VoicePeer peer) async {
    try {
      await peer.renderer.setVolume(peer.outputMuted ? 0 : peer.volume);
    } catch (_) {
      // Some browser/OS audio routes may not support changing volume live.
    }
  }

  Future<void> _setPeerVolume(_VoicePeer peer, double value) async {
    final volume = value.clamp(0, 1).toDouble();
    setState(() {
      peer.volume = volume;
      peer.outputMuted = volume == 0;
    });
    await _applyPeerOutput(peer);
    final preferences = await SharedPreferences.getInstance();
    final key = _outputPreferenceKey(peer.participantId);
    await preferences.setDouble('${key}_volume', volume);
    await preferences.setBool('${key}_muted', peer.outputMuted);
  }

  Future<void> _togglePeerOutputMute(_VoicePeer peer) async {
    setState(() {
      peer.outputMuted = !peer.outputMuted;
      if (!peer.outputMuted && peer.volume == 0) peer.volume = 1;
    });
    await _applyPeerOutput(peer);
    final preferences = await SharedPreferences.getInstance();
    final key = _outputPreferenceKey(peer.participantId);
    await preferences.setDouble('${key}_volume', peer.volume);
    await preferences.setBool('${key}_muted', peer.outputMuted);
  }

  Future<void> _toggleMute() async {
    _muted = !_muted;
    for (final track in _localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !_muted;
    }
    for (final id in _peers.keys) {
      _send({'type': 'mute', 'target': id, 'muted': _muted});
    }
    if (mounted) setState(() {});
  }

  Future<void> _leave() async {
    if (!_connected && !_connecting && _channel == null) return;
    _manualLeave = true;
    _send({'type': 'leave'});
    await _subscription?.cancel();
    _subscription = null;
    await _channel?.sink.close();
    _channel = null;
    await _disposeMedia();
    if (mounted) {
      setState(() {
        _connected = false;
        _connecting = false;
        _muted = false;
        _status = 'Desconectado';
      });
    }
    _manualLeave = false;
  }

  Future<void> _removePeer(String id) async {
    final peer = _peers.remove(id);
    if (peer == null) return;
    peer.renderer.srcObject = null;
    await peer.connection.close();
    await peer.renderer.dispose();
    if (mounted) setState(() => _status = _peers.isEmpty ? 'Aguardando participantes…' : 'Voz conectada');
  }

  Future<void> _disposeMedia() async {
    final peers = _peers.values.toList();
    _peers.clear();
    for (final peer in peers) {
      peer.renderer.srcObject = null;
      await peer.connection.close();
      await peer.renderer.dispose();
    }
    final stream = _localStream;
    _localStream = null;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
    }
  }

  Future<void> _handleConnectionLost([Object? error]) async {
    if (_manualLeave) return;
    _manualLeave = true;
    await _subscription?.cancel();
    _subscription = null;
    _channel = null;
    await _disposeMedia();
    if (mounted) {
      setState(() {
        _connected = false;
        _connecting = false;
        _status = 'Conexão encerrada';
        _error = error == null ? 'A sala de voz foi desconectada.' : 'A conexão de voz foi interrompida.';
      });
    }
    _manualLeave = false;
  }

  void _showError(String text) {
    if (!mounted) return;
    setState(() {
      _error = text;
      _status = 'Erro na chamada';
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 42, height: 42, decoration: BoxDecoration(color: const Color(0xFF101522), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.headset_mic_outlined, color: _voiceAccent)),
            const SizedBox(width: 12),
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Voz da sessão', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              SizedBox(height: 3), Text('Chamada P2P da campanha.', style: TextStyle(fontSize: 11, color: Colors.white54)),
            ])),
            _VoiceStatusBadge(status: _status, connected: _connected),
          ]),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFF20241C), borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0xFF343C2D))),
            child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.info_outline, color: _voiceAccent, size: 17), SizedBox(width: 9),
              Expanded(child: Text('O áudio é enviado diretamente entre os participantes. O navegador pedirá permissão para o microfone. Em redes restritivas pode ser necessário um servidor TURN.', style: TextStyle(fontSize: 10, color: Colors.white60, height: 1.45))),
            ]),
          ),
          if (_error != null) ...[
            const SizedBox(height: 9),
            Container(width: double.infinity, padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: const Color(0xFF492C25), borderRadius: BorderRadius.circular(9)), child: Text(_error!, style: const TextStyle(fontSize: 11))),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(builder: (context, constraints) {
              final compact = constraints.maxWidth < 700;
              final callCard = _callCard();
              final participants = _participantsCard();
              return compact
                  ? Column(children: [callCard, const SizedBox(height: 12), Expanded(child: participants)])
                  : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: 5, child: callCard), const SizedBox(width: 14), Expanded(flex: 4, child: participants)]);
            }),
          ),
          SizedBox(width: 1, height: 1, child: Opacity(opacity: 0, child: Column(children: _peers.values.map((peer) => SizedBox(width: 1, height: 1, child: RTCVideoView(peer.renderer))).toList()))),
        ]),
      );

  Widget _callCard() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: _voicePanel, borderRadius: BorderRadius.circular(15), border: Border.all(color: _voiceLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('SUA CONEXÃO', style: TextStyle(fontSize: 10, letterSpacing: 1.1, color: Colors.white54, fontWeight: FontWeight.bold)),
          const Spacer(),
          Center(child: Container(width: 92, height: 92, decoration: BoxDecoration(color: _connected ? const Color(0xFF101522) : const Color(0xFF0A0D15), shape: BoxShape.circle, border: Border.all(color: _connected ? _voiceAccent : _voiceLine, width: 2)), child: Icon(_connected ? (_muted ? Icons.mic_off_rounded : Icons.mic_rounded) : Icons.headset_mic_outlined, size: 40, color: _connected && !_muted ? _voiceAccent : Colors.white54))),
          const SizedBox(height: 17),
          Center(child: Text(widget.displayName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold))),
          const SizedBox(height: 5),
          Center(child: Text(_status, style: const TextStyle(fontSize: 11, color: Colors.white54))),
          const Spacer(),
          Row(children: [
            Expanded(child: FilledButton.icon(
              onPressed: _connecting ? null : _connected ? _toggleMute : _connect,
              icon: _connecting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(_connected ? (_muted ? Icons.mic_off_rounded : Icons.mic_rounded) : Icons.call_rounded, size: 17),
              label: Text(_connecting ? 'Conectando…' : _connected ? (_muted ? 'Ativar microfone' : 'Silenciar microfone') : 'Entrar na chamada'),
              style: FilledButton.styleFrom(backgroundColor: _connected && !_muted ? const Color(0xFF101522) : _voiceAccent, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13)),
            )),
            if (_connected || _connecting) ...[
              const SizedBox(width: 8),
              IconButton.filledTonal(onPressed: _leave, tooltip: 'Sair da chamada', icon: const Icon(Icons.call_end_rounded), style: IconButton.styleFrom(foregroundColor: const Color(0xFFE58C7E))),
            ],
          ]),
          const SizedBox(height: 9),
          const Center(child: Text('Sala compartilhada · P2P', style: TextStyle(fontSize: 9, color: Colors.white38))),
        ]),
      );

  Widget _participantsCard() => Container(
        decoration: BoxDecoration(
          color: _voicePanel,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: _voiceLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Participantes',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Volume ajustado só neste dispositivo.',
                          style: TextStyle(fontSize: 9, color: Colors.white54),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF252921),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      '${_peers.length + (_connected ? 1 : 0)} NA VOZ',
                      style: const TextStyle(fontSize: 9, color: Colors.white60),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: _voiceLine),
            Expanded(
              child: !_connected
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'Entre na chamada para conversar com o grupo.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        _participantRow(
                          widget.displayName,
                          local: true,
                          muted: _muted,
                          connected: true,
                        ),
                        ..._peers.values.map(
                          (peer) => _participantRow(
                            peer.name,
                            local: false,
                            muted: peer.muted,
                            connected: peer.connected,
                            peer: peer,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      );

  Widget _participantRow(
    String name, {
    required bool local,
    required bool muted,
    required bool connected,
    _VoicePeer? peer,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 7),
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: const Color(0xFF20231E),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: const Color(0xFF303729),
              child: Icon(
                local ? Icons.person_outline : Icons.person,
                size: 17,
                color: _voiceAccent,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    local ? '$name (você)' : name,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    connected
                        ? (muted ? 'Microfone silenciado' : 'Conectado')
                        : 'Conectando…',
                    style: const TextStyle(fontSize: 9, color: Colors.white54),
                  ),
                ],
              ),
            ),
            Icon(
              muted ? Icons.mic_off_outlined : Icons.mic_none_rounded,
              size: 17,
              color: muted ? const Color(0xFFE58C7E) : _voiceAccent,
            ),
          ],
        ),
        if (peer != null) ...[
          const SizedBox(height: 5),
          Row(
            children: [
              IconButton(
                tooltip: peer.outputMuted
                    ? 'Ativar áudio deste participante'
                    : 'Silenciar este participante neste dispositivo',
                visualDensity: VisualDensity.compact,
                onPressed: () => _togglePeerOutputMute(peer),
                icon: Icon(
                  peer.outputMuted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  color: peer.outputMuted ? Colors.white54 : _voiceAccent,
                  size: 18,
                ),
              ),
              Expanded(
                child: Slider(
                  value: peer.outputMuted ? 0 : peer.volume,
                  min: 0,
                  max: 1,
                  divisions: 10,
                  activeColor: _voiceAccent,
                  onChanged: connected
                      ? (value) => _setPeerVolume(peer, value)
                      : null,
                ),
              ),
              SizedBox(
                width: 35,
                child: Text(
                  '${((peer.outputMuted ? 0 : peer.volume) * 100).round()}%',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 9, color: Colors.white60),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _VoiceStatusBadge extends StatelessWidget {
  const _VoiceStatusBadge({required this.status, required this.connected});
  final String status;
  final bool connected;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(color: connected ? const Color(0xFF101522) : const Color(0xFF0F1320), borderRadius: BorderRadius.circular(8), border: Border.all(color: connected ? const Color(0xFF273044) : _voiceLine)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.circle, size: 7, color: connected ? _voiceAccent : Colors.white30), const SizedBox(width: 6), Text(status.toUpperCase(), style: const TextStyle(fontSize: 8, letterSpacing: .6, color: Colors.white70))]),
      );
}
