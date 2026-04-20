import 'package:flutter/material.dart';

enum ClockButtonType { clockIn, clockOut, done }

class ClockButton extends StatelessWidget {
  final ClockButtonType type;
  final bool isLoading;
  final VoidCallback? onPressed;

  const ClockButton({
    super.key,
    required this.type,
    this.isLoading = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final config = _getConfig();

    return GestureDetector(
      onTap: isLoading || type == ClockButtonType.done ? null : onPressed,
      child: Container(
        width: 160,
        height: 160,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: config.gradientColors,
          ),
          boxShadow: [
            // Outer ring shadow
            BoxShadow(
              color: config.gradientColors.first.withValues(alpha: 0.25),
              blurRadius: 30,
              spreadRadius: 2,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap:
                isLoading || type == ClockButtonType.done ? null : onPressed,
            splashColor: Colors.white.withValues(alpha: 0.2),
            child: Center(
              child: isLoading
                  ? const SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 3,
                      ),
                    )
                  : Icon(config.icon, color: Colors.white, size: 48),
            ),
          ),
        ),
      ),
    );
  }

  _ButtonConfig _getConfig() {
    switch (type) {
      case ClockButtonType.clockIn:
        return _ButtonConfig(
          icon: Icons.login_rounded,
          gradientColors: [
            const Color(0xFF43A047),
            const Color(0xFF66BB6A),
          ],
        );
      case ClockButtonType.clockOut:
        return _ButtonConfig(
          icon: Icons.logout_rounded,
          gradientColors: [
            const Color(0xFFE53935),
            const Color(0xFFEF5350),
          ],
        );
      case ClockButtonType.done:
        return _ButtonConfig(
          icon: Icons.check_circle_outline_rounded,
          gradientColors: [
            Colors.grey.shade400,
            Colors.grey.shade500,
          ],
        );
    }
  }
}

class _ButtonConfig {
  final IconData icon;
  final List<Color> gradientColors;

  _ButtonConfig({
    required this.icon,
    required this.gradientColors,
  });
}
