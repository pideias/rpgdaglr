import 'package:flutter/material.dart';

import 'homedice_theme.dart';

class HomeDiceLandingPage extends StatelessWidget {
  const HomeDiceLandingPage({
    super.key,
    required this.themeId,
    required this.onThemeChanged,
    required this.onOpenSettings,
    required this.onOpenAccount,
    required this.onCreateCampaign,
    required this.onJoinCampaign,
    required this.onOpenCharacterCreator,
    required this.onOpenSyndicate,
  });

  final int themeId;
  final ValueChanged<int> onThemeChanged;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenAccount;
  final VoidCallback onCreateCampaign;
  final VoidCallback onJoinCampaign;
  final VoidCallback onOpenCharacterCreator;
  final VoidCallback onOpenSyndicate;

  @override
  Widget build(BuildContext context) {
    final theme = HomeDiceThemeOption.byId(themeId);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF05060B),
          gradient: RadialGradient(
            center: const Alignment(-.92, -.2),
            radius: 1.5,
            colors: [
              theme.primary.withValues(alpha: .19),
              const Color(0xFF090B12),
              theme.tertiary.withValues(alpha: .12),
            ],
            stops: const [0, .56, 1],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 760;
              final narrow = constraints.maxWidth < 850;
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 18 : 48,
                  vertical: compact ? 20 : 30,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1320),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Header(
                          theme: theme,
                          compact: compact,
                          narrow: narrow,
                          onOpenSettings: onOpenSettings,
                          onOpenAccount: onOpenAccount,
                          onOpenCharacterCreator: onOpenCharacterCreator,
                          onOpenSyndicate: onOpenSyndicate,
                        ),
                        SizedBox(height: compact ? 38 : 62),
                        if (constraints.maxWidth >= 900)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                flex: 6,
                                child: _HeroCopy(
                                  theme: theme,
                                  compact: false,
                                  onCreateCampaign: onCreateCampaign,
                                  onJoinCampaign: onJoinCampaign,
                                ),
                              ),
                              const SizedBox(width: 34),
                              Expanded(
                                flex: 4,
                                child: _CrystalShowcase(
                                  theme: theme,
                                  selectedThemeId: themeId,
                                  onThemeChanged: onThemeChanged,
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _HeroCopy(
                            theme: theme,
                            compact: compact,
                            onCreateCampaign: onCreateCampaign,
                            onJoinCampaign: onJoinCampaign,
                          ),
                          const SizedBox(height: 34),
                          _CrystalShowcase(
                            theme: theme,
                            selectedThemeId: themeId,
                            onThemeChanged: onThemeChanged,
                          ),
                        ],
                        SizedBox(height: compact ? 30 : 52),
                        _FeatureRow(compact: compact, theme: theme),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.theme,
    required this.compact,
    required this.narrow,
    required this.onOpenSettings,
    required this.onOpenAccount,
    required this.onOpenCharacterCreator,
    required this.onOpenSyndicate,
  });

  final HomeDiceThemeOption theme;
  final bool compact;
  final bool narrow;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenAccount;
  final VoidCallback onOpenCharacterCreator;
  final VoidCallback onOpenSyndicate;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    runSpacing: 18,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: compact ? 48 : 58,
            height: compact ? 48 : 58,
            child: Image.asset(theme.iconAsset),
          ),
          const SizedBox(width: 13),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'HOMEDICE',
                style: TextStyle(
                  color: theme.primary,
                  fontSize: compact ? 17 : 21,
                  letterSpacing: 2.4,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'SANTUÁRIO & VTT DE RPG',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .55),
                  fontSize: compact ? 8 : 9,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
        ],
      ),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          _HeaderButton(
            icon: Icons.diamond_outlined,
            label: narrow ? 'Temas' : 'Galeria dos 20 Cristais',
            color: theme.primary,
            onPressed: onOpenSettings,
          ),
          _HeaderButton(
            icon: Icons.tune_rounded,
            label: narrow ? 'Sindicato' : 'Sindicato · Criador de Sistemas',
            color: theme.primary,
            onPressed: onOpenSyndicate,
          ),
          _HeaderButton(
            icon: Icons.person_add_alt_1_outlined,
            label: narrow ? 'Personagem' : 'Criar personagem',
            tooltip: 'Criar personagem na campanha',
            color: theme.primary,
            onPressed: onOpenCharacterCreator,
          ),
          _HeaderButton(
            icon: Icons.account_circle_outlined,
            label: narrow ? 'Conta' : 'Minha conta HomeDice',
            color: theme.primary,
            onPressed: onOpenAccount,
          ),
        ],
      ),
    ],
  );
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white.withValues(alpha: .82),
        side: BorderSide(color: color.withValues(alpha: .42)),
        backgroundColor: const Color(0xA60D1019),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        shape: const BeveledRectangleBorder(),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({
    required this.theme,
    required this.compact,
    required this.onCreateCampaign,
    required this.onJoinCampaign,
  });

  final HomeDiceThemeOption theme;
  final bool compact;
  final VoidCallback onCreateCampaign;
  final VoidCallback onJoinCampaign;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: .08),
          border: Border.all(color: theme.primary.withValues(alpha: .38)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _WindowIndicator(color: theme.primary),
            const SizedBox(width: 10),
            Text(
              'PORTAL DE CAMPANHAS · HOMEDICE VTT',
              style: TextStyle(
                color: theme.primary,
                fontSize: 9,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 23),
      Text.rich(
        TextSpan(
          style: TextStyle(
            color: const Color(0xFFF3F6FF),
            fontFamily: 'Georgia',
            fontSize: compact ? 38 : 53,
            height: 1.08,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.1,
          ),
          children: [
            const TextSpan(text: 'Aventureiros,\n'),
            TextSpan(
              text: 'a casa dos dados',
              style: TextStyle(
                color: theme.primary,
                shadows: [
                  Shadow(
                    color: theme.primary.withValues(alpha: .3),
                    blurRadius: 18,
                  ),
                ],
              ),
            ),
            const TextSpan(text: '\nestá acesa.'),
          ],
        ),
      ),
      const SizedBox(height: 17),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 650),
        child: Text.rich(
          TextSpan(
            style: const TextStyle(
              color: Color(0xFF9BA5C9),
              fontSize: 13,
              height: 1.7,
            ),
            children: const [
              TextSpan(
                text: 'Erga seu próprio mundo como Mestre ou entre na taverna do seu grupo com um código de convite. Suporte tático para ',
              ),
              TextSpan(
                text: 'Ordem Paranormal',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextSpan(text: ', '),
              TextSpan(
                text: 'D&D 5e',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextSpan(text: ' e sistemas autorais do '),
              TextSpan(
                text: 'Sindicato',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextSpan(text: '.'),
            ],
          ),
        ),
      ),
      const SizedBox(height: 25),
      LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 620;
          final masterPortal = _PortalCard(
            icon: Icons.shield_outlined,
            tag: 'ARQUITETO DO MUNDO',
            title: 'Trono do Mestre',
            detail: 'Inicie uma campanha e convide sua guilda para construir um novo mundo.',
            buttonLabel: 'Criar campanha · Mestre',
            theme: theme,
            primary: true,
            onPressed: onCreateCampaign,
          );
          final playerPortal = _PortalCard(
            icon: Icons.local_bar_outlined,
            tag: 'PORTA DA TAVERNA',
            title: 'Entrar com convite',
            detail: 'Use o código recebido do mestre para entrar na campanha e sincronizar com o grupo.',
            buttonLabel: 'Entrar como jogador',
            theme: theme,
            onPressed: onJoinCampaign,
          );
          if (stacked) {
            return Column(
              children: [
                masterPortal,
                const SizedBox(height: 12),
                playerPortal,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: masterPortal),
              const SizedBox(width: 14),
              Expanded(child: playerPortal),
            ],
          );
        },
      ),
    ],
  );
}

class _PortalCard extends StatelessWidget {
  const _PortalCard({
    required this.icon,
    required this.tag,
    required this.title,
    required this.detail,
    required this.buttonLabel,
    required this.theme,
    required this.onPressed,
    this.primary = false,
  });

  final IconData icon;
  final String tag;
  final String title;
  final String detail;
  final String buttonLabel;
  final HomeDiceThemeOption theme;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) => _ChamferPanel(
    color: const Color(0xE60D111C),
    borderColor: theme.primary.withValues(alpha: primary ? .72 : .38),
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: theme.primary),
            const SizedBox(width: 7),
            Text(
              tag,
              style: TextStyle(
                color: theme.primary,
                fontSize: 9,
                letterSpacing: .9,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Georgia',
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFFF3F6FF),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          detail,
          style: const TextStyle(
            color: Color(0xFF9BA5C9),
            fontSize: 11,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: primary
              ? _PrismButton(
                  label: buttonLabel,
                  icon: icon,
                  theme: theme,
                  onPressed: onPressed,
                )
              : OutlinedButton.icon(
                  onPressed: onPressed,
                  icon: Icon(icon, size: 16),
                  label: Text(buttonLabel),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: theme.primary.withValues(alpha: .52),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: const BeveledRectangleBorder(),
                  ),
                ),
        ),
      ],
    ),
  );
}

class _PrismButton extends StatelessWidget {
  const _PrismButton({
    required this.label,
    required this.icon,
    required this.theme,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final HomeDiceThemeOption theme;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(colors: [theme.primary, theme.secondary]),
      boxShadow: [
        BoxShadow(color: theme.primary.withValues(alpha: .22), blurRadius: 18),
      ],
    ),
    child: TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
        shape: const BeveledRectangleBorder(),
      ),
    ),
  );
}

class _CrystalShowcase extends StatelessWidget {
  const _CrystalShowcase({
    required this.theme,
    required this.selectedThemeId,
    required this.onThemeChanged,
  });

  final HomeDiceThemeOption theme;
  final int selectedThemeId;
  final ValueChanged<int> onThemeChanged;

  @override
  Widget build(BuildContext context) => _ChamferPanel(
    color: const Color(0xAA0A0D16),
    borderColor: theme.primary.withValues(alpha: .56),
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
    child: Column(
      children: [
        Container(
          height: 190,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: RadialGradient(
              colors: [theme.primary.withValues(alpha: .2), Colors.transparent],
              radius: .8,
            ),
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Image.asset(
                theme.iconAsset,
                key: ValueKey(theme.id),
                width: 150,
                height: 150,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${theme.code} · ${theme.name}',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: theme.primary,
            fontFamily: 'Georgia',
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Escolha um cristal para mudar as cores da sua interface.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF9BA5C9), fontSize: 10),
        ),
        const SizedBox(height: 15),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 390 ? 10 : 5;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: HomeDiceThemeOption.all.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 5,
                mainAxisSpacing: 6,
                childAspectRatio: 1,
              ),
              itemBuilder: (context, index) {
                final option = HomeDiceThemeOption.all[index];
                final active = selectedThemeId == option.id;
                return Tooltip(
                  message: '${option.code} · ${option.name}',
                  child: InkWell(
                    onTap: () => onThemeChanged(option.id),
                    customBorder: const BeveledRectangleBorder(),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF05060B),
                        border: Border.all(
                          color: active
                              ? option.primary
                              : const Color(0xFF31364A),
                          width: active ? 2 : 1,
                        ),
                        boxShadow: active
                            ? [
                                BoxShadow(
                                  color: option.primary.withValues(alpha: .4),
                                  blurRadius: 9,
                                ),
                              ]
                            : null,
                      ),
                      child: Image.asset(option.iconAsset, fit: BoxFit.contain),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    ),
  );
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.compact, required this.theme});

  final bool compact;
  final HomeDiceThemeOption theme;

  @override
  Widget build(BuildContext context) {
    final features = [
      (
        Icons.hexagon_outlined,
        'TABULEIRO TÁTICO & FOG OF WAR',
        'Mapas interativos, tokens e rolagens sincronizadas em tempo real.',
      ),
      (
        Icons.auto_awesome,
        'FICHAS MODULARES POR SISTEMA',
        'Ordem Paranormal, D&D 5e, sistemas do Sindicato e assistente Addam.',
      ),
      (
        Icons.auto_stories_outlined,
        'GRIMÓRIO, MÚSICA & VOZ P2P',
        'Entregue pistas, sincronize a trilha sonora e converse com o grupo.',
      ),
    ];
    final cards = features
        .map(
          (feature) => _ChamferPanel(
            color: const Color(0xB20C1019),
            borderColor: theme.primary.withValues(alpha: .34),
            padding: const EdgeInsets.all(15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [theme.primary, theme.secondary],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    feature.$1,
                    size: 19,
                    color: const Color(0xFF080B12),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        feature.$2,
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .35,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        feature.$3,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF9BA5C9),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        )
        .toList();
    if (compact) {
      return Column(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            cards[i],
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: cards[0]),
        const SizedBox(width: 14),
        Expanded(child: cards[1]),
        const SizedBox(width: 14),
        Expanded(child: cards[2]),
      ],
    );
  }
}

class _WindowIndicator extends StatelessWidget {
  const _WindowIndicator({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 15,
    height: 15,
    child: GridView.count(
      padding: EdgeInsets.zero,
      crossAxisCount: 2,
      mainAxisSpacing: 2,
      crossAxisSpacing: 2,
      physics: const NeverScrollableScrollPhysics(),
      children: List.generate(
        4,
        (_) => DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFFEF08A),
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: .5), blurRadius: 5),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ChamferPanel extends StatelessWidget {
  const _ChamferPanel({
    required this.color,
    required this.borderColor,
    required this.padding,
    required this.child,
  });

  final Color color;
  final Color borderColor;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: const _ChamferClipper(),
    child: CustomPaint(
      painter: _ChamferBorderPainter(borderColor),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(color: color),
        child: child,
      ),
    ),
  );
}

class _ChamferClipper extends CustomClipper<Path> {
  const _ChamferClipper();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(12, 0)
    ..lineTo(size.width - 12, 0)
    ..lineTo(size.width, 12)
    ..lineTo(size.width, size.height - 12)
    ..lineTo(size.width - 12, size.height)
    ..lineTo(12, size.height)
    ..lineTo(0, size.height - 12)
    ..lineTo(0, 12)
    ..close();

  @override
  bool shouldReclip(covariant _ChamferClipper oldClipper) => false;
}

class _ChamferBorderPainter extends CustomPainter {
  const _ChamferBorderPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _ChamferClipper().getClip(size).shift(const Offset(.5, .5));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ChamferBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}
