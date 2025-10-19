import 'package:flutter/material.dart';
import '../models/hoppus_calculation.dart';

class ResultDisplay extends StatelessWidget {
  final HoppusCalculation calculation;

  const ResultDisplay({
    super.key,
    required this.calculation,
  });

  @override
  Widget build(BuildContext context) {
    if (!calculation.hasResults) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Results',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.blue.shade800,
            ),
          ),
          const SizedBox(height: 16),
          _buildResultRow(
            'Length (Feet)',
            calculation.lengthFeet!.toStringAsFixed(0),
          ),
          const SizedBox(height: 8),
          _buildResultRow(
            'Circumference (Inches)',
            calculation.circumferenceInches!.toStringAsFixed(0),
          ),
          const SizedBox(height: 8),
          _buildResultRow(
            'Cubic Feet',
            calculation.cubicFeet!.toString(),
          ),
          const SizedBox(height: 8),
          _buildResultRow(
            'Inches',
            calculation.inches!.toString(),
          ),
        ],
      ),
    );
  }

  Widget _buildResultRow(String label, String value) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Text(
            '$label:',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}