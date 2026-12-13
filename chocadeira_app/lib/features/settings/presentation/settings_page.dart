import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/services/firebase_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  DateTime _startDate = DateTime.now();
  bool _loading = true;
  // Histórico de ninhadas: chave Firebase → string da data
  Map<String, String> _cycleHistory = {};

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final config = await FirebaseService.instance.getConfig();
      if (config != null && mounted) {
        setState(() {
          if (config['incubation_start_date'] != null) {
            final raw = config['incubation_start_date'] as String;
            // Suporta YYYY-MM-DDTHH:MM:SS (novo, com hora),
            // YYYY-MM-DD e dd/MM/yyyy (legados, meia-noite)
            final withTime = raw.contains('T') ? DateTime.tryParse(raw) : null;
            if (withTime != null) {
              _startDate = withTime.isUtc ? withTime.toLocal() : withTime;
            } else if (raw.contains('-') && raw.length >= 10) {
              final parts = raw.substring(0, 10).split('-');
              if (parts.length == 3) {
                _startDate = DateTime(
                  int.parse(parts[0]),
                  int.parse(parts[1]),
                  int.parse(parts[2]),
                );
              }
            } else if (raw.contains('/')) {
              final parts = raw.split('/');
              if (parts.length == 3) {
                _startDate = DateTime(
                  int.parse(parts[2]),
                  int.parse(parts[1]),
                  int.parse(parts[0]),
                );
              }
            }
          }
        });
      }
      // Carrega histórico de ninhadas
      final hist = await FirebaseService.instance.getCycleHistoryRaw();
      if (mounted) setState(() => _cycleHistory = hist);
    } catch (e) {
      debugPrint('SettingsPage: Erro ao carregar config: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtDate(String raw) {
    // Converte YYYY-MM-DD para DD/MM/YYYY para exibição
    if (raw.contains('-') && raw.length >= 10) {
      final p = raw.substring(0, 10).split('-');
      if (p.length == 3) return '${p[2]}/${p[1]}/${p[0]}';
    }
    return raw;
  }

  Future<void> _addHistoryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(const Duration(days: 25)),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      helpText: 'Data de início da ninhada anterior',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.dark(
            primary: AppColors.primary,
            surface: AppColors.surface,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;

    await FirebaseService.instance.addCycleToHistory(picked);
    // Recarrega o histórico
    final hist = await FirebaseService.instance.getCycleHistoryRaw();
    if (mounted) setState(() => _cycleHistory = hist);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Ninhada de ${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year} adicionada!'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  Future<void> _removeHistoryDate(String key) async {
    await FirebaseService.instance.removeCycleFromHistory(key);
    final hist = await FirebaseService.instance.getCycleHistoryRaw();
    if (mounted) setState(() => _cycleHistory = hist);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.settingsTitle,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Parâmetros de incubação',
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 13),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        // ── Ciclo de Incubação ───────────────────────────
                        _SectionHeader(label: 'Ciclo de Incubação'),
                        const SizedBox(height: 12),
                        _DateSetting(
                          label: AppStrings.startDate,
                          value: _startDate,
                          onChanged: (d) => setState(() => _startDate = d),
                        ),
                        const SizedBox(height: 12),
                        _EndDateDisplay(startDate: _startDate),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'O ciclo de incubação tem duração de 23 dias completos (contados a cada 24h a partir do início). Rolagem automática a cada 8h.',
                            style: TextStyle(
                              color: AppColors.textDisabled,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),

                        // ── Botão Salvar ─────────────────────────────────
                        SizedBox(
                          width: double.infinity,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: _saveSettings,
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: const [
                                      Icon(Icons.save_rounded,
                                          color: Colors.black, size: 18),
                                      SizedBox(width: 8),
                                      Text(
                                        AppStrings.saveSettings,
                                        style: TextStyle(
                                          color: Colors.black,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),

                        // ── Histórico de Ninhadas ────────────────────────
                        _SectionHeader(label: 'Histórico de Ninhadas'),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'Registre datas de início de ninhadas anteriores para que os gráficos e fotos sejam agrupados corretamente.',
                            style: TextStyle(
                              color: AppColors.textDisabled,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Lista de datas históricas
                        if (_cycleHistory.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.history_rounded,
                                    color: AppColors.textDisabled, size: 18),
                                const SizedBox(width: 10),
                                Text(
                                  'Nenhuma ninhada anterior registrada',
                                  style: TextStyle(
                                    color: AppColors.textDisabled,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ..._cycleHistory.entries.map((entry) {
                            final display = _fmtDate(entry.value);
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Text('🥚',
                                      style: TextStyle(fontSize: 16)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Início: $display',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.delete_outline_rounded,
                                        color: AppColors.error, size: 20),
                                    onPressed: () =>
                                        _removeHistoryDate(entry.key),
                                    tooltip: 'Remover',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                ],
                              ),
                            );
                          }),

                        const SizedBox(height: 12),
                        // Botão adicionar ninhada
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _addHistoryDate,
                            icon: Icon(Icons.add_rounded,
                                color: AppColors.primary, size: 18),
                            label: Text(
                              'Registrar ninhada anterior',
                              style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                              side: BorderSide(color: AppColors.primary),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),
                      ]),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _saveSettings() async {
    // Salva data E hora (YYYY-MM-DDTHH:MM:00), compatível com o
    // strptime("%Y-%m-%dT%H:%M:%S") do ESP32. Hora local (Brasília).
    String two(int v) => v.toString().padLeft(2, '0');
    final startStr =
        '${_startDate.year}-${two(_startDate.month)}-${two(_startDate.day)}'
        'T${two(_startDate.hour)}:${two(_startDate.minute)}:00';

    await FirebaseService.instance.saveConfig({
      'incubation_start_date': startStr,
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Configurações salvas com sucesso!'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 16,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }
}

class _DateSetting extends StatelessWidget {

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  const _DateSetting({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}'
                  ' às ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () async {
              final theme = (BuildContext ctx, Widget? child) => Theme(
                    data: Theme.of(ctx).copyWith(
                      colorScheme: ColorScheme.dark(
                        primary: AppColors.primary,
                        surface: AppColors.surface,
                      ),
                    ),
                    child: child!,
                  );
              final pickedDate = await showDatePicker(
                context: context,
                initialDate: value,
                firstDate: DateTime(2026),
                lastDate: DateTime(2028),
                helpText: 'Data de início da incubação',
                builder: theme,
              );
              if (pickedDate == null || !context.mounted) return;

              // Hora do início: o dia só vira após 24h completas a partir dela
              final pickedTime = await showTimePicker(
                context: context,
                initialTime: TimeOfDay.fromDateTime(value),
                helpText: 'Hora de início da incubação',
                builder: theme,
              );
              final time = pickedTime ?? TimeOfDay.fromDateTime(value);
              onChanged(DateTime(
                pickedDate.year,
                pickedDate.month,
                pickedDate.day,
                time.hour,
                time.minute,
              ));
            },
            icon:
                Icon(Icons.edit_calendar_rounded, color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}

class _EndDateDisplay extends StatelessWidget {
  final DateTime startDate;

  const _EndDateDisplay({required this.startDate});

  @override
  Widget build(BuildContext context) {
    final endDate = startDate.add(const Duration(days: 23));
    final now = DateTime.now();
    final isFinished = now.isAfter(endDate);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Término da Incubação (23 dias)',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (isFinished) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.success.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Concluído',
                          style: TextStyle(
                            color: AppColors.success,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${endDate.day.toString().padLeft(2, '0')}/${endDate.month.toString().padLeft(2, '0')}/${endDate.year}'
                  ' às ${endDate.hour.toString().padLeft(2, '0')}:${endDate.minute.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.event_available_rounded, color: AppColors.accent),
        ],
      ),
    );
  }
}
