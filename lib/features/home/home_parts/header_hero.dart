part of '../home_screen.dart';

class _Header extends StatelessWidget {
  const _Header({
    required this.onMenu,
    required this.onAlerts,
    required this.alertDot,
  });

  final VoidCallback onMenu;
  final VoidCallback onAlerts;
  final bool alertDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 10, 3),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.outlineSoft)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Nabídka',
            onPressed: onMenu,
            icon: const Icon(Icons.menu_rounded, size: 28),
          ),
          const SizedBox(width: 2),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      text: 'HINKredience',
                      children: [
                        TextSpan(
                          text: '°',
                          style: TextStyle(color: AppColors.copper),
                        ),
                      ],
                    ),
                    semanticsLabel: 'HINKredience°',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 22,
                      fontFamily: homeEditorialSerif,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                Text(
                  'Moje kuchařka',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
          _RoundButton(
            tooltip: 'Upozornění a rodina',
            icon: Icons.notifications_none_rounded,
            onTap: onAlerts,
            dot: alertDot,
          ),
          const SizedBox(width: 8),
          const DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.cardRaised,
              shape: BoxShape.circle,
            ),
            child: SyncStatusButton(),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.dot = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.cardRaised,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 24, color: AppColors.text),
                if (dot)
                  Positioned(
                    top: 10,
                    right: 11,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: AppColors.copper,
                        shape: BoxShape.circle,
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

class _Hero extends StatelessWidget {
  const _Hero({
    required this.name,
    required this.search,
    required this.focus,
    required this.onChanged,
    required this.onClear,
  });

  final String name;
  final TextEditingController search;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            image: const DecorationImage(
              image: AssetImage('assets/images/hero.webp'),
              fit: BoxFit.cover,
              opacity: .34,
            ),
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.background,
                  AppColors.scrimMedium,
                  AppColors.scrimFaint,
                ],
                stops: [0, .48, 1],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.trim().isEmpty ? 'Ahoj' : 'Ahoj ${name.trim()}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.copperGold,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Co dnes vaříme?',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: AppText.scriptFamily,
                            color: AppColors.text,
                            fontSize: 37,
                            height: 1.18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const FractionallySizedBox(
                        widthFactor: .66,
                        child: CustomPaint(
                          painter: _Swoosh(),
                          child: SizedBox(height: 9),
                        ),
                      ),
                    ],
                  ),
                ),
                HinkulinHeroFigure(
                  size: hinkulinSize(
                    context,
                    base: 114,
                    widthShare: .28,
                    heightShare: .17,
                  ),
                ),
              ],
            ),
          ),
        ),
        ValueListenableBuilder(
          valueListenable: search,
          builder: (context, value, _) => TextField(
            controller: search,
            focusNode: focus,
            textInputAction: TextInputAction.search,
            onChanged: onChanged,
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: 'Hledat recept, surovinu nebo štítek…',
              hintStyle: const TextStyle(color: AppColors.textSecondary),
              filled: true,
              fillColor: AppColors.card,
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
              prefixIcon: const Padding(
                padding: EdgeInsets.only(left: 14, right: 8),
                child: Icon(Icons.search_rounded, size: 25),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 50),
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Vymazat hledání',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: onClear,
                    ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: const BorderSide(
                  color: AppColors.outline,
                  width: 1.3,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: const BorderSide(
                  color: AppColors.copper,
                  width: 1.6,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Swoosh extends CustomPainter {
  const _Swoosh();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .11, 6)
      ..quadraticBezierTo(size.width * .55, -3, size.width, 3)
      ..quadraticBezierTo(size.width * .48, 2, size.width * .11, 9)
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.copper);
  }

  @override
  bool shouldRepaint(_Swoosh oldDelegate) => false;
}
