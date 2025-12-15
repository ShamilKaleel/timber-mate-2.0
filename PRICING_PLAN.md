# Pricing Feature Implementation Plan for Timber Mate

## Overview

Implement a pricing system that allows users to create price entries for completed loads, select trees by timber type using checkboxes, and track revenue. Pricing data is stored separately from trees, with denormalization for fast queries.

## Data Architecture

### Firestore Structure

```
loads/{loadId}/
├── trees/{treeId}
│   ├── (existing fields: timberTypeName, length, circumference, etc.)
│   └── priceEntryId: String? [NEW - denormalized for fast filtering]
│
└── price_entries/{priceEntryId} [NEW sub-collection]
    ├── timberTypeName: String [UNIQUE per load - only one price entry per timber type]
    ├── pricePerUnit: double (price per cubic foot)
    ├── assignedTreeIds: List<String>
    ├── createdAt: Timestamp
    └── updatedAt: Timestamp
```

### Key Design Decisions

1. **Denormalization**: Add `priceEntryId` field to Tree documents for fast "priced vs unpriced" queries
2. **Pricing Unit**: Price per cubic foot only (v1)
3. **Validation**:
   - Prevent trees from being assigned to multiple price entries
   - **Only ONE price entry per timber type per load** - prevents duplicate pricing
4. **Tree Deletion**: When tree is deleted, remove its ID from `assignedTreeIds` list (no recalculation stored)
5. **Name-based Relationship**: Store `timberTypeName` string (not ID) to match existing Tree pattern
6. **Calculate on Display**: Volume totals and amounts calculated in UI, not stored in Firestore

## Implementation Steps

### Phase 1: Foundation (Models & Services)

1. **Create PriceEntry Model** (`lib/models/price_entry.dart`)
   - Immutable class with fields: id, timberTypeName, pricePerUnit, assignedTreeIds, createdAt, updatedAt
   - `fromFirestore()` and `toFirestore()` serialization
   - `copyWith()` for immutable updates
   - **No stored calculated fields** - totals computed in UI from tree data

2. **Update Tree Model** (`lib/models/tree.dart`)
   - Add optional `priceEntryId: String?` field
   - Update `fromFirestore()` to handle missing field (null)
   - Update `toFirestore()` to include field
   - No data migration needed (null = unpriced)

3. **Create PriceEntryService** (`lib/services/price_entry_service.dart`)
   - Singleton pattern matching existing services
   - Methods:
     - `Stream<List<PriceEntry>> getPriceEntries(String loadId)`
     - `Future<Map<String, dynamic>> createPriceEntry({loadId, timberTypeName, pricePerUnit, treeIds})`
     - `Future<Map<String, dynamic>> updatePriceEntry({loadId, priceEntryId, pricePerUnit, treeIds})`
     - `Future<Map<String, dynamic>> deletePriceEntry({loadId, priceEntryId})`
     - `Future<Map<String, dynamic>> removeTreeFromPriceEntry({loadId, priceEntryId, treeId})` - **Remove single tree from price entry**
     - `Future<List<Tree>> getUnpricedTreesByType({loadId, timberTypeName})`
     - `Future<List<String>> getAvailableTimberTypes(String loadId)` - Get timber types without price entries
   - Validation:
     - Check trees aren't already priced
     - Price > 0
     - At least one tree selected
     - **Check timber type doesn't already have a price entry** (one price per type)
   - Use batched writes to update tree `priceEntryId` fields transactionally
   - **`removeTreeFromPriceEntry` clears `priceEntryId` from tree and removes from `assignedTreeIds` array**

4. **Update TreeService** (`lib/services/tree_service.dart`)
   - Modify `deleteTree()` to remove tree ID from price entry's `assignedTreeIds` list
   - No recalculation needed - UI computes totals on display

5. **Add Price Validation** (`lib/utils/validators.dart`)
   - `validatePrice(String? value)` - Ensure positive number
   - `validatePositiveNumber(String? value, String fieldName)` - Reusable validator

### Phase 2: Basic UI (Read-Only Display)

6. **Create PricingScreen** (`lib/screens/pricing_screen.dart`)
   - Display list of price entries using StreamBuilder
   - Show pricing summary card (total revenue calculated in real-time from all entries)
   - Calculate priced/unpriced tree counts dynamically
   - Floating action button to add new pricing
   - Navigation to form screen for create/edit
   - Only show timber types that don't have price entries yet

7. **Create PriceEntryCard** (`lib/widgets/price_entry_card.dart`)
   - Display timber type, price per unit, tree count (from `assignedTreeIds.length`)
   - **Calculate and show total volume and amount** by fetching trees and computing in real-time
   - Edit and delete action buttons
   - Optional: Expandable to show assigned tree details

8. **Update LoadViewScreen** (`lib/screens/load_view_screen.dart`)
   - Add "Pricing" button/tab to navigate to PricingScreen
   - Show pricing status indicator if load has pricing

### Phase 3: CRUD Operations

9. **Create PriceEntryFormScreen** (`lib/screens/price_entry_form_screen.dart`)
   - Dropdown to select timber type (filtered from load's trees)
   - Text input for price per cubic foot
   - Checklist of unpriced trees for selected timber type
   - Real-time volume preview (sum of selected trees)
   - Real-time total amount calculation (volume × price)
   - Save button (Create or Update based on mode)
   - Validation: All fields required, at least one tree selected

10. **Implement Tree Selection Checklist**
    - Query unpriced trees using `getUnpricedTreesByType()`
    - Display with checkboxes (tree number, measurements, volume)
    - Track selected tree IDs in form state
    - Update volume/amount preview on selection change

11. **Wire Up CRUD Operations**
    - Create: Call `createPriceEntry()`, show success message, navigate back
    - Update: Pre-populate form with existing data, call `updatePriceEntry()`
    - Delete: Show confirmation dialog, call `deletePriceEntry()`, update UI

### Phase 4: Polish & Testing

12. **Add Loading States**
    - Show CircularProgressIndicator during async operations
    - Disable form while submitting
    - Loading shimmer for tree list

13. **Error Handling**
    - Display snackbars for errors from service calls
    - Form validation feedback (red text for errors)
    - Handle edge cases (no trees available, all trees priced)

14. **Confirmation Dialogs**
    - Delete price entry: "This will unassign X trees. Continue?"
    - Navigate away from unsaved form: "Discard changes?"

15. **Testing**
    - Test creating price entry assigns trees correctly
    - Test deleting price entry clears tree `priceEntryId`
    - Test deleting priced tree updates price entry totals
    - Test validation (empty fields, no trees selected, already priced trees)

## User Workflow

1. User navigates to completed load → LoadViewScreen
2. User taps "Pricing" button → PricingScreen
3. User sees list of existing price entries + summary
4. User taps "Add Pricing" FAB → PriceEntryFormScreen
5. User selects timber type from dropdown (e.g., "Teak")
6. Form loads unpriced Teak trees as checklist
7. User enters price per cubic foot (e.g., $50)
8. User selects trees with checkboxes
9. Form shows real-time total: "5 trees, 12 ft³ 8 in, Total: $625.00"
10. User taps "Save" → Price entry created
11. User returns to PricingScreen → New entry appears in list
12. Repeat for other timber types in the load

## Critical Files

**New Files:**
- `lib/models/price_entry.dart` - PriceEntry model
- `lib/services/price_entry_service.dart` - Pricing service layer
- `lib/screens/pricing_screen.dart` - Main pricing screen
- `lib/screens/price_entry_form_screen.dart` - Create/edit form
- `lib/widgets/price_entry_card.dart` - Display widget

**Modified Files:**
- `lib/models/tree.dart` - Add `priceEntryId` field
- `lib/services/tree_service.dart` - Handle cascade updates
- `lib/screens/load_view_screen.dart` - Add pricing navigation
- `lib/utils/validators.dart` - Add price validation

## Validation Rules

**Create Price Entry:**
- Timber type selected (not empty)
- **Timber type must NOT already have a price entry** (enforce one price per type)
- Price > 0
- At least one tree selected
- All selected trees must be unpriced (`priceEntryId == null`)

**Update Price Entry:**
- Price > 0
- At least one tree selected
- Newly selected trees must be unpriced or already in this entry
- Cannot change timber type (or validate new type doesn't have price entry)

**Delete Price Entry:**
- Show confirmation with tree count
- Clear `priceEntryId` from all assigned trees
- Allow re-creating price entry for that timber type after deletion

## Edge Cases Handled

1. **Tree deletion**: When priced tree deleted, remove its ID from price entry's `assignedTreeIds` list (UI recalculates totals)
2. **All trees priced**: Form shows "No unpriced trees available" message
3. **Empty load**: Pricing screen shows empty state with guidance
4. **All timber types priced**: Disable "Add Pricing" button, show "All timber types have pricing"
5. **Concurrent edits**: Firestore batched writes ensure atomic updates
6. **Missing priceEntryId field**: Treated as null (unpriced) - no migration needed
7. **Duplicate timber type**: Validation prevents creating second price entry for same timber type

## Performance Optimizations

- Use StreamBuilder for reactive UI (no manual polling)
- Batch tree `priceEntryId` updates in single transaction
- Index `priceEntryId` field for fast unpriced tree queries
- Denormalize for read performance (accept write complexity)

## Future Enhancements (Out of Scope)

- Pricing history/audit trail
- Bulk pricing (auto-create for all timber types)
- PDF invoice generation
- Alternative pricing units (per tree, per load)
- Tiered pricing based on volume ranges
