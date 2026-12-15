import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'campaign_access_screen.dart';
import 'homedice_theme.dart';

class _HomeDiceAccount {
  const _HomeDiceAccount({
    required this.token,
    required this.accountId,
    required this.email,
    required this.displayName,
    this.avatarBase64,
  });

  factory _HomeDiceAccount.fromJson(Map<String, dynamic> json) =>
      _HomeDiceAccount(
        token: json['token'] as String,
        accountId: json['accountId'] as String,
        email: json['email'] as String,
        displayName: json['displayName'] as String,
        avatarBase64: json['avatarBase64'] as String?,
      );

  final String token;
  final String accountId;
  final String email;
  final String displayName;
  final String? avatarBase64;

  Map<String, String> toJson() => {
    'token': token,
    'accountId': accountId,
    'email': email,
    'displayName': displayName,
  };
}

class HomeDiceAccountScreen extends StatefulWidget {
  const HomeDiceAccountScreen({
    super.key,
    required this.apiBase,
    required this.themeId,
    required this.onAccess,
    this.initialIsMaster,
    this.onAuthenticated,
    this.onEditCharacter,
  });

  final String apiBase;
  final int themeId;
  final ValueChanged<CampaignAccess> onAccess;
  final bool? initialIsMaster;
  final Future<void> Function(String token)? onAuthenticated;
  final Future<void> Function(Map<String, dynamic> character)? onEditCharacter;

  @override
  State<HomeDiceAccountScreen> createState() => _HomeDiceAccountScreenState();
}

class _HomeDiceAccountScreenState extends State<HomeDiceAccountScreen> {
  static const _accountKey = 'homedice_account_access';

  final _email = TextEditingController();
  final _displayName = TextEditingController();
  final _password = TextEditingController();

  _HomeDiceAccount? _account;
  List<CampaignAccess> _campaigns = [];
  List<Map<String, dynamic>> _characters = [];
  bool _register = false;
  bool _busy = false;
  bool _loading = true;
  bool _loadingCampaigns = false;
  bool _loadingPlaytime = false;
  String? _error;
  Timer? _campaignPlaytimeRefresh;

  Uri get _accountsUri => Uri.parse('${widget.apiBase}/accounts');

  Map<String, dynamic> _decodeObject(String body) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const FormatException(
        'A API não retornou JSON. Confira se API_BASE_URL aponta para o serviço ativo.',
      );
    }
    if (decoded is! Map) {
      throw const FormatException(
        'A API retornou uma resposta inesperada. Confira API_BASE_URL.',
      );
    }
    return Map<String, dynamic>.from(decoded);
  }

  String _accountError(Object error) {
    if (error is http.ClientException) {
      return 'Não foi possível conectar à API HomeDice em ${_accountsUri.origin}. Confira se o serviço está ativo e se API_BASE_URL está correto.';
    }
    if (error is TimeoutException) {
      return 'A API HomeDice demorou para responder. Tente novamente em alguns instantes.';
    }
    if (error is FormatException) return error.message.toString();
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  void initState() {
    super.initState();
    _restoreAccount();
    _campaignPlaytimeRefresh = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted &&
          _account != null &&
          !_loadingCampaigns &&
          !_loadingPlaytime) {
        unawaited(_refreshCampaignPlaytime());
      }
    });
  }

  void _openAccess(CampaignAccess access) => widget.onAccess(access);

  @override
  void dispose() {
    _campaignPlaytimeRefresh?.cancel();
    _email.dispose();
    _displayName.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _restoreAccount() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_accountKey);
      if (raw == null) return;
      final saved = _HomeDiceAccount.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      final response = await http.get(
        _accountsUri.resolve('/api/accounts/me'),
        headers: {'Authorization': 'Bearer ${saved.token}'},
      );
      if (response.statusCode != 200) {
        await preferences.remove(_accountKey);
        return;
      }
      final current = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _account = _HomeDiceAccount(
          token: saved.token,
          accountId: current['accountId'] as String,
          email: current['email'] as String,
          displayName: current['displayName'] as String,
          avatarBase64: current['avatarBase64'] as String?,
        );
      });
      if (widget.onAuthenticated != null) {
        await widget.onAuthenticated!(saved.token);
        return;
      }
      await _loadAccountDashboard(saved.token);
    } catch (_) {
      // Start on the sign-in form if this browser has no valid account session.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _authenticate() async {
    if (_busy) return;
    final email = _email.text.trim();
    final password = _password.text;
    final displayName = _displayName.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Digite um e-mail válido.');
      return;
    }
    if (_register && displayName.length < 2) {
      setState(() => _error = 'Digite seu nome para criar a conta.');
      return;
    }
    if (password.length < 8) {
      setState(() => _error = 'A senha precisa ter pelo menos 8 caracteres.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await http
          .post(
            _accountsUri.resolve(
              _register ? '/api/accounts/register' : '/api/accounts/login',
            ),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'password': password,
              if (_register) 'displayName': displayName,
            }),
          )
          .timeout(const Duration(seconds: 20));
      final body = _decodeObject(response.body);
      if (response.statusCode >= 400) {
        throw Exception(body['error'] ?? 'Não foi possível acessar a conta.');
      }
      final account = _HomeDiceAccount.fromJson(body);
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_accountKey, jsonEncode(account.toJson()));
      if (!mounted) return;
      setState(() => _account = account);
      if (widget.onAuthenticated != null) {
        await widget.onAuthenticated!(account.token);
        return;
      }
      await _loadAccountDashboard(account.token);
    } catch (error) {
      if (mounted) {
        setState(() => _error = _accountError(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadCampaigns() async {
    final account = _account;
    if (account == null) return;
    setState(() {
      _loadingCampaigns = true;
      _error = null;
    });
    try {
      final response = await http
          .get(
            _accountsUri.resolve('/api/accounts/campaigns'),
            headers: {'Authorization': 'Bearer ${account.token}'},
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode >= 400) {
        final body = _decodeObject(response.body);
        throw Exception(
          body['error'] ?? 'Não foi possível carregar as campanhas.',
        );
      }
      final body = jsonDecode(response.body) as List;
      if (!mounted) return;
      setState(() {
        _campaigns = body
            .whereType<Map>()
            .map((item) => CampaignAccess(Map<String, dynamic>.from(item)))
            .toList();
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = _accountError(error));
      }
    } finally {
      if (mounted) setState(() => _loadingCampaigns = false);
    }
  }

  Future<void> _loadDashboardData() async {
    await Future.wait([_loadCampaigns(), _loadCharacters()]);
  }

  Future<void> _refreshCampaignPlaytime() async {
    final account = _account;
    if (account == null || _loadingPlaytime) return;
    setState(() => _loadingPlaytime = true);
    try {
      final response = await http
          .get(
            _accountsUri.resolve('/api/accounts/playtime'),
            headers: {'Authorization': 'Bearer ${account.token}'},
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode >= 400) return;
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return;
      final playedSecondsByCampaign = <String, int>{
        for (final item in decoded.whereType<Map>())
          if (item['campaignId'] is String)
            item['campaignId'] as String:
                (item['playedSeconds'] as num?)?.toInt() ?? 0,
      };
      if (!mounted) return;
      setState(() {
        _campaigns = _campaigns.map((campaign) {
          final updated = campaign.toJson();
          updated['playedSeconds'] =
              playedSecondsByCampaign[campaign.campaignId] ??
              campaign.playedSeconds;
          return CampaignAccess(updated);
        }).toList();
      });
    } catch (_) {
      // Playtime refresh is best-effort; the dashboard remains usable offline.
    } finally {
      if (mounted) setState(() => _loadingPlaytime = false);
    }
  }

  Future<void> _loadAccountDashboard(String token) async {
    Object? migrationError;
    try {
      await _migrateLocalCharacters(token);
    } catch (error) {
      migrationError = error;
    }
    await _loadDashboardData();
    if (migrationError != null && mounted) {
      setState(() => _error = _accountError(migrationError!));
    }
  }

  Future<void> _migrateLocalCharacters(String token) async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString('homedice.standalone-characters.v1');
    if (raw == null) return;
    final decoded = jsonDecode(raw);
    if (decoded is! List || decoded.isEmpty) return;

    for (final item in decoded.whereType<Map>()) {
      final character = Map<String, dynamic>.from(item);
      final clientId =
          character['clientId']?.toString() ??
          character['id']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString();
      final response = await http.post(
        _accountsUri.resolve('/api/accounts/characters'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'clientId': clientId,
          'name': character['name'] ?? 'Personagem',
          'player': character['player'] ?? '',
          'className': character['className'] ?? '',
          'level': character['level'] ?? 1,
          'hp': character['hp'] ?? 10,
          'maxHp': character['maxHp'] ?? 10,
          'sheetFields': character['sheetFields'] ?? <String, String>{},
          'system': character['system'] ?? 'D&D 5e',
          if (character['tokenImage'] is String)
            'tokenImage': character['tokenImage'],
        }),
      );
      if (response.statusCode >= 400) {
        final body = _decodeObject(response.body);
        throw Exception(
          body['error'] ?? 'Não foi possível sincronizar as fichas.',
        );
      }
    }
    await preferences.remove('homedice.standalone-characters.v1');
  }

  Future<void> _loadCharacters() async {
    final account = _account;
    if (account == null) return;
    try {
      final response = await http
          .get(
            _accountsUri.resolve('/api/accounts/characters'),
            headers: {'Authorization': 'Bearer ${account.token}'},
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode >= 400) {
        final body = _decodeObject(response.body);
        throw Exception(
          body['error'] ?? 'Não foi possível carregar as fichas.',
        );
      }
      final body = jsonDecode(response.body) as List;
      if (!mounted) return;
      setState(() {
        _characters = body
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      });
    } catch (error) {
      if (mounted) setState(() => _error = _accountError(error));
    }
  }

  Future<void> _changeAvatar() async {
    final account = _account;
    if (account == null || _busy) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'gif'],
      );
      if (file == null) return;
      final length = await file.length();
      if (length == null || length == 0) {
        throw Exception('O arquivo está vazio.');
      }
      if (length > 5 * 1024 * 1024) {
        throw Exception('A imagem do perfil pode ter no máximo 5 MB.');
      }
      final bytes = await file.readAsBytes();
      final extension = file.name.split('.').last.toLowerCase();
      final contentType = switch (extension) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        _ => 'image/png',
      };
      setState(() {
        _busy = true;
        _error = null;
      });
      final response = await http
          .put(
            _accountsUri.resolve('/api/accounts/avatar'),
            headers: {
              'Authorization': 'Bearer ${account.token}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'base64': base64Encode(bytes),
              'contentType': contentType,
            }),
          )
          .timeout(const Duration(seconds: 30));
      final body = _decodeObject(response.body);
      if (response.statusCode >= 400) {
        throw Exception(
          body['error'] ?? 'Não foi possível atualizar a imagem.',
        );
      }
      if (!mounted) return;
      setState(() {
        _account = _HomeDiceAccount(
          token: account.token,
          accountId: account.accountId,
          email: account.email,
          displayName: account.displayName,
          avatarBase64: body['avatarBase64'] as String?,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Imagem de perfil atualizada.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_accountError(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeAvatar() async {
    final account = _account;
    if (account == null || account.avatarBase64 == null || _busy) return;
    setState(() => _busy = true);
    try {
      final response = await http.delete(
        _accountsUri.resolve('/api/accounts/avatar'),
        headers: {'Authorization': 'Bearer ${account.token}'},
      );
      final body = _decodeObject(response.body);
      if (response.statusCode >= 400) {
        throw Exception(body['error'] ?? 'Não foi possível remover a imagem.');
      }
      if (!mounted) return;
      setState(() {
        _account = _HomeDiceAccount(
          token: account.token,
          accountId: account.accountId,
          email: account.email,
          displayName: account.displayName,
        );
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_accountError(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    final account = _account;
    if (account != null) {
      try {
        await http.post(
          _accountsUri.resolve('/api/accounts/logout'),
          headers: {'Authorization': 'Bearer ${account.token}'},
        );
      } catch (_) {}
    }
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_accountKey);
    await preferences.remove('rpg_campaign_access');
    if (mounted) {
      setState(() {
        _account = null;
        _campaigns = [];
        _characters = [];
        _error = null;
        _password.clear();
      });
    }
  }

  Future<void> _openCampaignAccess(bool isMaster) async {
    final account = _account;
    if (account == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CampaignAccessScreen(
          apiBase: widget.apiBase,
          initialIsMaster: isMaster,
          themeId: widget.themeId,
          accountToken: account.token,
          initialDisplayName: account.displayName,
          onAccess: _openAccess,
        ),
      ),
    );
    if (mounted) await _loadDashboardData();
  }

  InputDecoration _decoration(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, size: 18),
    filled: true,
    fillColor: const Color(0xFF080B12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: Color(0xFF273044)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(9),
      borderSide: const BorderSide(color: Color(0xFF273044)),
    ),
  );

  Widget _accountAvatar(
    HomeDiceThemeOption theme,
    _HomeDiceAccount account,
    double size,
  ) {
    final avatar = account.avatarBase64;
    Widget image;
    try {
      image = avatar == null
          ? Image.asset(theme.iconAsset, fit: BoxFit.cover)
          : Image.memory(
              base64Decode(avatar),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Image.asset(theme.iconAsset, fit: BoxFit.cover),
            );
    } on FormatException {
      image = Image.asset(theme.iconAsset, fit: BoxFit.cover);
    }
    return ClipOval(
      child: SizedBox(width: size, height: size, child: image),
    );
  }

  int get _totalPlayedSeconds =>
      _campaigns.fold(0, (total, campaign) => total + campaign.playedSeconds);

  Widget _playtimeOverview(HomeDiceThemeOption theme) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF0F1320),
      border: Border.all(color: theme.primary.withValues(alpha: .4)),
    ),
    child: Row(
      children: [
        Icon(Icons.timer_outlined, color: theme.primary, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'TEMPO TOTAL DE RPG',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _formatPlayedTime(_totalPlayedSeconds),
                style: TextStyle(
                  color: theme.primary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Somado em ${_campaigns.length} campanhas',
                style: const TextStyle(fontSize: 10, color: Colors.white54),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = HomeDiceThemeOption.byId(widget.themeId);
    return Scaffold(
      backgroundColor: const Color(0xFF05060B),
      appBar: AppBar(
        backgroundColor: const Color(0xFF090B12),
        title: const Text('Conta HomeDice'),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: theme.primary))
          : _account == null
          ? _buildAuthentication(theme)
          : _buildDashboard(theme, _account!),
    );
  }

  Widget _buildAuthentication(HomeDiceThemeOption theme) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: SizedBox(
                width: 78,
                height: 78,
                child: Image.asset(theme.iconAsset),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _register ? 'Criar conta HomeDice' : 'Entrar na HomeDice',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Georgia',
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Suas campanhas ficam vinculadas à sua conta.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF9BA5C9), fontSize: 12),
            ),
            const SizedBox(height: 24),
            if (_register) ...[
              TextField(
                controller: _displayName,
                textInputAction: TextInputAction.next,
                decoration: _decoration('Seu nome', Icons.person_outline),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: _decoration('E-mail', Icons.alternate_email),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _password,
              obscureText: true,
              onSubmitted: (_) => _authenticate(),
              decoration: _decoration(
                'Senha (mínimo 8 caracteres)',
                Icons.lock_outline,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: Color(0xFFFFB4A6), fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _authenticate,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(_register ? Icons.person_add_alt_1 : Icons.login),
              label: Text(
                _busy
                    ? 'Conectando…'
                    : _register
                    ? 'Criar conta'
                    : 'Entrar',
              ),
              style: FilledButton.styleFrom(
                backgroundColor: theme.primary,
                foregroundColor: const Color(0xFF061018),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: const BeveledRectangleBorder(),
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _register = !_register;
                      _error = null;
                    }),
              child: Text(
                _register
                    ? 'Já tenho uma conta · Entrar'
                    : 'Primeira vez? Criar conta',
              ),
            ),
            const Text(
              'Use a mesma conta em seus dispositivos para acessar suas campanhas.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: Colors.white38),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildDashboard(
    HomeDiceThemeOption theme,
    _HomeDiceAccount account,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 760;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: ListView(
            padding: EdgeInsets.all(compact ? 18 : 30),
            children: [
              Row(
                children: [
                  _accountAvatar(theme, account, 54),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.displayName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          account.email,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout, size: 16),
                    label: const Text('Sair'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _playtimeOverview(theme),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1320),
                  border: Border.all(color: const Color(0xFF273044)),
                ),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PERSONALIZAÇÃO',
                          style: TextStyle(
                            fontSize: 11,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Use uma imagem ou GIF animado de até 5 MB.',
                          style: TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _changeAvatar,
                          icon: const Icon(Icons.image_outlined, size: 17),
                          label: Text(
                            account.avatarBase64 == null
                                ? 'Trocar ícone'
                                : 'Alterar imagem/GIF',
                          ),
                        ),
                        if (account.avatarBase64 != null)
                          TextButton(
                            onPressed: _busy ? null : _removeAvatar,
                            child: const Text('Remover'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.initialIsMaster != null) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () =>
                        _openCampaignAccess(widget.initialIsMaster!),
                    icon: Icon(
                      widget.initialIsMaster!
                          ? Icons.shield_outlined
                          : Icons.key_outlined,
                    ),
                    label: Text(
                      widget.initialIsMaster!
                          ? 'Continuar · criar campanha'
                          : 'Continuar · entrar com convite',
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.primary,
                      foregroundColor: const Color(0xFF061018),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: const BeveledRectangleBorder(),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'SUAS FICHAS',
                      style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${_characters.length}',
                    style: TextStyle(color: theme.primary, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (_characters.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1320),
                    border: Border.all(color: const Color(0xFF273044)),
                  ),
                  child: const Text(
                    'Nenhuma ficha salva na sua conta ainda. Crie uma ficha para ela aparecer aqui.',
                    style: TextStyle(color: Colors.white60),
                  ),
                )
              else
                ..._characters.map(
                  (character) => _CharacterCard(
                    character: character,
                    accent: theme.primary,
                    onEdit: widget.onEditCharacter == null
                        ? null
                        : () => _editCharacter(character),
                  ),
                ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'SUAS CAMPANHAS',
                      style: TextStyle(
                        fontSize: 12,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Atualizar fichas e campanhas',
                    onPressed: _loadingCampaigns ? null : _loadDashboardData,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: Color(0xFFFFB4A6),
                      fontSize: 12,
                    ),
                  ),
                ),
              if (_loadingCampaigns)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: CircularProgressIndicator(color: theme.primary),
                  ),
                )
              else if (_campaigns.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1320),
                    border: Border.all(color: const Color(0xFF273044)),
                  ),
                  child: const Text(
                    'Nenhuma campanha vinculada ainda. Crie uma ou entre com um convite.',
                    style: TextStyle(color: Colors.white60),
                  ),
                )
              else
                ..._campaigns.map(
                  (campaign) => _CampaignCard(
                    access: campaign,
                    accent: theme.primary,
                    onOpen: () => _openAccess(campaign),
                  ),
                ),
              const SizedBox(height: 18),
              if (compact)
                Column(
                  children: [
                    _actionButton(theme, true),
                    const SizedBox(height: 10),
                    _actionButton(theme, false),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(child: _actionButton(theme, true)),
                    const SizedBox(width: 12),
                    Expanded(child: _actionButton(theme, false)),
                  ],
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _actionButton(HomeDiceThemeOption theme, bool master) =>
      OutlinedButton.icon(
        onPressed: () => _openCampaignAccess(master),
        icon: Icon(master ? Icons.shield_outlined : Icons.key_outlined),
        label: Text(master ? 'Criar campanha' : 'Entrar com convite'),
        style: OutlinedButton.styleFrom(
          foregroundColor: theme.primary,
          side: BorderSide(color: theme.primary.withValues(alpha: .55)),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: const BeveledRectangleBorder(),
        ),
      );

  Future<void> _editCharacter(Map<String, dynamic> character) async {
    final onEditCharacter = widget.onEditCharacter;
    if (onEditCharacter == null) return;
    await onEditCharacter(character);
    if (mounted) await _loadDashboardData();
  }
}

class _CharacterCard extends StatelessWidget {
  const _CharacterCard({
    required this.character,
    required this.accent,
    this.onEdit,
  });

  final Map<String, dynamic> character;
  final Color accent;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final name = character['name']?.toString() ?? 'Ficha sem nome';
    final className = character['className']?.toString() ?? '';
    final system = character['system']?.toString() ?? 'D&D 5e';
    final level = character['level']?.toString() ?? '1';
    final player = character['player']?.toString() ?? '';
    final detail = [
      if (className.isNotEmpty) className,
      'Nível $level',
      system,
      if (player.isNotEmpty) 'Jogador: $player',
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1320),
        border: Border.all(color: const Color(0xFF273044)),
      ),
      child: ListTile(
        leading: Icon(Icons.badge_outlined, color: accent),
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: onEdit == null
            ? Icon(Icons.arrow_forward_ios, size: 14, color: accent)
            : IconButton(
                tooltip: 'Editar ficha',
                onPressed: onEdit,
                icon: Icon(Icons.edit_outlined, color: accent),
              ),
        onTap: onEdit == null ? null : onEdit,
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({
    required this.access,
    required this.accent,
    required this.onOpen,
  });

  final CampaignAccess access;
  final Color accent;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    decoration: BoxDecoration(
      color: const Color(0xFF0F1320),
      border: Border.all(color: const Color(0xFF273044)),
    ),
    child: ListTile(
      leading: Icon(
        access.isMaster ? Icons.shield_outlined : Icons.groups_outlined,
        color: accent,
      ),
      title: Text(
        access.campaignName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${access.role} · ${access.members} na campanha\n'
        '${_formatPlayedTime(access.playedSeconds)} jogados',
      ),
      trailing: Icon(Icons.arrow_forward_ios, size: 14, color: accent),
      onTap: onOpen,
    ),
  );
}

String _formatPlayedTime(int playedSeconds) {
  final safeSeconds = playedSeconds < 0 ? 0 : playedSeconds;
  final hours = safeSeconds ~/ 3600;
  final minutes = (safeSeconds % 3600) ~/ 60;
  if (hours > 0) {
    return minutes == 0 ? '${hours}h' : '${hours}h ${minutes}min';
  }
  if (minutes > 0) return '${minutes}min';
  return safeSeconds == 0 ? '0min' : '<1min';
}
