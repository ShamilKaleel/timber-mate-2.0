import 'package:flutter/material.dart';
import '../models/price_entry.dart';
import '../models/tree.dart';
import '../theme/app_theme.dart';

class PriceEntryCard extends StatefulWidget {
  final PriceEntry priceEntry;
  final List<Tree> assignedTrees;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const PriceEntryCard({
    super.key,
    required this.priceEntry,
    required this.assignedTrees,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<PriceEntryCard> createState() => _PriceEntryCardState();
}

class _PriceEntryCardState extends State<PriceEntryCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: InkWell(
        onTap: () {
          setState(() {
            _isExpanded = !_isExpanded;
          });
        },
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with chevron icon
              _buildHeader(),

              const SizedBox(height: 12),

              // Summary data rows
              _buildSummaryRows(),

              // Expanded tree list (conditional)
              if (_isExpanded) ...[
                const Divider(height: 24),
                _buildTreeList(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        // Timber type name
        Expanded(
          child: Text(
            widget.priceEntry.timberTypeName,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),

        // Chevron icon
        AnimatedRotation(
          turns: _isExpanded ? 0.5 : 0,
          duration: const Duration(milliseconds: 200),
          child: Icon(
            Icons.keyboard_arrow_down,
            color: Colors.grey.shade600,
          ),
        ),

        const SizedBox(width: 8),

        // Popup menu
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, size: 20),
          onSelected: (value) {
            switch (value) {
              case 'edit':
                widget.onEdit();
                break;
              case 'delete':
                widget.onDelete();
                break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'edit',
              child: Row(
                children: [
                  Icon(Icons.edit, size: 20),
                  SizedBox(width: 12),
                  Text('Edit'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, size: 20, color: Colors.red),
                  SizedBox(width: 12),
                  Text('Delete', style: TextStyle(color: Colors.red)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSummaryRows() {
    // Calculate total volume from assigned trees
    int totalCubicFeet = 0;
    int totalInches = 0;

    for (var tree in widget.assignedTrees) {
      totalCubicFeet += tree.cubicFeet;
      totalInches += tree.inches;
    }

    // Convert excess inches to cubic feet (12 inches = 1 cubic foot)
    if (totalInches >= 12) {
      totalCubicFeet += totalInches ~/ 12;
      totalInches = totalInches % 12;
    }

    // Calculate decimal cubic feet for amount calculation
    final decimalCubicFeet = totalCubicFeet + (totalInches / 12);

    // Calculate total amount
    final totalAmount = decimalCubicFeet * widget.priceEntry.pricePerUnit;

    return Column(
      children: [
        _buildDataRow(
          'Price per cubic foot',
          'Rs. ${widget.priceEntry.pricePerUnit.toStringAsFixed(2)}',
        ),
        const SizedBox(height: 8),
        _buildDataRow(
          'Assigned trees',
          '${widget.assignedTrees.length} trees',
        ),
        const SizedBox(height: 8),
        _buildDataRow(
          'Total volume',
          '$totalCubicFeet ft³ $totalInches in',
        ),
        const SizedBox(height: 8),
        _buildDataRow(
          'Total amount',
          'Rs. ${totalAmount.toStringAsFixed(2)}',
          highlight: true,
        ),
      ],
    );
  }

  Widget _buildDataRow(String label, String value, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey.shade600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: highlight ? 16 : 14,
            fontWeight: highlight ? FontWeight.bold : FontWeight.w600,
            color: highlight ? AppTheme.primaryOrange : Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildTreeList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header
        Text(
          'Trees (${widget.assignedTrees.length})',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),

        // Tree cards
        ...widget.assignedTrees.asMap().entries.map((entry) {
          final index = entry.key;
          final tree = entry.value;

          return _buildTreeCard(tree, index + 1);
        }),
      ],
    );
  }

  Widget _buildTreeCard(Tree tree, int treeNumber) {
    return Container(
      margin: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10.0),
        child: Row(
          children: [
            // Tree number badge
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: Colors.green.shade600,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '$treeNumber',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Tree measurements
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Timber type
                  Text(
                    tree.timberTypeName,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),

                  // Measurements row
                  Row(
                    children: [
                      _buildMeasurement('L:', '${tree.length} ft'),
                      const SizedBox(width: 12),
                      _buildMeasurement('C:', '${tree.circumference} in'),
                      const SizedBox(width: 12),
                      _buildMeasurement('Vol:', tree.volumeString),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMeasurement(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(width: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
