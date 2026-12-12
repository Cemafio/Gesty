import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gesty_app/page/money_box/moneyBoxForm.dart';
import 'package:gesty_app/providers/app_provider.dart';
import 'package:gesty_app/providers/categories_provider.dart';
import 'package:gesty_app/providers/money_box_provider.dart';
import 'package:gesty_app/providers/transaction_provider.dart';
import 'package:gesty_app/service/service.dart';
import 'package:gesty_app/widget/dynamic_modal.dart';
import 'package:gesty_app/widget/emptyState.dart';
import 'package:gesty_app/widget/loading.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_progress_indicator_v2/liquid_progress_indicator.dart';

const _font = 'Jersey15';
const _green = Color(0xFF19C285);
const _purple = Color(0xFF8B12B1);
const _dark = Color(0xFF242424);

const _suggested = <int>[500, 1000, 2000, 5000, 10000, 20000, 50000];
const _milestones = <int>[25, 50, 75, 100];

/// 1234567 -> "1 234 567"
String _fmt(num value) {
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

TextStyle _t(Color color, double size) => TextStyle(
  color: color,
  fontSize: size,
  fontWeight: FontWeight.normal,
  fontFamily: _font,
);

class MoneyBox extends ConsumerStatefulWidget {
  const MoneyBox({super.key});

  @override
  ConsumerState<MoneyBox> createState() => _MoneyBoxState();
}

class _MoneyBoxState extends ConsumerState<MoneyBox> {
  /// Appelé par la feuille de dépôt. Lance une exception si ça échoue,
  /// la feuille l'affiche alors à l'écran.
  Future<void> _deposit(double amount) async {
    final boxes = ref.read(moneyBoxProvider).value;
    if (boxes == null || boxes.isEmpty) {
      throw StateError('Aucune boîte à argent trouvée.');
    }
    await updateMoneyBoxAPI(
      id: boxes[0].id,
      baseUrl: ref.read(baseUrl),
      token: ref.read(accessTokenProvider),
      amountInBox: amount,
    );
    ref.invalidate(moneyBoxProvider);
  }

  void _openDepositSheet() {
    final colors = ref.read(color_theme);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DepositSheet(
        background: colors[2] as Color,
        activeColor: colors.first as Color,
        textColor: colors[4] as Color,
        onSubmit: _deposit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final moneyBoxAsync = ref.watch(moneyBoxProvider);
    final colorApp = ref.watch(color_theme);

    return SafeArea(
      child: moneyBoxAsync.when(
        skipLoadingOnRefresh: true,
        loading: () => const Center(child: GestyLoadingWidget()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Erreur de chargement'),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.invalidate(moneyBoxProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
        data: (moneyBox) {
          if (moneyBox.isEmpty) {
            return EmptyState(
              title: 'Boite a argent introuvable',
              subtitle: 'Vous pouvez commencer par en créer un maintenant!',
              actionLabel: 'Créer un!',
              onAction: () => showDynamicModal(
                context,
                title: "Créer une boîte d'épargne",
                subtitle: 'Remplis ce formulaire pour en créer une',
                children: [
                  CreateMoneyBoxForm(
                    colorApp: colorApp,
                    onSubmit: (name, amount) async {
                      final result = await createMoneyBox(
                        baseUrl: ref.read(baseUrl),
                        token: ref.read(accessTokenProvider),
                        name: name,
                        targetAmount: amount,
                      );
                      if (!context.mounted) return;
                      if (result.isNotEmpty) {
                        Navigator.pop(context);
                        ref.invalidate(moneyBoxProvider);
                      }
                    },
                  ),
                ],
              ),
            );
          }

          final box = moneyBox[0];
          final saved = (box.amountInBox ?? 0).toDouble();
          final target = box.targetAmount.toDouble();
          final ratio = target > 0
              ? (saved / target).clamp(0.0, 1.0).toDouble()
              : 0.0;
          final remaining = (target - saved) < 0 ? 0.0 : (target - saved);
          final reached = target > 0 && saved >= target;
          final textColor = colorApp[4] as Color;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text("Ma boîte d'épargne", style: _t(textColor, 26)),
                ),
                const SizedBox(height: 24),

                // ------------------------------------------- Jauge liquide
                SizedBox(
                  width: 250,
                  height: 250,
                  child: LiquidCircularProgressIndicator(
                    value: ratio,
                    valueColor: AlwaysStoppedAnimation(
                      _green.withValues(alpha: .8),
                    ),
                    backgroundColor: _dark,
                    borderColor: _green.withValues(alpha: .5),
                    borderWidth: 2,
                    direction: Axis.vertical,
                    center: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${(ratio * 100).round()} %',
                          style: _t(Colors.white, 46),
                        ),
                        Text('${_fmt(saved)} Ar', style: _t(Colors.white, 22)),
                        Text(
                          'sur ${_fmt(target)} Ar',
                          style: _t(Colors.white70, 16),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // ------------------------------------------- Statut
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: (reached ? _green : textColor).withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: (reached ? _green : textColor).withValues(
                        alpha: .2,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        reached
                            ? Icons.emoji_events_rounded
                            : Icons.flag_rounded,
                        color: reached
                            ? _green
                            : textColor.withValues(alpha: .7),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          reached
                              ? 'Objectif atteint, bravo !'
                              : 'Encore ${_fmt(remaining)} Ar pour atteindre ton objectif',
                          style: _t(reached ? _green : textColor, 18),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // ------------------------------------------- Étapes
                Row(
                  children: [
                    for (final m in _milestones)
                      Expanded(
                        child: _Milestone(
                          percent: m,
                          reached: ratio * 100 >= m,
                          textColor: textColor,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 22),

                // ------------------------------------------- Chiffres clés
                Row(
                  children: [
                    Expanded(
                      child: _Stat(
                        label: 'Épargné',
                        value: '${_fmt(saved)} Ar',
                        color: _green,
                        textColor: textColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Stat(
                        label: 'Reste',
                        value: '${_fmt(remaining)} Ar',
                        color: textColor,
                        textColor: textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                // ------------------------------------------- Action
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: _openDepositSheet,
                    style: FilledButton.styleFrom(
                      backgroundColor: _purple,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(
                      HugeIcons.strokeRoundedMoneyAdd01,
                      size: 26,
                    ),
                    label: Text(
                      'Ajouter de l\'argent',
                      style: _t(Colors.white, 20),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Milestone extends StatelessWidget {
  const _Milestone({
    required this.percent,
    required this.reached,
    required this.textColor,
  });
  final int percent;
  final bool reached;
  final Color textColor;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: reached ? _green : textColor.withValues(alpha: .08),
          border: Border.all(
            color: reached ? _green : textColor.withValues(alpha: .2),
          ),
        ),
        child: Icon(
          reached ? Icons.check_rounded : Icons.lock_outline_rounded,
          size: 18,
          color: reached ? Colors.white : textColor.withValues(alpha: .4),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        '$percent %',
        style: _t(textColor.withValues(alpha: reached ? 1 : .5), 14),
      ),
    ],
  );
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.color,
    required this.textColor,
  });
  final String label;
  final String value;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: textColor.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: textColor.withValues(alpha: .1)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _t(textColor.withValues(alpha: .6), 14)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: _t(color, 22)),
        ),
      ],
    ),
  );
}

/// Feuille de saisie du montant : gère elle-même le chargement et les erreurs.
class _DepositSheet extends StatefulWidget {
  const _DepositSheet({
    required this.background,
    required this.activeColor,
    required this.textColor,
    required this.onSubmit,
  });
  final Color background;
  final Color activeColor;
  final Color textColor;
  final Future<void> Function(double amount) onSubmit;

  @override
  State<_DepositSheet> createState() => _DepositSheetState();
}

class _DepositSheetState extends State<_DepositSheet> {
  final _controller = TextEditingController();
  bool _loading = false;
  String? _error;

  double? get _amount {
    final value = double.tryParse(_controller.text.trim());
    return (value != null && value > 0) ? value : null;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _pick(int value) {
    setState(() {
      _controller.text = value.toString();
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
      _error = null;
    });
  }

  Future<void> _submit() async {
    final amount = _amount;
    if (amount == null || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.onSubmit(amount);
      if (mounted) Navigator.of(context).pop();
    } catch (e, s) {
      debugPrint('Dépôt impossible : $e\n$s');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Impossible d\'enregistrer le dépôt. Réessaie.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.textColor;
    final selected = int.tryParse(_controller.text.trim());
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: BoxDecoration(
          color: widget.background,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: text.withValues(alpha: .25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text('Ajouter à ma boîte', style: _t(text, 24)),
                const SizedBox(height: 14),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  enabled: !_loading,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() => _error = null),
                  style: _t(text, 32),
                  decoration: InputDecoration(
                    hintText: '0',
                    suffixText: 'Ar',
                    suffixStyle: _t(text.withValues(alpha: .7), 22),
                    filled: true,
                    fillColor: text.withValues(alpha: .07),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final value in _suggested)
                      ChoiceChip(
                        backgroundColor: const Color(0xFFFDF7FF),
                        disabledColor: const Color(0xFFFDF7FF),
                        selectedColor: const Color(0xFF8B12B1),

                        label: Text(
                          _fmt(value),
                          style: _t(text, 16).copyWith(
                            color: selected == value
                                ? Colors.white
                                : const Color(0xFF242424),
                          ),
                        ),

                        selected: selected == value,
                        showCheckmark: false,

                        onSelected: _loading ? null : (_) => _pick(value),
                      ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: _t(Colors.redAccent, 16)),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    onPressed: (_amount == null || _loading) ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: widget.activeColor,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            _amount == null
                                ? 'Saisis un montant'
                                : 'Déposer ${_fmt(_amount!)} Ar',
                            style: _t(Colors.white, 20),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
