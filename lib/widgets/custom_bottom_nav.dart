import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/colors.dart';

class CustomBottomNav extends StatelessWidget {
  const CustomBottomNav({
    super.key,
    required this.index,
    required this.onSelected,
    required this.dmBadge,
    required this.assignmentBadge,
    required this.announcementBadge,
    required this.pageController,
  });

  final int index;
  final ValueChanged<int> onSelected;
  final int dmBadge;
  final int assignmentBadge;
  final int announcementBadge;
  final PageController pageController;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark
        ? const Color(0xFF0B2B35)
        : const Color(0xFF004A55);
    final selectedText = isDark ? AppColors.offWhite : AppColors.ink;
    final unselectedText = isDark
        ? AppColors.mist.withValues(alpha: 0.84)
        : Colors.white.withValues(alpha: 0.9);

    final items = <_NavItemData>[
      const _NavItemData(
        label: 'Ana Sayfa',
        icon: Icons.home_rounded,
        badge: 0,
      ),
      _NavItemData(
        label: 'Sohbetler',
        icon: Icons.chat_bubble_rounded,
        badge: dmBadge,
      ),
      const _NavItemData(
        label: 'Program',
        icon: Icons.view_week_rounded,
        badge: 0,
      ),
      _NavItemData(
        label: 'Ödevler',
        icon: Icons.assignment_rounded,
        badge: assignmentBadge,
      ),
      _NavItemData(
        label: 'Duyurular',
        icon: Icons.campaign_rounded,
        badge: announcementBadge,
      ),
    ];

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: AnimatedBuilder(
        animation: pageController,
        builder: (context, _) {
          final rawPage = pageController.hasClients
              ? (pageController.page ?? index.toDouble())
              : index.toDouble();
          final page = rawPage.clamp(0.0, (items.length - 1).toDouble());
          final activeIndex = page.round().clamp(0, items.length - 1);
          final settleProgress = ((page - activeIndex).abs() * 2).clamp(
            0.0,
            1.0,
          );
          final isSettled = settleProgress < 0.08;

          return Container(
            height: 76,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isDark
                    ? const Color(0x40657D95)
                    : Colors.white.withValues(alpha: 0.18),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.22),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slotWidth = constraints.maxWidth / items.length;
                final minBubbleWidth = slotWidth * 0.9;
                final maxBubbleWidth = slotWidth * 1.5;
                final bubbleWidth =
                    lerpDouble(
                      maxBubbleWidth,
                      minBubbleWidth,
                      settleProgress,
                    ) ??
                    minBubbleWidth;
                var bubbleLeft =
                    (slotWidth * page) + ((slotWidth - bubbleWidth) / 2);
                bubbleLeft = bubbleLeft.clamp(
                  0.0,
                  constraints.maxWidth - bubbleWidth,
                );
                final bubbleRight = bubbleLeft + bubbleWidth;
                final bubbleCenter = bubbleLeft + (bubbleWidth / 2);
                final bubbleItem = items[activeIndex];
                final leftEdgeInfluence = (1.0 - page.clamp(0.0, 1.0));
                final rightEdgeInfluence = (page - (items.length - 2)).clamp(
                  0.0,
                  1.0,
                );
                final globalEdgeShift =
                    slotWidth * 0.18 * (leftEdgeInfluence - rightEdgeInfluence);

                return Stack(
                  children: [
                    Positioned(
                      left: bubbleLeft,
                      top: 0,
                      bottom: 0,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            width: bubbleWidth,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: isDark
                                    ? const [
                                        Color(0xCC2A3A54),
                                        Color(0xB824334A),
                                      ]
                                    : [
                                        Colors.white.withValues(alpha: 0.92),
                                        Colors.white.withValues(alpha: 0.7),
                                      ],
                              ),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: isDark
                                    ? const Color(0x668BA1B8)
                                    : Colors.white.withValues(alpha: 0.82),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isDark ? 0.18 : 0.11,
                                  ),
                                  blurRadius: 14,
                                  offset: const Offset(0, 6),
                                ),
                                BoxShadow(
                                  color: AppColors.teal.withValues(
                                    alpha: isDark ? 0.06 : 0.12,
                                  ),
                                  blurRadius: 22,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _NavIcon(
                                  icon: bubbleItem.icon,
                                  badge: bubbleItem.badge,
                                  color: selectedText,
                                  selected: true,
                                ),
                                if (isSettled) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    bubbleItem.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      height: 1,
                                      fontWeight: FontWeight.w700,
                                      color: selectedText,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: List.generate(items.length, (itemIndex) {
                        final item = items[itemIndex];
                        final selected = itemIndex == activeIndex;
                        final slotCenter = (itemIndex + 0.5) * slotWidth;
                        final slotLeft = itemIndex * slotWidth;
                        final slotRight = slotLeft + slotWidth;
                        final overlapWidth =
                            (slotRight < bubbleRight
                                ? slotRight
                                : bubbleRight) -
                            (slotLeft > bubbleLeft ? slotLeft : bubbleLeft);
                        final overlapRatio =
                            (overlapWidth <= 0 ? 0.0 : overlapWidth / slotWidth)
                                .clamp(0.0, 1.0);
                        final scale = selected
                            ? 1.0
                            : (0.9 - (0.12 * overlapRatio)).clamp(0.8, 0.9);
                        final direction = slotCenter >= bubbleCenter
                            ? 1.0
                            : -1.0;
                        final distanceFromActive = (itemIndex - page)
                            .abs()
                            .clamp(0.0, 4.0);
                        final edgeSpreadFactor =
                            (0.72 + (0.28 * (1 - (distanceFromActive / 4))));
                        final localShift = selected
                            ? 0.0
                            : direction * slotWidth * 0.52 * overlapRatio;
                        final edgeShift = selected
                            ? 0.0
                            : globalEdgeShift * edgeSpreadFactor;
                        final translateX = localShift + edgeShift;
                        final iconColor = selected
                            ? Colors.transparent
                            : unselectedText;
                        return Expanded(
                          child: Transform.translate(
                            offset: Offset(translateX, 0),
                            child: Transform.scale(
                              scale: scale,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => onSelected(itemIndex),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 8,
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        _NavIcon(
                                          icon: item.icon,
                                          badge: selected ? 0 : item.badge,
                                          color: iconColor,
                                          selected: false,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({
    required this.label,
    required this.icon,
    required this.badge,
  });

  final String label;
  final IconData icon;
  final int badge;
}

class _NavIcon extends StatelessWidget {
  const _NavIcon({
    required this.icon,
    required this.badge,
    required this.color,
    required this.selected,
  });

  final IconData icon;
  final int badge;
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final size = selected ? 25.0 : 22.0;
    if (badge <= 0) {
      return Icon(icon, size: size, color: color);
    }

    return Badge(
      label: Text('$badge'),
      child: Icon(icon, size: size, color: color),
    );
  }
}
