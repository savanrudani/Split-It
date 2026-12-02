import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_svg_icon.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/fluid_split_painter.dart';
import '../../../core/widgets/month_year_nav.dart';
import '../../../core/widgets/shake_widget.dart';
import '../../../data/models/expense_category.dart';
import '../../../data/models/expense_model.dart';
import '../../../data/models/friend_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/firestore_service.dart';

class ExpenseTabScreen extends StatefulWidget {
  final UserModel user;
  final List<FriendModel> friends;
  final bool isActive;

  const ExpenseTabScreen({
    super.key,
    required this.user,
    this.friends = const [],
    this.isActive = true,
  });

  @override
  ExpenseTabScreenState createState() => ExpenseTabScreenState();
}

class ExpenseTabScreenState extends State<ExpenseTabScreen> with SingleTickerProviderStateMixin {
  bool handleBackPress() {
    if (_statCategoryFilter != null) {
      setState(() => _statCategoryFilter = null);
      return true;
    }
    if (_categoryFilter != null) {
      setState(() => _categoryFilter = null);
      return true;
    }
    if (_selectedExpense != null || _expandedExpenseId != null) {
      setState(() {
        _selectedExpense = null;
        _expandedExpenseId = null;
      });
      _splitController.reset();
      return true;
    }
    return false;
  }
  late int _selMonth;
  late int _selYear;
  String _activeTab = 'expense'; // 'expense' | 'statistics'

  // Add Expense inputs
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  String _addExpenseCategory = 'general';
  DateTime _selectedDate = DateTime.now();
  bool _savingExpense = false;
  String _expenseError = '';
  final _expenseNameShakeKey = GlobalKey<ShakeWidgetState>();
  final _expenseAmountShakeKey = GlobalKey<ShakeWidgetState>();

  String? _expandedExpenseId;
  ExpenseModel? _deleteTarget;
  ExpenseModel? _selectedExpense;
  bool _isDeleting = false;
  String? _categoryFilter; // Optional category filter in expense list
  String? _statCategoryFilter; // In-place category drill-down in statistics tab
  final ScrollController _expenseScrollController = ScrollController();

  late AnimationController _splitController;
  late Animation<double> _splitAnim;

  late Stream<List<ExpenseModel>> _expensesStream;
  late Stream<double> _yearlyTotalStream;
  late Stream<List<String>> _customCategoriesStream;

  void _updateStreams() {
    _expensesStream = FirestoreService.instance.myExpensesStream(widget.user.uid, _selMonth, _selYear);
    _yearlyTotalStream = FirestoreService.instance.yearlyExpenseTotalStream(widget.user.uid, _selYear);
    _customCategoriesStream = FirestoreService.instance.customCategoriesStream(widget.user.uid);
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selMonth = now.month - 1;
    _selYear = now.year;
    _updateStreams();

    _splitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
    );
    _splitAnim = CurvedAnimation(
      parent: _splitController,
      curve: Curves.linear,
      reverseCurve: Curves.easeInOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant ExpenseTabScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      if (_selectedExpense != null ||
          _expandedExpenseId != null ||
          _splitController.value > 0 ||
          _statCategoryFilter != null ||
          _categoryFilter != null) {
        setState(() {
          _selectedExpense = null;
          _expandedExpenseId = null;
          _statCategoryFilter = null;
          _categoryFilter = null;
        });
        _splitController.reset();
      }
    }
    if (oldWidget.user.uid != widget.user.uid || oldWidget.friends.length != widget.friends.length) {
      _updateStreams();
    }
  }

  @override
  void dispose() {
    _splitController.dispose();
    _expenseScrollController.dispose();
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final padding = MediaQuery.of(context).padding;

    return PopScope(
      canPop: !widget.isActive ||
          (_statCategoryFilter == null &&
              _categoryFilter == null &&
              _selectedExpense == null &&
              _expandedExpenseId == null),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_statCategoryFilter != null) {
          setState(() => _statCategoryFilter = null);
        } else if (_categoryFilter != null) {
          setState(() => _categoryFilter = null);
        } else if (_selectedExpense != null || _expandedExpenseId != null) {
          setState(() {
            _selectedExpense = null;
            _expandedExpenseId = null;
          });
          _splitController.reset();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: isDark ? AppColors.bgDark : const Color(0xFFF7F7F8),
        body: SafeArea(
          bottom: false,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              if (_selectedExpense != null || _expandedExpenseId != null || _splitController.value > 0) {
                setState(() {
                  _selectedExpense = null;
                  _expandedExpenseId = null;
                });
                _splitController.reverse();
              }
            },
            child: Stack(
              children: [
                Column(
                  children: [
                    // ── Sticky Header ──────────────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Expense',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.textDark : const Color(0xFF111113),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Month + Year Navigator
                          MonthYearNav(
                            month: _selMonth,
                            year: _selYear,
                            onMonthChanged: (m) => setState(() {
                              _selMonth = m;
                              _categoryFilter = null;
                              _statCategoryFilter = null;
                              _selectedExpense = null;
                              _expandedExpenseId = null;
                              _splitController.reset();
                              _updateStreams();
                            }),
                            onYearChanged: (y) => setState(() {
                              _selYear = y;
                              _categoryFilter = null;
                              _statCategoryFilter = null;
                              _selectedExpense = null;
                              _expandedExpenseId = null;
                              _splitController.reset();
                              _updateStreams();
                            }),
                          ),
                          const SizedBox(height: 8),

                          // Two-Way Toggle: Expenses | Statistics
                          _buildToggleSwitch(isDark),
                        ],
                      ),
                    ),

                    // ── Tab Content ───────────────────────────────────────────
                    Expanded(
                      child: StreamBuilder<List<ExpenseModel>>(
                        stream: _expensesStream,
                        builder: (context, expSnapshot) {
                          if (expSnapshot.connectionState == ConnectionState.waiting && !expSnapshot.hasData) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          final expenses = expSnapshot.data ?? [];
                          return _activeTab == 'expense'
                              ? _buildExpenseContent(expenses, isDark)
                              : _buildStatisticsContent(expenses, isDark);
                        },
                      ),
                    ),
                  ],
                ),

                // ── Floating Action Buttons (Expenses tab) ───────────────────
                if (_activeTab == 'expense')
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: (padding.bottom > 0 ? padding.bottom + 6 : 10) + 64 + 8,
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _splitAnim,
                        builder: (context, _) {
                          final t = _splitAnim.value;
                          const currentHeight = 44.0;
                          final leftColor = isDark ? Colors.white : Colors.black;
                          const rightColor = AppColors.brandRed;

                          double currentWidth;
                          double currentGap = 0.0;
                          double pillW = 120.0;

                          if (t < 0.60) {
                            // Phase 1: Clay Stretch (stretches horizontally, hourglass neck thins)
                            final stretchT = (t / 0.60).clamp(0.0, 1.0);
                            final stretchFactor = pow(stretchT, 1.35).toDouble();
                            currentWidth = 172.0 + (264.0 - 172.0) * stretchFactor;
                            pillW = currentWidth / 2;
                            currentGap = 0.0;
                          } else {
                            // Phase 2: Snap & Elastic Bounce (bounces far apart, then settles)
                            final snapT = ((t - 0.60) / 0.40).clamp(0.0, 1.0);
                            // Damped spring oscillation that settles at 1.0
                            const damping = 5.2;
                            const freq = 11.5;
                            final settleT = 1.0 - exp(-damping * snapT) * cos(freq * snapT);
                            // Elastic bounce pulse that shoots far apart then rebounds back
                            final bouncePulse = sin(snapT * pi) * exp(-4.2 * snapT);

                            currentGap = 12.0 * settleT + 22.0 * bouncePulse;
                            pillW = 120.0 + 5.0 * (1.0 - settleT);
                            currentWidth = pillW * 2 + currentGap;
                          }

                          return SizedBox(
                            width: currentWidth,
                            height: currentHeight,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // 1. Fluid Custom Background Painter (Clay Stretch & Elastic Snap-Bounce)
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: FluidSplitPainter(
                                      progress: t,
                                      isDark: isDark,
                                      leftColor: leftColor,
                                      rightColor: rightColor,
                                      pillWidth: pillW,
                                      gap: currentGap,
                                    ),
                                  ),
                                ),

                                // 2. Single Button (+ EXPENSE) Content (Clay Stretching state)
                                if (t < 0.35)
                                  Opacity(
                                    opacity: (1.0 - t * 2.8).clamp(0.0, 1.0),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        AppSvgIcon('add', size: 16, forceDark: !isDark),
                                        const SizedBox(width: 6),
                                        Text(
                                          'EXPENSE',
                                          style: TextStyle(
                                            color: isDark ? Colors.black : Colors.white,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 13,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                // 3. Two Pills Content (EDIT & DELETE)
                                if (t > 0.30)
                                  Opacity(
                                    opacity: ((t - 0.30) / 0.45).clamp(0.0, 1.0),
                                    child: Row(
                                      children: [
                                        // Left: EDIT
                                        SizedBox(
                                          width: pillW,
                                          child: Center(
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                AppSvgIcon('edit', size: 15, forceDark: !isDark),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'EDIT',
                                                  style: TextStyle(
                                                    color: isDark ? Colors.black : Colors.white,
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 12.5,
                                                    letterSpacing: 0.8,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),

                                        // Expanding bouncing gap
                                        SizedBox(width: currentGap),

                                        // Right: DELETE
                                        SizedBox(
                                          width: pillW,
                                          child: const Center(
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Text('🗑️', style: TextStyle(fontSize: 14)),
                                                SizedBox(width: 5),
                                                Text(
                                                  'DELETE',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 12.5,
                                                    letterSpacing: 0.8,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                // 4. Interactive Hit Region
                                Positioned.fill(
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(22),
                                      onTapUp: (details) {
                                        if (t < 0.4) {
                                          HapticFeedback.lightImpact();
                                          setState(() {
                                            _selectedExpense = null;
                                            _expandedExpenseId = null;
                                          });
                                          _openAddExpenseDialog(isDark);
                                        } else {
                                          final isLeft = details.localPosition.dx < (currentWidth / 2);
                                          HapticFeedback.mediumImpact();
                                          if (isLeft) {
                                            final exp = _selectedExpense;
                                            setState(() => _selectedExpense = null);
                                            _splitController.reverse();
                                            if (exp != null) {
                                              _openEditExpenseSheet(exp, isDark);
                                            }
                                          } else {
                                            setState(() {
                                              _deleteTarget = _selectedExpense;
                                              _selectedExpense = null;
                                            });
                                            _splitController.reverse();
                                          }
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),


                // ── Delete Confirmation Dialog ──────────────────────────────
                if (_deleteTarget != null)
                  ConfirmDialog(
                    iconEmoji: '🗑️',
                    title: 'Delete Expense?',
                    subtitle: 'Are you sure you want to delete "${_deleteTarget!.displayName}"?',
                    cancelText: 'Cancel',
                    confirmText: 'Delete',
                    isDanger: true,
                    isLoading: _isDeleting,
                    onCancel: () => setState(() => _deleteTarget = null),
                    onConfirm: () async {
                      if (_isDeleting) return;
                      setState(() => _isDeleting = true);
                      try {
                        final target = _deleteTarget!;
                        if (target.isCustom) {
                          await FirestoreService.instance.deleteCustomExpense(target.id);
                        } else {
                          await FirestoreService.instance.hideSplitExpense(target.id, widget.user.uid);
                        }
                        if (mounted) setState(() => _deleteTarget = null);
                      } finally {
                        if (mounted) setState(() => _isDeleting = false);
                      }
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildToggleSwitch(bool isDark) {
    final isExpense = _activeTab == 'expense';

    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E24) : const Color(0xFFE5E5EB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF2C2C36) : const Color(0xFFD6D6DC),
          width: 1.0,
        ),
      ),
      padding: const EdgeInsets.all(3.5),
      child: Stack(
        children: [
          // Sliding indicator pill
          AnimatedAlign(
            alignment: isExpense ? Alignment.centerLeft : Alignment.centerRight,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOutCubic,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(
                height: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white : const Color(0xFF111113),
                  borderRadius: BorderRadius.circular(10.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Clickable tabs with high-contrast, clean white text
          Row(
            children: [
              // Expenses Tab
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (_activeTab != 'expense') {
                      setState(() {
                        _activeTab = 'expense';
                        _statCategoryFilter = null;
                        _selectedExpense = null;
                        _expandedExpenseId = null;
                        _splitController.reset();
                      });
                    }
                  },
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isExpense ? FontWeight.w800 : FontWeight.w700,
                        color: isExpense
                            ? (isDark ? const Color(0xFF111113) : Colors.white)
                            : (isDark ? const Color(0xFFDDDDDD) : const Color(0xFF444444)),
                      ),
                      child: const Text('Expenses'),
                    ),
                  ),
                ),
              ),

              // Statistics Tab
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (_activeTab != 'statistics') {
                      setState(() {
                        _activeTab = 'statistics';
                        _statCategoryFilter = null;
                        _selectedExpense = null;
                        _expandedExpenseId = null;
                        _splitController.reset();
                      });
                    }
                  },
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: !isExpense ? FontWeight.w800 : FontWeight.w700,
                        color: !isExpense
                            ? (isDark ? const Color(0xFF111113) : Colors.white)
                            : (isDark ? const Color(0xFFDDDDDD) : const Color(0xFF444444)),
                      ),
                      child: const Text('Statistics'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Expenses Content (Clean List ONLY - no monthly/yearly cards) ───────────
  Widget _buildExpenseContent(List<ExpenseModel> allExpenses, bool isDark) {
    final expenses = _categoryFilter == null
        ? allExpenses
        : allExpenses.where((e) {
            if (_categoryFilter == 'uncategorized') {
              return e.category.trim().isEmpty || e.category.toLowerCase() == 'uncategorized';
            }
            return e.category.toLowerCase() == _categoryFilter!.toLowerCase();
          }).toList();

    return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            if (_selectedExpense != null || _expandedExpenseId != null || _splitController.value > 0) {
              setState(() {
                _selectedExpense = null;
                _expandedExpenseId = null;
              });
              _splitController.reverse();
            }
          },
          child: Column(
            children: [
              // Active category filter banner (if filtered from Statistics or user)
              if (_categoryFilter != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF222228) : const Color(0xFFEBEBF0),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Filter: ${ExpenseCategory.find(_categoryFilter).name}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => setState(() => _categoryFilter = null),
                              child: const Icon(Icons.close, size: 14),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${expenses.length} ${expenses.length == 1 ? 'expense' : 'expenses'}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF888888)),
                      ),
                    ],
                  ),
                ),
              ],

              // ── Expenses List ─────────────────────────────────────────────
              Expanded(
                child: expenses.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const AppSvgIcon('receipt', size: 56),
                            const SizedBox(height: 12),
                            Text(
                              _categoryFilter != null
                                  ? 'No expenses in this category.'
                                  : 'No expenses for ${kMonthsFull[_selMonth]} $_selYear.',
                              style: const TextStyle(fontSize: 14, color: Color(0xFF888888)),
                            ),
                            if (_categoryFilter != null) ...[
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () => setState(() => _categoryFilter = null),
                                child: const Text('Clear Filter'),
                              ),
                            ],
                          ],
                        ),
                      )
                    : ListView.builder(
                        key: const PageStorageKey('my_expenses_list_view'),
                        controller: _expenseScrollController,
                        padding: const EdgeInsets.only(left: 16, right: 16, bottom: 220),
                        itemCount: expenses.length,
                        itemBuilder: (context, index) {
                          final e = expenses[index];
                          final isExpanded = _expandedExpenseId == e.id;
                          final isSelected = _selectedExpense?.id == e.id;

                          // ── Category State ────────────────────────────────
                          final isCategorized = e.category.trim().isNotEmpty &&
                              e.category.toLowerCase() != 'uncategorized';
                          final cat = ExpenseCategory.find(e.category);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? (isDark ? const Color(0xFF2A1515) : const Color(0xFFFFF1F1))
                                  : (isDark ? const Color(0xFF161618) : Colors.white),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFFE53935)
                                    : (isDark ? const Color(0xFF222228) : Colors.transparent),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                                  blurRadius: 10,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                if (_selectedExpense != null) {
                                  setState(() => _selectedExpense = null);
                                  _splitController.reverse();
                                  return;
                                }
                                setState(() {
                                  _expandedExpenseId = isExpanded ? null : e.id;
                                });
                              },
                              onLongPress: () {
                                HapticFeedback.mediumImpact();
                                setState(() {
                                  _selectedExpense = (_selectedExpense?.id == e.id) ? null : e;
                                });
                                if (_selectedExpense != null) {
                                  _splitController.forward();
                                } else {
                                  _splitController.reverse();
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        // Leading Icon: Category emoji if categorized, themed receipt icon if uncategorized
                                        Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: isCategorized
                                                ? cat.color.withValues(alpha: isDark ? 0.20 : 0.12)
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.circular(11),
                                            border: isCategorized
                                                ? Border.all(
                                                    color: cat.color.withValues(alpha: isDark ? 0.35 : 0.25),
                                                    width: 1,
                                                  )
                                                : null,
                                          ),
                                          alignment: Alignment.center,
                                          child: isCategorized
                                              ? Image.asset(
                                                  cat.getAsset(isDark),
                                                  width: 22,
                                                  height: 22,
                                                  fit: BoxFit.contain,
                                                )
                                              : const AppSvgIcon('receipt', size: 27),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                // Display Name (uses personal customName if set)
                                                Text(
                                                  e.displayName.isNotEmpty ? e.displayName : 'Expense',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                    color: isDark ? Colors.white : const Color(0xFF111113),
                                                  ),
                                                ),

                                                // If personalized name on group split, show original name as reference
                                                if (e.customName.isNotEmpty && !e.isCustom && e.customName.trim().toLowerCase() != e.splitName.trim().toLowerCase()) ...[
                                                  const SizedBox(height: 1),
                                                  Text(
                                                    'Split: ${e.splitName}',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontStyle: FontStyle.italic,
                                                      color: isDark ? const Color(0xFF888888) : const Color(0xFF777777),
                                                    ),
                                                  ),
                                                ],

                                                const SizedBox(height: 1),
                                                Text(
                                                  e.isCustom
                                                      ? 'Manual'
                                                      : (e.createdByName.isNotEmpty ? 'by ${e.createdByName}' : 'by Unknown'),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                    color: Color(0xFF888888),
                                                  ),
                                                ),
                                                if (e.createdAt != null) ...[
                                                  const SizedBox(height: 1),
                                                  Text(
                                                    Formatters.formatDate(e.createdAt),
                                                    maxLines: 1,
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: isDark ? const Color(0xFF777777) : const Color(0xFF999999),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                          ),
                                        ),

                                        // Amount & Category Tag
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  '₹${e.myShare.toStringAsFixed(2)}',
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                    color: isDark ? Colors.white : Colors.black,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(
                                                  isExpanded ? Icons.expand_less : Icons.chevron_right,
                                                  size: 16,
                                                  color: const Color(0xFF888888),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            if (isCategorized)
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: cat.color.withValues(alpha: isDark ? 0.2 : 0.12),
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Image.asset(
                                                      cat.getAsset(isDark),
                                                      width: 11,
                                                      height: 11,
                                                      fit: BoxFit.contain,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      cat.name,
                                                      style: TextStyle(
                                                        fontSize: 9.5,
                                                        fontWeight: FontWeight.w700,
                                                        color: isDark ? cat.color.withValues(alpha: 0.95) : cat.color,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              )
                                            else
                                              GestureDetector(
                                                behavior: HitTestBehavior.opaque,
                                                onTap: () => _openCategoryPickerSheet(e, isDark),
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                                                    decoration: BoxDecoration(
                                                      color: isDark ? const Color(0xFF281316) : const Color(0xFFFFF0F2),
                                                      borderRadius: BorderRadius.circular(7),
                                                      border: Border.all(
                                                        color: AppColors.brandRed,
                                                        width: 1.1,
                                                      ),
                                                    ),
                                                    child: const Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Icon(Icons.label_outline_rounded, size: 11.5, color: AppColors.brandRed),
                                                        SizedBox(width: 4),
                                                        Text(
                                                          'Set Category',
                                                          style: TextStyle(
                                                            fontSize: 10.5,
                                                            fontWeight: FontWeight.w700,
                                                            color: AppColors.brandRed,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),

                                    // ── Expanded Details ──────────────────────────
                                    if (isExpanded) ...[
                                      const SizedBox(height: 10),
                                      const Divider(height: 1),
                                      const SizedBox(height: 8),
                                      if (e.note.isNotEmpty) ...[
                                        _buildDetailRow('📌 Note', e.note, isDark),
                                        const SizedBox(height: 6),
                                      ],
                                      if (!e.isCustom && e.total > 0) ...[
                                        _buildDetailRow('💰 Total bill', '₹${e.total.toStringAsFixed(2)}', isDark),
                                        const SizedBox(height: 6),
                                      ],
                                      _buildDetailRow('My share', '₹${e.myShare.toStringAsFixed(2)}', isDark, isHighlight: true),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Category',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: isDark ? const Color(0xFFAAAAAA) : const Color(0xFF777777),
                                            ),
                                          ),
                                          GestureDetector(
                                            onTap: () => _openCategoryPickerSheet(e, isDark),
                                            child: isCategorized
                                                ? Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Image.asset(
                                                        cat.getAsset(isDark),
                                                        width: 14,
                                                        height: 14,
                                                        fit: BoxFit.contain,
                                                      ),
                                                      const SizedBox(width: 5),
                                                      Text(
                                                        cat.name,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w700,
                                                          color: isDark ? Colors.white : Colors.black87,
                                                        ),
                                                      ),
                                                    ],
                                                  )
                                                : const Text(
                                                    'Uncategorized',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w700,
                                                      color: AppColors.negativeRed,
                                                    ),
                                                  ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
  }

  // ── Statistics Content ──────────────────────────────────────────────────────
  Widget _buildStatisticsContent(List<ExpenseModel> expenses, bool isDark) {
    if (_statCategoryFilter != null) {
      return _buildStatisticsCategoryDrillDown(expenses, isDark);
    }
    try {
      final monthTotal = expenses.fold(0.0, (acc, e) => acc + e.myShare);

          // Group expenses by category
          final Map<String, double> categoryTotals = {};
          final Map<String, int> categoryCounts = {};
          double uncategorizedTotal = 0.0;
          int uncategorizedCount = 0;

          for (final e in expenses) {
            final catName = e.category.trim();
            final isUncat = catName.isEmpty || catName.toLowerCase() == 'uncategorized';
            if (isUncat) {
              uncategorizedTotal += e.myShare;
              uncategorizedCount++;
              categoryTotals['uncategorized'] = (categoryTotals['uncategorized'] ?? 0.0) + e.myShare;
              categoryCounts['uncategorized'] = (categoryCounts['uncategorized'] ?? 0) + 1;
            } else {
              // Normalize both category IDs (from splits, e.g. 'food') and names (from manual expenses, e.g. 'Food & Dining')
              final canonicalKey = ExpenseCategory.find(catName).id;
              categoryTotals[canonicalKey] = (categoryTotals[canonicalKey] ?? 0.0) + e.myShare;
              categoryCounts[canonicalKey] = (categoryCounts[canonicalKey] ?? 0) + 1;
            }
          }

          final sortedCategoryKeys = categoryTotals.keys.toList()
            ..sort((a, b) => (categoryTotals[b] ?? 0).compareTo(categoryTotals[a] ?? 0));

          final monthName = (_selMonth >= 0 && _selMonth < kMonthsFull.length)
              ? kMonthsFull[_selMonth]
              : 'Month';

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 140),
            children: [
              // ── Top Spending Summary Card (Month Total | Divider | Year Total) ──
              StreamBuilder<double>(
                stream: _yearlyTotalStream,
                builder: (context, yearSnap) {
                  final yearTotal = yearSnap.data ?? 0.0;

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF161618) : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: const Border(
                        left: BorderSide(color: AppColors.brandRed, width: 4),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            // Month Total
                            Expanded(
                              child: Column(
                                children: [
                                  const Text(
                                    'Month Total',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF888888),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '₹${monthTotal.toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${kMonthsShort[_selMonth]} $_selYear',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isDark ? const Color(0xFFAAAAAA) : const Color(0xFF666666),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Divider
                            Container(
                              width: 1,
                              height: 44,
                              color: isDark ? const Color(0xFF24242A) : const Color(0xFFEBEBF0),
                            ),

                            // Year Total (visible enough, no date icon)
                            Expanded(
                              child: Column(
                                children: [
                                  const Text(
                                    'Year Total',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF888888),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '₹${yearTotal.toStringAsFixed(2)}',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Year $_selYear',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isDark ? const Color(0xFFAAAAAA) : const Color(0xFF666666),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),
                        Divider(height: 1, color: isDark ? const Color(0xFF24242A) : const Color(0xFFEBEBF0)),
                        const SizedBox(height: 10),

                        // Expense count with Receipt icon
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const AppSvgIcon('receipt', size: 14),
                            const SizedBox(width: 6),
                            Text(
                              '${expenses.length} ${expenses.length == 1 ? 'expense' : 'expenses'} recorded',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white70 : const Color(0xFF555555),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),

              // ── Uncategorized Card (Premium Action Card) ───────────────────
              if (uncategorizedTotal > 0) ...[
                const SizedBox(height: 12),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () {
                      setState(() {
                        _statCategoryFilter = 'uncategorized';
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E1618) : const Color(0xFFFFF4F5),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? AppColors.brandRed.withValues(alpha: 0.35) : AppColors.brandRed.withValues(alpha: 0.20),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.brandRed.withValues(alpha: 0.20)
                                  : AppColors.brandRed.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Image.asset(
                              ExpenseCategory.uncategorized.getAsset(isDark),
                              width: 20,
                              height: 20,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '$uncategorizedCount ${uncategorizedCount == 1 ? 'expense' : 'expenses'} uncategorized',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white : const Color(0xFF111113),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '₹${uncategorizedTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.brandRed,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: isDark ? Colors.white38 : Colors.black38,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // ── Category Breakdown List ─────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Category Breakdown',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF111113),
                    ),
                  ),
                  Text(
                    '${sortedCategoryKeys.length} categories',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF888888)),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (expenses.isEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  alignment: Alignment.center,
                  child: Text(
                    'No expenses recorded in $monthName $_selYear.',
                    style: const TextStyle(fontSize: 13, color: Color(0xFF888888)),
                  ),
                ),
              ] else ...[
                ...sortedCategoryKeys.map((catKey) {
                  final amt = categoryTotals[catKey] ?? 0;
                  final count = categoryCounts[catKey] ?? 0;
                  final pct = monthTotal > 0 ? (amt / monthTotal * 100).round() : 0;
                  final cat = ExpenseCategory.find(catKey);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF161618) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark ? const Color(0xFF24242A) : const Color(0xFFEBEBEF),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(15),
                        onTap: () {
                          setState(() {
                            _statCategoryFilter = catKey;
                          });
                        },
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Full-height left block for category icon
                              Container(
                                width: 56,
                                decoration: BoxDecoration(
                                  color: catKey == 'uncategorized'
                                      ? (isDark ? const Color(0xFF222228) : const Color(0xFFF3F4F6))
                                      : cat.color.withValues(alpha: isDark ? 0.22 : 0.12),
                                ),
                                alignment: Alignment.center,
                                child: Image.asset(
                                  cat.getAsset(isDark),
                                  width: 32,
                                  height: 32,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              cat.name,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: catKey == 'uncategorized'
                                                    ? AppColors.negativeRed
                                                    : (isDark ? Colors.white : const Color(0xFF111113)),
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '$count ${count == 1 ? 'expense' : 'expenses'} · $pct%',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF888888),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '₹${amt.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: isDark ? Colors.white : Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ],
          );
        } catch (e, st) {
          debugPrint('STATISTICS_ERROR: $e\n$st');
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Statistics error:\n$e\n\n$st',
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          );
        }
  }

  // ── Statistics In-Place Category Drill-Down ─────────────────────────────────
  Widget _buildStatisticsCategoryDrillDown(List<ExpenseModel> allExpenses, bool isDark) {
    final filterKey = _statCategoryFilter!;
    final isUncat = filterKey.toLowerCase() == 'uncategorized';
    final cat = isUncat ? ExpenseCategory.uncategorized : ExpenseCategory.find(filterKey);

    final catExpenses = allExpenses.where((e) {
      final c = e.category.trim();
      if (isUncat) {
        return c.isEmpty || c.toLowerCase() == 'uncategorized';
      }
      return c.toLowerCase() == cat.name.toLowerCase() ||
          c.toLowerCase() == cat.id.toLowerCase() ||
          ExpenseCategory.find(c).id.toLowerCase() == cat.id.toLowerCase();
    }).toList();

    final catTotal = catExpenses.fold(0.0, (acc, e) => acc + e.myShare);
    final monthName = (_selMonth >= 0 && _selMonth < kMonthsFull.length) ? kMonthsFull[_selMonth] : 'Month';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 140),
      children: [
        // Navigation Header: Back button + Category name + Category Total
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _statCategoryFilter = null),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 16,
                      color: isDark ? Colors.white : const Color(0xFF111113),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      cat.name,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF111113),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Text(
              '₹${catTotal.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (catExpenses.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 36),
            alignment: Alignment.center,
            child: Text(
              'No expenses recorded in $monthName $_selYear.',
              style: TextStyle(fontSize: 13, color: isDark ? Colors.white38 : Colors.black38),
            ),
          )
        else
          ...catExpenses.map((e) {
            final isCategorized = e.category.trim().isNotEmpty &&
                e.category.toLowerCase() != 'uncategorized';
            final itemCat = isCategorized ? ExpenseCategory.find(e.category) : ExpenseCategory.uncategorized;

            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF161618) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF24242A) : const Color(0xFFEBEBEF),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isCategorized
                            ? itemCat.color.withValues(alpha: isDark ? 0.20 : 0.12)
                            : (isDark ? const Color(0xFF222228) : const Color(0xFFF3F4F6)),
                        borderRadius: BorderRadius.circular(11),
                        border: isCategorized
                            ? Border.all(
                                color: itemCat.color.withValues(alpha: isDark ? 0.35 : 0.25),
                                width: 1,
                              )
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Image.asset(
                        itemCat.getAsset(isDark),
                        width: 22,
                        height: 22,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.displayName.isNotEmpty ? e.displayName : 'Expense',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : const Color(0xFF111113),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            e.isCustom ? 'Personal' : (e.createdByName.isNotEmpty ? 'by ${e.createdByName}' : 'Group Split'),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF888888),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (e.createdAt != null) ...[
                            const SizedBox(height: 1),
                            Text(
                              Formatters.formatDate(e.createdAt),
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFFAAAAAA),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${e.myShare.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : Colors.black,
                          ),
                        ),
                        if (!isCategorized) ...[
                          const SizedBox(height: 3),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _openCategoryPickerSheet(e, isDark),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF281316) : const Color(0xFFFFF0F2),
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: AppColors.brandRed,
                                    width: 1.1,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.label_outline_rounded, size: 11.5, color: AppColors.brandRed),
                                    SizedBox(width: 4),
                                    Text(
                                      'Set Category',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brandRed,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ] else if (!e.isCustom && e.total > 0 && e.total != e.myShare) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Total ₹${e.total.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Color(0xFF888888),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value, bool isDark, {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isHighlight ? FontWeight.bold : FontWeight.w500,
            color: isDark ? const Color(0xFFAAAAAA) : const Color(0xFF777777),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: isHighlight
                ? AppColors.brandRed
                : (isDark ? Colors.white : const Color(0xFF222222)),
          ),
        ),
      ],
    );
  }

  // ── Category Selector Field (Predictable Bottom Sheet Picker) ───────────────
  Widget _buildCategoryDropdown({
    required String selectedCategory,
    required ValueChanged<String> onCategoryChanged,
    required bool isDark,
    required BuildContext context,
  }) {
    final cat = ExpenseCategory.find(selectedCategory);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _openCategorySelectionSheet(
            currentCategory: selectedCategory,
            onSelected: onCategoryChanged,
            isDark: isDark,
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? const Color(0xFF282830) : const Color(0xFFE5E5EB),
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: cat.color.withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Image.asset(
                  cat.getAsset(isDark),
                  width: 18,
                  height: 18,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  cat.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF111113),
                  ),
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                color: isDark ? Colors.white60 : Colors.black54,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Category Selection Bottom Sheet (Smooth Scrolling, Handles 20+ Categories) ──
  void _openCategorySelectionSheet({
    required String currentCategory,
    required ValueChanged<String> onSelected,
    required bool isDark,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: isDark ? const Color(0xFF141416) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StreamBuilder<List<String>>(
          stream: _customCategoriesStream,
          builder: (context, catSnap) {
            final customCats = catSnap.data ?? [];
            final allCategories = [
              ...ExpenseCategory.predefined,
              ...customCats.map((name) => ExpenseCategory(
                    id: name,
                    name: name,
                    emoji: '🏷️',
                    icon: Icons.label_rounded,
                    color: ExpenseCategory.customCategoryColor(name),
                  )),
            ];

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Select Category',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF111113),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _showAddCategoryDialog(sheetCtx, isDark, onCategoryCreated: (newCat) {
                            onSelected(newCat);
                            if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                          }),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF222228) : const Color(0xFFF1F2F6),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isDark ? const Color(0xFF33333E) : const Color(0xFFE2E4EB),
                                width: 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const AppSvgIcon('add', size: 11),
                                const SizedBox(width: 5),
                                Text(
                                  'Add Custom',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : const Color(0xFF111113),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: allCategories.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 4),
                        itemBuilder: (context, idx) {
                          final cat = allCategories[idx];
                          final isSelected = currentCategory.toLowerCase() == cat.name.toLowerCase() ||
                              currentCategory.toLowerCase() == cat.id.toLowerCase();
                          final isCustomCat = customCats.contains(cat.name);

                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                HapticFeedback.lightImpact();
                                onSelected(cat.name);
                                Navigator.pop(sheetCtx);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? cat.color.withValues(alpha: isDark ? 0.22 : 0.12)
                                      : (isDark ? const Color(0xFF19191D) : const Color(0xFFF9F9FB)),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? cat.color
                                        : (isDark ? const Color(0xFF26262E) : const Color(0xFFE8E8EE)),
                                    width: isSelected ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: cat.color.withValues(alpha: isDark ? 0.20 : 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      alignment: Alignment.center,
                                      child: Image.asset(
                                        cat.getAsset(isDark),
                                        width: 18,
                                        height: 18,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        cat.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                          color: isSelected
                                              ? (isDark ? Colors.white : cat.color)
                                              : (isDark ? Colors.white : const Color(0xFF111113)),
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check_circle_rounded,
                                        color: cat.color,
                                        size: 18,
                                      ),
                                    if (isCustomCat) ...[
                                      const SizedBox(width: 8),
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () async {
                                          final confirmed = await showDialog<bool>(
                                            context: sheetCtx,
                                            builder: (dlgCtx) => AlertDialog(
                                              backgroundColor: isDark ? const Color(0xFF1C1C20) : Colors.white,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                              title: const Text('Delete Category?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                              content: Text(
                                                'Remove "${cat.name}" from your category list? Existing expenses will not be affected.',
                                                style: const TextStyle(fontSize: 13),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.pop(dlgCtx, false),
                                                  child: const Text('Cancel'),
                                                ),
                                                TextButton(
                                                  onPressed: () => Navigator.pop(dlgCtx, true),
                                                  child: const Text('Delete', style: TextStyle(color: AppColors.negativeRed, fontWeight: FontWeight.bold)),
                                                ),
                                              ],
                                            ),
                                          );
                                          if (confirmed == true) {
                                            await FirestoreService.instance.deleteCustomCategory(widget.user.uid, cat.name);
                                          }
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 19,
                                            color: isDark ? Colors.white54 : Colors.black45,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openEditExpenseSheet(ExpenseModel e, bool isDark) {
    final nameEditController = TextEditingController(
      text: e.displayName.isNotEmpty ? e.displayName : e.splitName,
    );
    final amtEditController = TextEditingController(
      text: e.myShare.toStringAsFixed(2),
    );
    final noteEditController = TextEditingController(text: e.note);
    DateTime editDate = e.createdAt ?? DateTime.now();
    String currentCategory = e.category;
    String editError = '';
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF141416) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: bottomInset + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Sheet Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Edit Expense',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF111113),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(bottomSheetContext),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // If Group Split: only edit Name & Category
                    if (!e.isCustom) ...[
                      Text(
                        'Name',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameEditController,
                        style: TextStyle(color: isDark ? Colors.white : Colors.black),
                        decoration: InputDecoration(
                          hintText: 'Expense name',
                          hintStyle: TextStyle(color: isDark ? Colors.white38 : const Color(0xFF888888)),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 12),

                      Text(
                        'Category',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _buildCategoryDropdown(
                        selectedCategory: currentCategory,
                        onCategoryChanged: (cat) => setSheetState(() => currentCategory = cat),
                        isDark: isDark,
                        context: bottomSheetContext,
                      ),
                    ] else ...[
                      // Manual Expense: full editable fields
                      Text(
                        'Expense Name',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: nameEditController,
                        style: TextStyle(color: isDark ? Colors.white : Colors.black),
                        decoration: InputDecoration(
                          hintText: 'Expense name *',
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 10),

                      Text(
                        'Amount (₹)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: amtEditController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: TextStyle(color: isDark ? Colors.white : Colors.black),
                        decoration: InputDecoration(
                          hintText: 'Amount ₹ *',
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Date picker
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: editDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setSheetState(() => editDate = picked);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Text('📅', style: TextStyle(fontSize: 15)),
                              const SizedBox(width: 8),
                              Text('Date: ${Formatters.formatDate(editDate)}', style: TextStyle(fontSize: 13, color: isDark ? Colors.white : Colors.black)),
                              const Spacer(),
                              const Icon(Icons.chevron_right, size: 16, color: Color(0xFF888888)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Category Dropdown
                      Text(
                        'Category',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87),
                      ),
                      const SizedBox(height: 6),
                      _buildCategoryDropdown(
                        selectedCategory: currentCategory,
                        onCategoryChanged: (cat) => setSheetState(() => currentCategory = cat),
                        isDark: isDark,
                        context: bottomSheetContext,
                      ),
                      const SizedBox(height: 10),

                      // Note Field
                      Text(
                        'Note (optional)',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: noteEditController,
                        style: TextStyle(color: isDark ? Colors.white : Colors.black),
                        decoration: InputDecoration(
                          hintText: 'Note',
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                    ],

                    if (editError.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        editError,
                        style: const TextStyle(color: Color(0xFFEF4444), fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],

                    const SizedBox(height: 18),

                    // Actions
                    Row(
                      children: [
                        // Red Delete action
                        Expanded(
                          flex: 1,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.pop(bottomSheetContext);
                              setState(() => _deleteTarget = e);
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: const BorderSide(color: Color(0xFFEF4444), width: 1.2),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text(
                              'Delete',
                              style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),

                        // Save action
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: isSaving
                                ? null
                                : () async {
                                    setSheetState(() => isSaving = true);
                                    try {
                                      if (e.isCustom) {
                                        final newName = nameEditController.text.trim();
                                        if (newName.isEmpty) {
                                          setSheetState(() {
                                            editError = 'Name cannot be empty';
                                            isSaving = false;
                                          });
                                          return;
                                        }
                                        final newAmt = double.tryParse(amtEditController.text.trim()) ?? 0.0;
                                        if (newAmt <= 0) {
                                          setSheetState(() {
                                            editError = 'Enter a valid amount';
                                            isSaving = false;
                                          });
                                          return;
                                        }

                                        await FirestoreService.instance.updateCustomExpense(
                                          expenseId: e.id,
                                          name: newName,
                                          amount: newAmt,
                                          date: editDate,
                                          category: currentCategory,
                                          note: noteEditController.text.trim(),
                                        );
                                      } else {
                                        // Group split: update personal name & category only
                                        final customName = nameEditController.text.trim();
                                        await FirestoreService.instance.updateSplitExpenseMeta(
                                          splitId: e.id,
                                          myUid: widget.user.uid,
                                          category: currentCategory,
                                          customName: customName,
                                        );
                                      }

                                      if (bottomSheetContext.mounted) {
                                        Navigator.pop(bottomSheetContext);
                                      }
                                    } catch (_) {
                                      setSheetState(() {
                                        editError = 'Failed to save changes';
                                        isSaving = false;
                                      });
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDark ? Colors.white : Colors.black,
                              foregroundColor: isDark ? Colors.black : Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text(
                              isSaving ? 'Saving…' : 'Save Changes',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ── Quick Category Picker Sheet ─────────────────────────────────────────────
  void _openCategoryPickerSheet(ExpenseModel e, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF141416) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StreamBuilder<List<String>>(
          stream: _customCategoriesStream,
          builder: (context, catSnap) {
            final customCats = catSnap.data ?? [];
            final allCategories = [
              ...ExpenseCategory.predefined,
              ...customCats.map((name) => ExpenseCategory(
                    id: name,
                    name: name,
                    emoji: '🏷️',
                    icon: Icons.label_rounded,
                    color: ExpenseCategory.customCategoryColor(name),
                  )),
            ];

            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.85,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top drag pill
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Header: Title & Add Custom pill button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Set Category',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF111113),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _showAddCategoryDialog(ctx, isDark),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF222228) : const Color(0xFFF1F2F6),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isDark ? const Color(0xFF33333E) : const Color(0xFFE2E4EB),
                                width: 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const AppSvgIcon('add', size: 11),
                                const SizedBox(width: 5),
                                Text(
                                  'Add Custom',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : const Color(0xFF111113),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Expense Context Card (Split Name & Amount)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F8),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? const Color(0xFF282830) : const Color(0xFFE5E5EB),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF26262E) : const Color(0xFFEBEBF2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            alignment: Alignment.center,
                            child: const AppSvgIcon('receipt', size: 16),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.displayName,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: isDark ? Colors.white : const Color(0xFF111113),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${e.isCustom ? 'Personal Expense' : (e.createdByName.isNotEmpty ? 'by ${e.createdByName}' : 'Group Split')}${e.createdAt != null ? ' · ${Formatters.formatDate(e.createdAt)}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Color(0xFF888888),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '₹${e.myShare.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                              const SizedBox(height: 1),
                              const Text(
                                'Your share',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: Color(0xFF888888),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Structured 1-Column Category List with tight vertical spacing
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: allCategories.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 4),
                        itemBuilder: (context, idx) {
                          final cat = allCategories[idx];
                          final isSelected = e.category.toLowerCase() == cat.name.toLowerCase() ||
                              e.category.toLowerCase() == cat.id.toLowerCase();
                          final isCustomCat = customCats.contains(cat.name);

                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () async {
                                HapticFeedback.lightImpact();
                                Navigator.pop(ctx);
                                if (e.isCustom) {
                                  await FirestoreService.instance.updateCustomExpense(
                                    expenseId: e.id,
                                    category: cat.name,
                                  );
                                } else {
                                  await FirestoreService.instance.updateSplitExpenseMeta(
                                    splitId: e.id,
                                    myUid: widget.user.uid,
                                    category: cat.name,
                                  );
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4.5),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? cat.color.withValues(alpha: isDark ? 0.22 : 0.12)
                                      : (isDark ? const Color(0xFF19191D) : const Color(0xFFF9F9FB)),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? cat.color
                                        : (isDark ? const Color(0xFF26262E) : const Color(0xFFE8E8EE)),
                                    width: isSelected ? 1.5 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: cat.color.withValues(alpha: isDark ? 0.20 : 0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      alignment: Alignment.center,
                                      child: Image.asset(
                                        cat.getAsset(isDark),
                                        width: 18,
                                        height: 18,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        cat.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                          color: isSelected
                                              ? (isDark ? Colors.white : cat.color)
                                              : (isDark ? Colors.white : const Color(0xFF111113)),
                                        ),
                                      ),
                                    ),
                                    if (isSelected)
                                      Icon(
                                        Icons.check_circle_rounded,
                                        color: cat.color,
                                        size: 18,
                                      ),
                                    if (isCustomCat) ...[
                                      const SizedBox(width: 8),
                                      GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () async {
                                          final confirmed = await showDialog<bool>(
                                            context: ctx,
                                            builder: (dlgCtx) => AlertDialog(
                                              backgroundColor: isDark ? const Color(0xFF1C1C20) : Colors.white,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                              title: const Text('Delete Category?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                              content: Text(
                                                'Remove "${cat.name}" from your category list? Existing expenses will not be affected.',
                                                style: const TextStyle(fontSize: 13),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.pop(dlgCtx, false),
                                                  child: const Text('Cancel'),
                                                ),
                                                TextButton(
                                                  onPressed: () => Navigator.pop(dlgCtx, true),
                                                  child: const Text('Delete', style: TextStyle(color: AppColors.negativeRed, fontWeight: FontWeight.bold)),
                                                ),
                                              ],
                                            ),
                                          );
                                          if (confirmed == true) {
                                            await FirestoreService.instance.deleteCustomCategory(widget.user.uid, cat.name);
                                          }
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 19,
                                            color: isDark ? Colors.white54 : Colors.black45,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ── Add Custom Category Dialog ──────────────────────────────────────────────
  void _showAddCategoryDialog(BuildContext parentCtx, bool isDark, {ValueChanged<String>? onCategoryCreated}) {
    final catController = TextEditingController();
    showDialog(
      context: parentCtx,
      builder: (dlgCtx) {
        return AlertDialog(
          backgroundColor: isDark ? const Color(0xFF161618) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(
            'New Category',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black),
          ),
          content: TextField(
            controller: catController,
            autofocus: true,
            style: TextStyle(color: isDark ? Colors.white : Colors.black),
            decoration: InputDecoration(
              hintText: 'e.g. Gym, Trip, Freelance',
              hintStyle: TextStyle(color: isDark ? Colors.white38 : const Color(0xFF888888)),
              filled: true,
              fillColor: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = catController.text.trim();
                if (name.isNotEmpty) {
                  await FirestoreService.instance.addCustomCategory(widget.user.uid, name);
                  if (onCategoryCreated != null) onCategoryCreated(name);
                  if (dlgCtx.mounted) Navigator.pop(dlgCtx);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark ? Colors.white : Colors.black,
                foregroundColor: isDark ? Colors.black : Colors.white,
              ),
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
  }

  // ── Add Expense Dialog (Native Root Dialog, covers bottom navbar seamlessly) ──
  Future<void> _openAddExpenseDialog(bool isDark) async {
    _nameController.clear();
    _amountController.clear();
    _noteController.clear();
    _selectedDate = DateTime.now();
    _addExpenseCategory = ExpenseCategory.predefined.first.name;
    _expenseError = '';

    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Material(
                color: isDark ? const Color(0xFF141416) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                elevation: 16,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '📝 Add Expense',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : const Color(0xFF111113),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ShakeWidget(
                          key: _expenseNameShakeKey,
                          child: TextField(
                            controller: _nameController,
                            style: TextStyle(
                              color: isDark ? Colors.white : const Color(0xFF111113),
                            ),
                            decoration: InputDecoration(
                              hintText: 'Expense name *',
                              hintStyle: TextStyle(
                                color: isDark ? Colors.white38 : const Color(0xFF888888),
                              ),
                              filled: true,
                              fillColor: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ShakeWidget(
                          key: _expenseAmountShakeKey,
                          child: TextField(
                            controller: _amountController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: TextStyle(
                              color: isDark ? Colors.white : const Color(0xFF111113),
                            ),
                            decoration: InputDecoration(
                              hintText: 'Amount ₹ *',
                              hintStyle: TextStyle(
                                color: isDark ? Colors.white38 : const Color(0xFF888888),
                              ),
                              filled: true,
                              fillColor: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Category Dropdown in Add Modal
                        Text(
                          'Category',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _buildCategoryDropdown(
                          selectedCategory: _addExpenseCategory,
                          onCategoryChanged: (cat) => setDialogState(() => _addExpenseCategory = cat),
                          isDark: isDark,
                          context: context,
                        ),
                        const SizedBox(height: 10),

                        TextField(
                          controller: _noteController,
                          style: TextStyle(
                            color: isDark ? Colors.white : const Color(0xFF111113),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Note (optional)',
                            hintStyle: TextStyle(
                              color: isDark ? Colors.white38 : const Color(0xFF888888),
                            ),
                            filled: true,
                            fillColor: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Date picker button
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now(),
                            );
                            if (picked != null) {
                              setDialogState(() => _selectedDate = picked);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1C1C20) : const Color(0xFFF5F5F7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Text('📅', style: TextStyle(fontSize: 16)),
                                const SizedBox(width: 8),
                                const Text(
                                  'Date: ',
                                  style: TextStyle(fontSize: 13, color: Color(0xFF888888)),
                                ),
                                Text(
                                  Formatters.formatDate(_selectedDate),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white : const Color(0xFF111113),
                                  ),
                                ),
                                const Spacer(),
                                const Icon(Icons.chevron_right, size: 18, color: Color(0xFF888888)),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (_expenseError.isNotEmpty) ...[
                          Text(
                            _expenseError,
                            style: const TextStyle(
                              color: Color(0xFFEF4444),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Actions
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  _expenseError = '';
                                  Navigator.pop(dialogCtx);
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  side: BorderSide(
                                    color: isDark ? const Color(0xFF2C2C32) : const Color(0xFFDDDDDD),
                                  ),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text(
                                  'Cancel',
                                  style: TextStyle(
                                    color: isDark ? Colors.white70 : const Color(0xFF555555),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _savingExpense
                                    ? null
                                    : () async {
                                        final name = _nameController.text.trim();
                                        if (name.isEmpty) {
                                          setDialogState(() => _expenseError = 'Please enter an expense name');
                                          _expenseNameShakeKey.currentState?.shake();
                                          HapticFeedback.vibrate();
                                          return;
                                        }
                                        final amt = double.tryParse(_amountController.text.trim()) ?? 0.0;
                                        if (amt <= 0) {
                                          setDialogState(() => _expenseError = 'Please enter a valid amount');
                                          _expenseAmountShakeKey.currentState?.shake();
                                          HapticFeedback.vibrate();
                                          return;
                                        }
                                        if (amt > 999999.0) {
                                          setDialogState(() => _expenseError = 'Expense cannot exceed ₹9,99,999');
                                          _expenseAmountShakeKey.currentState?.shake();
                                          HapticFeedback.vibrate();
                                          return;
                                        }

                                        setDialogState(() {
                                          _savingExpense = true;
                                          _expenseError = '';
                                        });

                                        try {
                                          await FirestoreService.instance.saveCustomExpense(
                                            uid: widget.user.uid,
                                            name: name,
                                            amount: amt,
                                            note: _noteController.text.trim(),
                                            date: _selectedDate,
                                            category: _addExpenseCategory,
                                          );

                                          _nameController.clear();
                                          _amountController.clear();
                                          _noteController.clear();
                                          _savingExpense = false;
                                          _expenseError = '';
                                          if (dialogCtx.mounted) {
                                            Navigator.pop(dialogCtx);
                                          }
                                        } catch (err) {
                                          setDialogState(() {
                                            _expenseError = 'Failed to save expense: $err';
                                            _savingExpense = false;
                                          });
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isDark ? Colors.white : Colors.black,
                                  foregroundColor: isDark ? Colors.black : Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text(
                                  _savingExpense ? 'Saving…' : 'Save',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

