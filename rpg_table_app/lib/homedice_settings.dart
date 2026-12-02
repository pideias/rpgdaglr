import 'package:flutter/material.dart';

import 'homedice_theme.dart';

class HomeDiceSettingsView extends StatefulWidget {
  const HomeDiceSettingsView({
    super.key,
    required this.selectedThemeId,
    required this.onThemeChanged,
  });

  final int selectedThemeId;
  final ValueChanged<int> onThemeChanged;

  @override
  State<HomeDiceSettingsView> createState() => _HomeDiceSettingsViewState();
}

class _HomeDiceSettingsViewState extends State<HomeDiceSettingsView> {
  late int _selectedThemeId;

  @override
  void initState() {
    super.initState();
    _selectedThemeId = widget.selectedThemeId;
  }

  @override
  void didUpdateWidget(covariant HomeDiceSettingsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedThemeId != widget.selectedThemeId) {
      _selectedThemeId = widget.selectedThemeId;
    }
  }

  void _setTheme(int themeId) {
    setState(() => _selectedThemeId = themeId);
    widget.onThemeChanged(themeId);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 700;
      final selected = HomeDiceThemeOption.byId(_selectedThemeId);
      return SingleChildScrollView(
        padding: EdgeInsets.all(compact ? 18 : 30),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1320),
                        border: Border.all(
                          color: selected.primary.withValues(alpha: .5),
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: selected.primary.withValues(alpha: .12),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: Image.asset(selected.iconAsset),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'HOMEDICE',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Cristais da interface',
                            style: TextStyle(color: Colors.white60),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ESCOLHA SEU CRISTAL',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${selected.code} · ${selected.name}',
                            style: TextStyle(
                              fontSize: 12,
                              color: selected.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: HomeDiceThemeOption.all.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: compact
                        ? 2
                        : constraints.maxWidth > 900
                        ? 5
                        : 4,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: compact ? 2.45 : 2.15,
                  ),
                  itemBuilder: (context, index) {
                    final theme = HomeDiceThemeOption.all[index];
                    final active = _selectedThemeId == theme.id;
                    return Semantics(
                      button: true,
                      selected: active,
                      label: 'Tema ${theme.code}, ${theme.name}',
                      child: InkWell(
                        onTap: () => _setTheme(theme.id),
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? theme.primary.withValues(alpha: .12)
                                : const Color(0xFF0D1019),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: active
                                  ? theme.primary
                                  : const Color(0xFF262B38),
                              width: active ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 35,
                                height: 35,
                                child: Image.asset(theme.iconAsset),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      theme.code,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: theme.primary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      theme.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (active)
                                Icon(
                                  Icons.check_circle,
                                  color: theme.primary,
                                  size: 17,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
