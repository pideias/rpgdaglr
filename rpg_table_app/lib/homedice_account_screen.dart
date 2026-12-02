import 'dart:convert';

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
  });

  factory _HomeDiceAccount.fromJson(Map<String, dynamic> json) =>
      _HomeDiceAccount(
        token: json['token'] as String,
        accountId: json['accountId'] as String,
        email: json['email'] as String,
        displayName: json['displayName'] as String,
      );

  final String token;
  final String accountId;
  final String email;
  final String displayName;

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
  });

  final String apiBase;
  final int themeId;
  final ValueChanged<CampaignAccess> onAccess;
  final bool? initialIsMaster;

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
  bool _register = false;
  bool _busy = false;
  bool _loading = true;
  bool _loadingCampaigns = false;
  String? _error;

  Uri get _accountsUri => Uri.parse('${widget.apiBase}/accounts');

  @override
  void initState() {
    super.initState();
    _restoreAccount();
  }

  @override
  void dispose() {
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
        );
      });
      await _loadCampaigns();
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
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) {
        throw Exception(body['error'] ?? 'Não foi possível acessar a conta.');
      }
      final account = _HomeDiceAccount.fromJson(body);
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_accountKey, jsonEncode(account.toJson()));
      if (!mounted) return;
      setState(() => _account = account);
      await _loadCampaigns();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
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
        final body = jsonDecode(response.body) as Map<String, dynamic>;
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
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingCampaigns = false);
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
          onAccess: widget.onAccess,
        ),
      ),
    );
    if (mounted) await _loadCampaigns();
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

  Widget _buildDashboard(HomeDiceThemeOption theme, _HomeDiceAccount account) =>
      LayoutBuilder(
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
                      SizedBox(
                        width: 54,
                        height: 54,
                        child: Image.asset(theme.iconAsset),
                      ),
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
                          'MINHAS CAMPANHAS',
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Atualizar campanhas',
                        onPressed: _loadingCampaigns ? null : _loadCampaigns,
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
                        onOpen: () => widget.onAccess(campaign),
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
      subtitle: Text('${access.role} · ${access.members} na campanha'),
      trailing: Icon(Icons.arrow_forward_ios, size: 14, color: accent),
      onTap: onOpen,
    ),
  );
}
