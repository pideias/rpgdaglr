import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'homedice_theme.dart';
import 'syndicate_frame_stub.dart'
    if (dart.library.js_interop) 'syndicate_frame_web.dart'
    as syndicate_frame;

const _accessBackground = Color(0xFF05060B);
const _accessPanel = Color(0xFF0F1320);
const _accessLine = Color(0xFF273044);
const _accessParchment = Color(0xFFF3F6FF);

class CampaignAccess {
  CampaignAccess(Map<String, dynamic> json)
    : token = json['token'] as String,
      campaignId = json['campaignId'] as String,
      campaignName = json['campaignName'] as String,
      inviteCode = json['inviteCode'] as String,
      participantId = json['participantId'] as String,
      displayName = json['displayName'] as String,
      role = json['role'] as String,
      members = (json['members'] as num).toInt(),
      playedSeconds = (json['playedSeconds'] as num?)?.toInt() ?? 0;

  final String token;
  final String campaignId;
  final String campaignName;
  final String inviteCode;
  final String participantId;
  final String displayName;
  final String role;
  final int members;
  final int playedSeconds;

  bool get isMaster => role == 'Mestre';

  Map<String, Object> toJson() => {
    'token': token,
    'campaignId': campaignId,
    'campaignName': campaignName,
    'inviteCode': inviteCode,
    'participantId': participantId,
    'displayName': displayName,
    'role': role,
    'members': members,
    'playedSeconds': playedSeconds,
  };
}

class CampaignAccessScreen extends StatefulWidget {
  const CampaignAccessScreen({
    super.key,
    required this.apiBase,
    required this.initialIsMaster,
    required this.themeId,
    this.accountToken,
    this.initialDisplayName,
    required this.onAccess,
  });

  final String apiBase;
  final bool initialIsMaster;
  final int themeId;
  final String? accountToken;
  final String? initialDisplayName;
  final ValueChanged<CampaignAccess> onAccess;

  @override
  State<CampaignAccessScreen> createState() => _CampaignAccessScreenState();
}

class _CampaignAccessScreenState extends State<CampaignAccessScreen> {
  final _name = TextEditingController();
  final _displayName = TextEditingController();
  final _inviteCode = TextEditingController();
  final _password = TextEditingController();
  bool _isMaster = true;
  bool _creatingCampaign = true;
  bool _busy = false;
  bool _hidePassword = true;
  String _system = 'D&D 5e';
  String? _error;
  CampaignAccess? _savedAccess;
  bool _checkingSavedAccess = true;

  Color get _accessAccent => HomeDiceThemeOption.byId(widget.themeId).primary;

  List<String> _availableSystems() {
    String? customName;
    try {
      final raw = syndicate_frame.readSavedSyndicateSystemJson();
      final decoded = raw == null ? null : jsonDecode(raw);
      if (decoded is Map && decoded['name'] is String) {
        final name = (decoded['name'] as String).trim();
        if (name.isNotEmpty) customName = name;
      }
    } catch (_) {}
    return {'Ordem Paranormal', 'D&D 5e', ?customName}.toList();
  }

  String? _customSystemDefinition() {
    try {
      final raw = syndicate_frame.readSavedSyndicateSystemJson();
      final decoded = raw == null ? null : jsonDecode(raw);
      if (decoded is Map &&
          decoded['name'] == _system &&
          decoded['attributes'] is List) {
        return raw;
      }
    } catch (_) {}
    return null;
  }

  @override
  void initState() {
    super.initState();
    _isMaster = widget.initialIsMaster;
    _displayName.text =
        widget.initialDisplayName ?? (_isMaster ? 'Mestre' : '');
    _loadSavedAccess();
  }

  @override
  void dispose() {
    _name.dispose();
    _displayName.dispose();
    _inviteCode.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadSavedAccess() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString('rpg_campaign_access');
      if (raw == null) return;
      final saved = CampaignAccess(jsonDecode(raw) as Map<String, dynamic>);
      final response = await http
          .get(
            Uri.parse('${widget.apiBase}/campaigns/${saved.campaignId}'),
            headers: {'Authorization': 'Bearer ${saved.token}'},
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        await preferences.remove('rpg_campaign_access');
        return;
      }
      final session = jsonDecode(response.body) as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _savedAccess = CampaignAccess({
            ...saved.toJson(),
            'campaignName': session['name'] ?? saved.campaignName,
            'inviteCode': session['inviteCode'] ?? saved.inviteCode,
            'participantId': session['participantId'] ?? saved.participantId,
            'displayName': session['displayName'] ?? saved.displayName,
            'role': session['role'] ?? saved.role,
            'members': session['members'] ?? saved.members,
          });
        });
      }
    } catch (_) {
      // Se a API estiver offline, o jogador ainda pode entrar pelo código.
    } finally {
      if (mounted) setState(() => _checkingSavedAccess = false);
    }
  }

  void _resumeSavedAccess() {
    final saved = _savedAccess;
    if (saved != null) widget.onAccess(saved);
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _displayName.text.trim();
    if ((!_isMaster || _creatingCampaign) && name.length < 2) {
      setState(() => _error = 'Digite seu nome para entrar na campanha.');
      return;
    }
    if (_isMaster && _password.text.length < 8) {
      setState(
        () => _error = 'A senha do mestre precisa ter pelo menos 8 caracteres.',
      );
      return;
    }
    if (_isMaster && _creatingCampaign && _name.text.trim().length < 2) {
      setState(() => _error = 'Dê um nome para a campanha.');
      return;
    }
    if ((!_isMaster || !_creatingCampaign) &&
        _inviteCode.text.trim().length < 6) {
      setState(() => _error = 'Digite o código de convite da campanha.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final Uri uri;
      final Map<String, String> body;
      if (_isMaster && _creatingCampaign) {
        uri = Uri.parse('${widget.apiBase}/campaigns');
        final systemDefinition = _customSystemDefinition();
        body = {
          'name': _name.text.trim(),
          'masterName': name,
          'password': _password.text,
          'gameSystem': _system,
          if (systemDefinition != null) 'systemDefinition': systemDefinition,
        };
      } else if (_isMaster) {
        uri = Uri.parse('${widget.apiBase}/campaigns/master-login');
        body = {
          'inviteCode': _inviteCode.text.trim(),
          'password': _password.text,
        };
      } else {
        uri = Uri.parse('${widget.apiBase}/campaigns/join');
        body = {'inviteCode': _inviteCode.text.trim(), 'playerName': name};
      }

      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              if (widget.accountToken != null)
                'Authorization': 'Bearer ${widget.accountToken}',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) {
        throw Exception(
          result['error'] ?? 'Não foi possível entrar na campanha.',
        );
      }
      if (!mounted) return;
      final access = CampaignAccess(result);
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        'rpg_campaign_access',
        jsonEncode(access.toJson()),
      );
      if (mounted) widget.onAccess(access);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = HomeDiceThemeOption.byId(widget.themeId);
    return Scaffold(
      backgroundColor: _accessBackground,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(.55, -.8),
            radius: 1.25,
            colors: [
              theme.primary.withValues(alpha: .16),
              _accessBackground,
              const Color(0xFF090B12),
            ],
            stops: const [0, .55, 1],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Voltar',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white70,
                          ),
                        ),
                        const Spacer(),
                        _RunesDecoration(color: theme.primary),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1320),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: theme.primary.withValues(alpha: .5),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: theme.primary.withValues(alpha: .18),
                            blurRadius: 28,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Image.asset(theme.iconAsset),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'ACESSO HOMEDICE',
                      style: TextStyle(
                        color: theme.primary,
                        fontSize: 11,
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Crie ou retome uma campanha.',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        color: Color(0xFFF3F6FF),
                        fontSize: 31,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Mestre: crie uma campanha. Jogador: use o código de convite.',
                      style: TextStyle(color: Color(0xFF9BA5C9), fontSize: 12),
                    ),
                    const SizedBox(height: 25),
                    if (_savedAccess != null) ...[
                      OutlinedButton.icon(
                        onPressed: _resumeSavedAccess,
                        icon: const Icon(Icons.history_rounded),
                        label: Text(
                          'Retomar ${_savedAccess!.campaignName} · ${_savedAccess!.role}',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: _accessLine),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ] else if (_checkingSavedAccess) ...[
                      LinearProgressIndicator(
                        minHeight: 2,
                        color: _accessAccent,
                        backgroundColor: _accessLine,
                      ),
                      const SizedBox(height: 14),
                    ],
                    _rolePicker(),
                    const SizedBox(height: 14),
                    _formCard(),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF492C25),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Color(0xFFFFB4A6),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _submit,
                        icon: _busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                _isMaster
                                    ? Icons.shield_moon_outlined
                                    : Icons.group_add_outlined,
                              ),
                        label: Text(
                          _busy ? 'Preparando a campanha…' : _buttonLabel,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: _accessAccent,
                          foregroundColor: const Color(0xFF061018),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _buttonLabel {
    if (!_isMaster) return 'Entrar como jogador';
    return _creatingCampaign ? 'Criar campanha e entrar' : 'Entrar como mestre';
  }

  Widget _rolePicker() => Row(
    children: [
      Expanded(child: _roleCard(isMaster: true)),
      const SizedBox(width: 10),
      Expanded(child: _roleCard(isMaster: false)),
    ],
  );

  Widget _roleCard({required bool isMaster}) {
    final selected = _isMaster == isMaster;
    return InkWell(
      onTap: () => setState(() {
        if (_isMaster != isMaster) {
          _displayName.text =
              widget.initialDisplayName ?? (isMaster ? 'Mestre' : '');
        }
        _isMaster = isMaster;
        _error = null;
        if (!isMaster) _creatingCampaign = false;
      }),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: selected ? _accessAccent.withValues(alpha: .12) : _accessPanel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? _accessAccent : _accessLine),
        ),
        child: Row(
          children: [
            Icon(
              isMaster ? Icons.shield_outlined : Icons.person_outline,
              color: selected ? _accessAccent : Colors.white60,
              size: 20,
            ),
            const SizedBox(width: 9),
            Text(
              isMaster ? 'Mestre' : 'Jogador',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: selected ? Colors.white : Colors.white60,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formCard() => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: _accessPanel,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: _accessLine),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isMaster) ...[
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: true,
                label: Text('Nova campanha'),
                icon: Icon(Icons.add_rounded),
              ),
              ButtonSegment(
                value: false,
                label: Text('Já tenho campanha'),
                icon: Icon(Icons.key_outlined),
              ),
            ],
            selected: {_creatingCampaign},
            onSelectionChanged: (value) => setState(() {
              _creatingCampaign = value.first;
              _error = null;
            }),
            style: ButtonStyle(
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? const Color(0xFF061018)
                    : Colors.white70,
              ),
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? _accessAccent
                    : _accessPanel,
              ),
            ),
          ),
          const SizedBox(height: 15),
        ],
        if (_isMaster && _creatingCampaign) ...[
          _field(
            _name,
            'Nome da campanha',
            hint: 'Ex.: As ruínas de Eldoria',
            icon: Icons.castle_outlined,
          ),
          const SizedBox(height: 11),
          DropdownButtonFormField<String>(
            initialValue: _system,
            dropdownColor: _accessPanel,
            decoration: _decoration('Sistema', Icons.auto_awesome_outlined),
            items: _availableSystems()
                .map(
                  (system) =>
                      DropdownMenuItem(value: system, child: Text(system)),
                )
                .toList(),
            onChanged: (value) => setState(() => _system = value ?? _system),
          ),
          const SizedBox(height: 11),
        ],
        if (!_isMaster || (_isMaster && !_creatingCampaign)) ...[
          _field(
            _inviteCode,
            'Código da campanha',
            hint: 'Ex.: 8K3PZQ2M',
            icon: Icons.key_outlined,
          ),
          const SizedBox(height: 11),
        ],
        if (!_isMaster || _creatingCampaign) ...[
          _field(
            _displayName,
            _isMaster ? 'Seu nome de mestre' : 'Seu nome de jogador',
            hint: 'Como o grupo vai te identificar',
            icon: Icons.person_outline,
          ),
          const SizedBox(height: 11),
        ],
        if (_isMaster)
          _field(
            _password,
            'Senha do mestre',
            hint: 'Pelo menos 8 caracteres',
            icon: Icons.lock_outline,
            obscure: _hidePassword,
            suffix: IconButton(
              onPressed: () => setState(() => _hidePassword = !_hidePassword),
              icon: Icon(
                _hidePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 18,
              ),
            ),
          ),
      ],
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    required String hint,
    required IconData icon,
    bool obscure = false,
    Widget? suffix,
  }) => TextField(
    controller: controller,
    obscureText: obscure,
    textInputAction: TextInputAction.next,
    style: const TextStyle(color: Colors.white, fontSize: 13),
    decoration: _decoration(
      label,
      icon,
    ).copyWith(hintText: hint, suffixIcon: suffix),
  );

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: Colors.white60, fontSize: 12),
    prefixIcon: Icon(icon, color: _accessAccent, size: 18),
    filled: true,
    fillColor: const Color(0xFF080B12),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: _accessLine),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: _accessLine),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: BorderSide(color: _accessAccent),
    ),
  );
}

class _RunesDecoration extends StatelessWidget {
  const _RunesDecoration({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(Icons.auto_awesome, color: color.withValues(alpha: .65), size: 15),
      const SizedBox(width: 8),
      Icon(
        Icons.circle_outlined,
        color: color.withValues(alpha: .65),
        size: 13,
      ),
      const SizedBox(width: 8),
      Icon(Icons.auto_awesome, color: color.withValues(alpha: .65), size: 15),
    ],
  );
}
