import 'package:flutter/material.dart';
import '../models/load.dart';
import '../models/price_entry.dart';
import '../models/tree.dart';
import '../services/price_entry_service.dart';
import '../services/tree_service.dart';
import '../widgets/price_entry_card.dart';
import '../widgets/confirmation_dialog.dart';
import '../theme/app_theme.dart';
import 'price_entry_form_screen.dart';

class PricingScreen extends StatefulWidget {
  final Load load;

  const PricingScreen({super.key, required this.load});

  @override
  State<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends State<PricingScreen> {
  final _priceEntryService = PriceEntryService();
  final _treeService = TreeService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: _buildAppBar(),
      body: _buildBody(),
      floatingActionButton: _buildFAB(),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back, color: Colors.black87),
        onPressed: () => Navigator.pop(context),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Load Pricing',
            style: TextStyle(
              color: Colors.black87,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            widget.load.title,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return StreamBuilder<List<PriceEntry>>(
      stream: _priceEntryService.getPriceEntries(widget.load.id),
      builder: (context, priceSnapshot) {
        // 1. LOADING STATE
        if (priceSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        // 2. ERROR STATE
        if (priceSnapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 64,
                    color: Colors.red.shade300,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading pricing data',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    priceSnapshot.error.toString(),
                    style: TextStyle(color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        // 3. EMPTY STATE
        if (!priceSnapshot.hasData || priceSnapshot.data!.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.attach_money,
                    size: 80,
                    color: Colors.green.shade300,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'No Pricing Yet',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Add pricing for this load by tapping the + button below',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.grey.shade600,
                        ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        // 4. DATA STATE - Nest another StreamBuilder for trees
        final priceEntries = priceSnapshot.data!;

        return StreamBuilder<List<Tree>>(
          stream: _treeService.getTrees(widget.load.id),
          builder: (context, treeSnapshot) {
            if (!treeSnapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            final allTrees = treeSnapshot.data!;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                children: [
                  // Summary Card
                  _buildSummaryCard(priceEntries, allTrees),
                  const SizedBox(height: 16),

                  // Price Entry Cards
                  ...priceEntries.map((entry) {
                    final assignedTrees = allTrees
                        .where((tree) => entry.assignedTreeIds.contains(tree.id))
                        .toList();

                    return PriceEntryCard(
                      priceEntry: entry,
                      assignedTrees: assignedTrees,
                      onEdit: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PriceEntryFormScreen(
                              load: widget.load,
                              priceEntry: entry,
                            ),
                          ),
                        );
                      },
                      onDelete: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (context) => ConfirmationDialog(
                            title: 'Delete Price Entry',
                            message:
                                'Are you sure you want to delete pricing for ${entry.timberTypeName}? '
                                'This will unassign ${entry.assignedTreeIds.length} tree(s) but not delete them.',
                            confirmText: 'Delete',
                            confirmColor: Colors.red.shade700,
                          ),
                        );

                        if (confirmed == true) {
                          final scaffold = ScaffoldMessenger.of(context);
                          final result =
                              await _priceEntryService.deletePriceEntry(
                            loadId: widget.load.id,
                            priceEntryId: entry.id,
                          );

                          if (mounted) {
                            scaffold.showSnackBar(
                              SnackBar(
                                content: Text(result['message']),
                                backgroundColor: result['success']
                                    ? AppTheme.successColor
                                    : Colors.red,
                              ),
                            );
                          }
                        }
                      },
                    );
                  }),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSummaryCard(List<PriceEntry> priceEntries, List<Tree> allTrees) {
    // Calculate totals
    int pricedTreeCount = 0;
    int unpricedTreeCount = 0;
    double totalRevenue = 0.0;

    for (var tree in allTrees) {
      if (tree.priceEntryId != null) {
        pricedTreeCount++;

        // Find the price entry for this tree
        final priceEntry = priceEntries.firstWhere(
          (entry) => entry.id == tree.priceEntryId,
          orElse: () => priceEntries.first, // Fallback
        );

        // Calculate tree volume in decimal cubic feet
        final treeVolume = tree.cubicFeet + (tree.inches / 12);
        totalRevenue += treeVolume * priceEntry.pricePerUnit;
      } else {
        unpricedTreeCount++;
      }
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pricing Summary',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildSummaryRow(
              'Total revenue',
              'Rs. ${totalRevenue.toStringAsFixed(2)}',
              highlight: true,
            ),
            const SizedBox(height: 8),
            _buildSummaryRow(
              'Price entries',
              '${priceEntries.length}',
            ),
            const SizedBox(height: 8),
            _buildSummaryRow(
              'Priced trees',
              '$pricedTreeCount',
            ),
            const SizedBox(height: 8),
            _buildSummaryRow(
              'Unpriced trees',
              '$unpricedTreeCount',
              highlight: unpricedTreeCount > 0,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool highlight = false}) {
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
            fontWeight: FontWeight.bold,
            color: highlight ? AppTheme.primaryOrange : Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildFAB() {
    return FloatingActionButton(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PriceEntryFormScreen(load: widget.load),
          ),
        );
      },
      child: const Icon(Icons.add),
    );
  }
}
