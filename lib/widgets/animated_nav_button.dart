import 'package:flutter/material.dart';

class AnimatedNavButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color? color;
  final Color? backgroundColor;

  const AnimatedNavButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.backgroundColor,
  });

  @override
  State<AnimatedNavButton> createState() => _AnimatedNavButtonState();
}

class _AnimatedNavButtonState extends State<AnimatedNavButton>
    with SingleTickerProviderStateMixin {
  double _scale = 1.0;

  void _doTap() async {
    setState(() => _scale = 0.95);
    await Future.delayed(const Duration(milliseconds: 80));
    setState(() => _scale = 1.0);
    widget.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final textColor =
        widget.color ??
        Theme.of(context).textTheme.bodyLarge?.color ??
        Colors.black;
    return GestureDetector(
      onTap: _doTap,
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 12.0),
          decoration: widget.backgroundColor != null
              ? BoxDecoration(
                  color: widget.backgroundColor,
                  borderRadius: BorderRadius.circular(10),
                )
              : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, color: textColor),
              const SizedBox(width: 8),
              Text(widget.label, style: TextStyle(color: textColor)),
            ],
          ),
        ),
      ),
    );
  }
}
