import 'package:flutter/material.dart';

// 회의 변환 상태 배지. completed(완료)/processing(변환 중)/failed(실패)/pending(미완료).
class StatusBadge extends StatelessWidget {
  final String statusLabel;
  final double fontSize;

  const StatusBadge({super.key, required this.statusLabel, this.fontSize = 11});

  static const _config = {
    'completed': (text: '완료', fg: Color(0xFF0F6E56), bg: Color(0xFFE1F5EE)),
    'processing': (text: '변환 중', fg: Color(0xFF378ADD), bg: Color(0xFFE6F1FB)),
    'failed': (text: '실패', fg: Color(0xFFA32D2D), bg: Color(0xFFFBE9E9)),
    'pending': (text: '미완료', fg: Color(0xFF757575), bg: Color(0xFFEEEEEE)),
  };

  @override
  Widget build(BuildContext context) {
    final c = _config[statusLabel] ?? _config['pending']!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(4)),
      child: Text(
        c.text,
        style: TextStyle(
          fontSize: fontSize,
          color: c.fg,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
