import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gesty_app/providers/app_provider.dart';
import 'package:gesty_app/providers/categories_provider.dart';
import 'package:gesty_app/providers/transaction_provider.dart';
import 'package:gesty_app/widget/aleatoireColors.dart';
import 'package:gesty_app/widget/emptyState.dart';

const _font = 'Jersey15';

/// 1234567.5 -> "1 234 568"
String _fmt(double value) {
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

String _pct(double ratio) =>
    '${(ratio * 100).toStringAsFixed(ratio < .1 ? 1 : 0)} %';

class _CategoryStat {
  const _CategoryStat(this.name, this.amount, this.count, this.color);
  final String name;
  final double amount;
  final int count;
  final Color color;
}

class MoneyStatePage extends ConsumerStatefulWidget {
  const MoneyStatePage({super.key});

  @override
  ConsumerState<MoneyStatePage> createState() => _MoneyStatePageState();
}

class _MoneyStatePageState extends ConsumerState<MoneyStatePage> {
  int _touched = -1;

  @override
  Widget build(BuildContext context) {
    final colorApp = ref.watch(color_theme);
    final txState = ref.watch(transactionsProvider);
    final catState = ref.watch(futureCategoryProvider);

    if (txState.hasError || catState.hasError) {
      return const SafeArea(
        child: Center(child: Text('Impossible de charger les statistiques.')),
      );
    }
    final transactions = txState.value;
    final categories = catState.value;
    if (transactions == null || categories == null) {
      return const SafeArea(child: Center(child: CircularProgressIndicator()));
    }

    final text = colorApp[4];
    final incomeColor = colorApp[3];
    final expenseColor = colorApp.last;

    final expenses = transactions.where((t) => t.type == 'EXPENSE').toList();
    final incomes = transactions.where((t) => t.type == 'INCOME').toList();
    final totalExpenses = expenses.fold<double>(
      0,
      (s, t) => s + t.amount.toDouble(),
    );
    final totalIncomes = incomes.fold<double>(
      0,
      (s, t) => s + t.amount.toDouble(),
    );
    final balance = totalIncomes - totalExpenses;

    if (expenses.isEmpty) {
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 60),
              EmptyState(
                title: 'Pas de depense, pas de stat ...',
                subtitle: 'Ajoutez votre première dépense dès maintenant.',
                lottiName: 'lottie_2',
                actionLabel: 'Faire une transaction',
                onAction: () {},
              ),
            ],
          ),
        ),
      );
    }

    // ---- Regroupement par catégorie (sans crash si la catégorie a été supprimée)
    final names = {for (final c in categories) c.categoryId: c.name};
    final amounts = <String, double>{};
    final counts = <String, int>{};
    for (final t in expenses) {
      final name = (names[t.categoryId] ?? 'Autre').toString();
      amounts.update(
        name,
        (v) => v + t.amount.toDouble(),
        ifAbsent: () => t.amount.toDouble(),
      );
      counts.update(name, (v) => v + 1, ifAbsent: () => 1);
    }
    final stats =
        amounts.entries
            .map(
              (e) => _CategoryStat(
                e.key,
                e.value,
                counts[e.key] ?? 0,
                getCategoryColor(e.key),
              ),
            )
            .toList()
          ..sort((a, b) => b.amount.compareTo(a.amount));

    final top = stats.first;
    final average = totalExpenses / expenses.length;
    final biggest = expenses
        .map((t) => t.amount.toDouble())
        .reduce((a, b) => a > b ? a : b);
    final savingsRate = totalIncomes > 0 ? balance / totalIncomes : null;

    final selected = (_touched >= 0 && _touched < stats.length)
        ? stats[_touched]
        : null;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          // ---------------------------------------------------- Solde
          _Card(
            color: text,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Solde', style: _style(text.withValues(alpha: .7), 16)),
                const SizedBox(height: 4),
                Text(
                  '${balance < 0 ? '-' : '+'}${_fmt(balance)} ar',
                  style: _style(balance < 0 ? expenseColor : incomeColor, 38),
                ),
                if (savingsRate != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    balance >= 0
                        ? 'Tu épargnes ${_pct(savingsRate)} de tes revenus'
                        : 'Tu dépenses plus que tu ne gagnes',
                    style: _style(text.withValues(alpha: .7), 15),
                  ),
                ],
                const SizedBox(height: 16),
                _IncomeExpenseBar(
                  incomes: totalIncomes,
                  expenses: totalExpenses,
                  incomeColor: incomeColor,
                  expenseColor: expenseColor,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _Flow(
                        label: 'Revenus',
                        value: '+${_fmt(totalIncomes)} ar',
                        color: incomeColor,
                        labelColor: text,
                        icon: Icons.south_west_rounded,
                      ),
                    ),
                    Expanded(
                      child: _Flow(
                        label: 'Dépenses',
                        value: '-${_fmt(totalExpenses)} ar',
                        color: expenseColor,
                        labelColor: text,
                        icon: Icons.north_east_rounded,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ---------------------------------------------------- Donut
          _Card(
            color: text,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Où part ton argent', style: _style(text, 20)),
                Text(
                  'Touche une part pour voir le détail',
                  style: _style(text.withValues(alpha: .6), 14),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 250,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          startDegreeOffset: -90,
                          sectionsSpace: 3,
                          centerSpaceRadius: 78,
                          pieTouchData: PieTouchData(
                            touchCallback: (event, response) {
                              final index =
                                  response
                                      ?.touchedSection
                                      ?.touchedSectionIndex ??
                                  -1;
                              final next = event.isInterestedForInteractions
                                  ? index
                                  : -1;
                              if (next != _touched)
                                setState(() => _touched = next);
                            },
                          ),
                          sections: [
                            for (var i = 0; i < stats.length; i++)
                              PieChartSectionData(
                                value: stats[i].amount,
                                color: stats[i].color,
                                radius: i == _touched ? 38 : 30,
                                showTitle: false,
                              ),
                          ],
                        ),
                      ),
                      IgnorePointer(
                        child: SizedBox(
                          width: 130,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selected?.name ?? 'Total dépensé',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _style(
                                  selected?.color ?? text.withValues(alpha: .7),
                                  16,
                                ),
                              ),
                              Text(
                                '${_fmt(selected?.amount ?? totalExpenses)} ar',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _style(text, 24),
                              ),
                              if (selected != null)
                                Text(
                                  _pct(selected.amount / totalExpenses),
                                  style: _style(text.withValues(alpha: .7), 15),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ---------------------------------------------------- Repères
          Row(
            children: [
              Expanded(
                child: _Insight(
                  color: text,
                  icon: Icons.local_fire_department_rounded,
                  label: 'Plus gros poste',
                  value: top.name,
                  caption: _pct(top.amount / totalExpenses),
                  accent: top.color,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Insight(
                  color: text,
                  icon: Icons.stacked_line_chart_rounded,
                  label: 'Dépense moyenne',
                  value: '${_fmt(average)} ar',
                  caption: '${expenses.length} dépenses',
                  accent: expenseColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Insight(
            color: text,
            icon: Icons.priority_high_rounded,
            label: 'Plus grosse dépense',
            value: '${_fmt(biggest)} ar',
            caption: '${_pct(biggest / totalExpenses)} du total',
            accent: expenseColor,
          ),
          const SizedBox(height: 14),

          // ---------------------------------------------------- Classement
          _Card(
            color: text,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Classement des catégories', style: _style(text, 20)),
                const SizedBox(height: 14),
                for (var i = 0; i < stats.length; i++) ...[
                  _CategoryRow(
                    rank: i + 1,
                    stat: stats[i],
                    ratio: stats[i].amount / totalExpenses,
                    textColor: text,
                    highlighted: i == _touched,
                    onTap: () =>
                        setState(() => _touched = _touched == i ? -1 : i),
                  ),
                  if (i != stats.length - 1) const SizedBox(height: 14),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

TextStyle _style(Color color, double size) => TextStyle(
  color: color,
  fontSize: size,
  fontWeight: FontWeight.normal,
  fontFamily: _font,
);

class _Card extends StatelessWidget {
  const _Card({required this.child, required this.color});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: color.withValues(alpha: .1)),
    ),
    child: child,
  );
}

class _Flow extends StatelessWidget {
  const _Flow({
    required this.label,
    required this.value,
    required this.color,
    required this.labelColor,
    required this.icon,
  });
  final String label;
  final String value;
  final Color color;
  final Color labelColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .15),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: color),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: _style(labelColor.withValues(alpha: .7), 14)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: _style(color, 19)),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Barre qui montre la part des dépenses par rapport aux revenus.
class _IncomeExpenseBar extends StatelessWidget {
  const _IncomeExpenseBar({
    required this.incomes,
    required this.expenses,
    required this.incomeColor,
    required this.expenseColor,
  });
  final double incomes;
  final double expenses;
  final Color incomeColor;
  final Color expenseColor;

  @override
  Widget build(BuildContext context) {
    final total = incomes + expenses;
    if (total <= 0) return const SizedBox.shrink();
    final incomeFlex = ((incomes / total) * 1000).round();
    final expenseFlex = 1000 - incomeFlex;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 12,
        child: Row(
          children: [
            if (incomeFlex > 0)
              Expanded(
                flex: incomeFlex,
                child: ColoredBox(color: incomeColor),
              ),
            if (incomeFlex > 0 && expenseFlex > 0) const SizedBox(width: 3),
            if (expenseFlex > 0)
              Expanded(
                flex: expenseFlex,
                child: ColoredBox(color: expenseColor),
              ),
          ],
        ),
      ),
    );
  }
}

class _Insight extends StatelessWidget {
  const _Insight({
    required this.color,
    required this.icon,
    required this.label,
    required this.value,
    required this.caption,
    required this.accent,
  });
  final Color color;
  final IconData icon;
  final String label;
  final String value;
  final String caption;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: color.withValues(alpha: .1)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style(color.withValues(alpha: .7), 14),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _style(color, 22),
        ),
        Text(caption, style: _style(color.withValues(alpha: .6), 14)),
      ],
    ),
  );
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.rank,
    required this.stat,
    required this.ratio,
    required this.textColor,
    required this.highlighted,
    required this.onTap,
  });
  final int rank;
  final _CategoryStat stat;
  final double ratio;
  final Color textColor;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: highlighted
            ? stat.color.withValues(alpha: .12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: stat.color.withValues(alpha: .2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  stat.name.isEmpty
                      ? '?'
                      : stat.name.characters.first.toUpperCase(),
                  style: _style(stat.color, 20),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stat.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _style(textColor, 18),
                    ),
                    Text(
                      '${stat.count} dépense${stat.count > 1 ? 's' : ''}',
                      style: _style(textColor.withValues(alpha: .6), 14),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${_fmt(stat.amount)} ar', style: _style(textColor, 18)),
                  Text(_pct(ratio), style: _style(stat.color, 14)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Stack(
              children: [
                Container(height: 8, color: textColor.withValues(alpha: .08)),
                FractionallySizedBox(
                  widthFactor: ratio.clamp(0.0, 1.0),
                  child: Container(height: 8, color: stat.color),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
