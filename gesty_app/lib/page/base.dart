import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gesty_app/page/Stat/money_state.dart';
import 'package:gesty_app/page/calculate/calculatePage.dart';
import 'package:gesty_app/page/home/home.dart';
import 'package:gesty_app/page/money_box/money_box.dart';
import 'package:gesty_app/providers/app_provider.dart';
import 'package:gesty_app/widget/contain_icon_bar.dart';
import 'package:hugeicons/hugeicons.dart';

class BaseApp extends ConsumerStatefulWidget {
  const BaseApp({super.key});

  @override
  ConsumerState<BaseApp> createState() => _BaseAppState();
}

class _BaseAppState extends ConsumerState<BaseApp> {
  String pageName = 'home';

  static final List<({String name, IconData icon})> _tabs = [
    (name: 'home', icon: HugeIcons.strokeRoundedHome09),
    (name: 'money_state', icon: HugeIcons.strokeRoundedAnalytics01),
    (name: 'money_box', icon: HugeIcons.strokeRoundedPiggyBank),
    (name: 'calculate', icon: HugeIcons.strokeRoundedCalculate),
  ];

  Widget _page() {
    switch (pageName) {
      case 'home':
        return HomePage();
      case 'money_state':
        return MoneyStatePage();
      case 'money_box':
        return MoneyBox();
      case 'calculate':
        return CalculatePage();
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorApp = ref.watch(color_theme);
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: colorApp[1],
      body: SafeArea(
        child: Column(
          children: [
            // La page prend toute la place disponible AU-DESSUS du menu :
            // plus rien n'est caché derrière la barre.
            Expanded(child: _page()),

            // Le menu disparaît quand le clavier est ouvert.
            if (!keyboardOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Container(
                  width: 240,
                  height: 60,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: colorApp[2],
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: colorApp[4].withValues(alpha: .12),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .18),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _tabs.length; i++) ...[
                        // if (i > 0) const SizedBox(width: 0),
                        MyMenuBar(
                          nameRoute: _tabs[i].name,
                          selectedPageName: pageName,
                          icon: _tabs[i].icon,
                          onTap: () => setState(() => pageName = _tabs[i].name),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}