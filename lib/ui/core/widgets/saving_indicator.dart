import 'package:flutter/material.dart';

class SavingIndicator extends StatelessWidget {
  const SavingIndicator({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
      SizedBox(width: 10),
      Text('Menyimpan...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
    ],
  );
}
