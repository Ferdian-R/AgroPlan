import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tombol "Masuk dengan Google" yang konsisten dipakai pada layar Login & Register.
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
    this.label = 'Masuk dengan Google',
  });

  final VoidCallback? onPressed;
  final bool isLoading;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const Expanded(child: Divider(color: Color(0xFFE0DDD5))),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'atau lanjutkan dengan',
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: const Color(0xFF6B7E76),
                ),
              ),
            ),
            const Expanded(child: Divider(color: Color(0xFFE0DDD5))),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton(
            onPressed: isLoading ? null : onPressed,
            style: OutlinedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1A2E26),
              side: const BorderSide(color: Color(0xFFD5D2C8), width: 1.2),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CustomPaint(painter: _GoogleLogoPainter()),
                ),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: GoogleFonts.inter(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1A2E26),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Ikon vektor sederhana logo huruf 'G' 4-warna Google agar tajam di semua ukuran layar.
class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.19;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Merah (atas)
    canvas.drawArc(rect, -math.pi * 0.80, math.pi * 0.62, false, arcPaint(const Color(0xFFEA4335)));
    // Kuning (kiri)
    canvas.drawArc(rect, math.pi * 0.80, math.pi * 0.40, false, arcPaint(const Color(0xFFFBBC05)));
    // Hijau (bawah)
    canvas.drawArc(rect, math.pi * 0.18, math.pi * 0.62, false, arcPaint(const Color(0xFF34A853)));
    // Biru (kanan)
    canvas.drawArc(rect, -math.pi * 0.02, math.pi * 0.25, false, arcPaint(const Color(0xFF4285F4)));

    // Batang horizontal huruf G (biru)
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.50,
        size.height * 0.41,
        size.width * 0.48,
        stroke,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
