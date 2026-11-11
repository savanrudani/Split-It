import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_svg_icon.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/month_year_nav.dart';
import '../../../core/widgets/shake_widget.dart';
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
  State<ExpenseTabScreen> createState() => _ExpenseTabScreenState();
}

class _ExpenseTabScreenState extends State<ExpenseTabScreen> {
  late int _selMonth;
  late int _selYear;
  String _activeTab = 'expense'; // 'expense' | 'transactions'

  // Add Expense inputs
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _showAddModal = false;
  bool _savingExpense = false;
  String _expenseError = '';
  final _expenseNameShakeKey = GlobalKey<ShakeWidgetState>();
  final _expenseAmountShakeKey = GlobalKey<ShakeWidgetState>();

  String? _expandedExpenseId;
  ExpenseModel? _deleteTarget;
  ExpenseModel? _selectedExpense;
  bool _isDeleting = false;
  final ScrollController _expenseScrollController = ScrollController();

  late Stream<List<ExpenseModel>> _expensesStream;
  late Stream<double> _yearlyTotalStream;
  late Stream<List<Map<String, dynamic>>> _transactionsStream;

  void _updateStreams() {
    _expensesStream = FirestoreService.instance.myExpensesStream(widget.user.uid, _selMonth, _selYear);
    _yearlyTotalStream = FirestoreService.instance.yearlyExpenseTotalStream(widget.user.uid, _selYear);
    _transactionsStream = FirestoreService.instance.transactionsStream(widget.user.uid, widget.friends);
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selMonth = now.month - 1;
    _selYear = now.year;
    _updateStreams();
  }

  @override
  void didUpdateWidget(covariant ExpenseTabScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      if (_selectedExpense != null || _expandedExpenseId != null) {
        setState(() {
          _selectedExpense = null;
          _expandedExpenseId = null;
        });
      }
    }
    if (oldWidget.user.uid != widget.user.uid || oldWidget.friends.length != widget.friends.length) {
      _updateStreams();
    }
  }

  @override
  void dispose() {
    _expenseScrollController.dispose();
    _nameController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _handleSaveExpense() async {
    if (_savingExpense) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _expenseError = 'Please enter an expense name');
      _expenseNameShakeKey.currentState?.shake();
      HapticFeedback.vibrate();
      return;
    }
    final amt = double.tryParse(_amountController.text.trim()) ?? 0.0;
    if (amt <= 0) {
      setState(() => _expenseError = 'Please enter a valid amount');
      _expenseAmountShakeKey.currentState?.shake();
      HapticFeedback.vibrate();
      return;
    }
    if (amt > 999999.0) {
      setState(() => _expenseError = 'Expense cannot exceed ₹9,99,999');
      _expenseAmountShakeKey.currentState?.shake();
      HapticFeedback.vibrate();
      return;
    }

    setState(() {
      _savingExpense = true;
      _expenseError = '';
    });
    final note = _noteController.text.trim();

    try {
      await FirestoreService.instance.saveCustomExpense(
        uid: widget.user.uid,
        name: name,
        amount: amt,
        note: note,
        date: _selectedDate,
      );

      _nameController.clear();
      _amountController.clear();
      _noteController.clear();
      _selectedDate = DateTime.now();
      setState(() {
        _showAddModal = false;
        _expenseError = '';
        _savingExpense = false;
      });
    } catch (_) {
      setState(() => _savingExpense = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: isDark ? AppColors.bgDark : const Color(0xFFF7F8FC),
        body: SafeArea(
          bottom: false,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              if (_selectedExpense != null || _expandedExpenseId != null) {
                setState(() {
                  _selectedExpense = null;
                  _expandedExpenseId = null;
                });
              }
            },
            child: Stack(
          children: [
            Column(
              children: [
                // ── Sticky Header ──────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Expense',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: isDark ? AppColors.textDark : const Color(0xFF1A1A2E),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Month + Year Navigator
                      MonthYearNav(
                        month: _selMonth,
                        year: _selYear,
                        onMonthChanged: (m) => setState(() {
                          _selMonth = m;
                          _selectedExpense = null;
                          _expandedExpenseId = null;
                          _updateStreams();
                        }),
                        onYearChanged: (y) => setState(() {
                          _selYear = y;
                          _selectedExpense = null;
                          _expandedExpenseId = null;
                          _updateStreams();
                        }),
                      ),
                      const SizedBox(height: 10),

                      // Two-Way Toggle: My Expense | Transactions
                      Container(
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.mutedDark : AppColors.mutedLight,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          children: [
                            _buildToggleBtn('My Expense', 'expense', isDark),
                            const SizedBox(width: 4),
                            _buildToggleBtn('Transactions', 'transactions', isDark),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // ── Tab Content ───────────────────────────────────────────
                Expanded(
                  child: IndexedStack(
                    index: _activeTab == 'expense' ? 0 : 1,
                    children: [
                      _buildExpenseContent(isDark),
                      _buildTransactionsContent(isDark),
                    ],
                  ),
                ),
              ],
            ),

            // Fixed Bottom "[+] EXPENSE" / "🗑️ DELETE EXPENSE" Pill Button (when on My Expense tab)
            if (_activeTab == 'expense')
              Positioned(
                bottom: (MediaQuery.of(context).padding.bottom > 0
                        ? MediaQuery.of(context).padding.bottom + 6
                        : 10) +
                    64 +
                    8,
                left: 0,
                right: 0,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 172,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _selectedExpense != null
                          ? AppColors.negativeRed
                          : (isDark ? Colors.white : Colors.black),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.15),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () {
                          if (_selectedExpense != null) {
                            setState(() {
                              _deleteTarget = _selectedExpense;
                              _selectedExpense = null;
                            });
                          } else {
                            setState(() {
                              _expenseError = '';
                              _showAddModal = true;
                            });
                          }
                        },
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _selectedExpense != null
                                  ? const Text('🗑️', style: TextStyle(fontSize: 15))
                                  : AppSvgIcon('add', size: 16, forceDark: !isDark),
                              const SizedBox(width: 6),
                              Text(
                                _selectedExpense != null ? 'DELETE EXPENSE' : 'EXPENSE',
                                style: TextStyle(
                                  color: _selectedExpense != null
                                      ? Colors.white
                                      : (isDark ? Colors.black : Colors.white),
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Add Expense Modal
            if (_showAddModal) _buildAddExpenseModal(isDark),

            // Delete Expense Confirmation Modal in Stack (Centered, NOT bottomSheet!)
            if (_deleteTarget != null)
              ConfirmDialog(
                iconEmoji: '🗑️',
                title: 'Remove Expense?',
                subtitle: _deleteTarget!.isCustom
                    ? 'This will delete "${_deleteTarget!.splitName}" permanently.'
                    : 'This split expense will be hidden from your expense tracker.',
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
);
}

  Widget _buildToggleBtn(String label, String tabKey, bool isDark) {
    final isActive = _activeTab == tabKey;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _activeTab = tabKey;
          _selectedExpense = null;
          _expandedExpenseId = null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: isActive
                ? (isDark ? const Color(0xFF1A1A2E) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    )
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isActive
                  ? (isDark ? Colors.white : Colors.black)
                  : (isDark ? const Color(0xFF777777) : const Color(0xFF888888)),
            ),
          ),
        ),
      ),
    );
  }

  // ── My Expense Content ──────────────────────────────────────────────────────
  Widget _buildExpenseContent(bool isDark) {
    return StreamBuilder<List<ExpenseModel>>(
      stream: _expensesStream,
      builder: (context, expSnapshot) {
        if (expSnapshot.connectionState == ConnectionState.waiting && !expSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final expenses = expSnapshot.data ?? [];
        final monthTotal = expenses.fold(0.0, (acc, e) => acc + e.myShare);

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            if (_selectedExpense != null || _expandedExpenseId != null) {
              setState(() {
                _selectedExpense = null;
                _expandedExpenseId = null;
              });
            }
          },
          child: Column(
          children: [
            // Summary Card: Month Total | Divider | Year Total
            StreamBuilder<double>(
              stream: _yearlyTotalStream,
              builder: (context, yearSnap) {
                final yearTotal = yearSnap.data ?? 0.0;

                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.cardDark : AppColors.cardLight,
                    borderRadius: BorderRadius.circular(18),
                    border: const Border(
                      left: BorderSide(color: AppColors.brandRed, width: 4),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      // Month Total
                      Expanded(
                        child: Column(
                          children: [
                            const Text(
                              'Month Total',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF888888),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '₹${monthTotal.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${kMonthsShort[_selMonth]} $_selYear',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.brandRed,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Divider
                      Container(
                        width: 1,
                        height: 40,
                        color: isDark ? AppColors.borderDark : AppColors.borderLight,
                      ),
                      // Year Total
                      Expanded(
                        child: Column(
                          children: [
                            const Text(
                              'Year Total',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF888888),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '₹${yearTotal.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$_selYear',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.brandRed,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 6),

            // Expense List
            Expanded(
              child: expenses.isEmpty
                  ? Center(
                      child: Text(
                        'No expenses in ${kMonthsShort[_selMonth]}.',
                        style: const TextStyle(fontSize: 14, color: Color(0xFFBBBBBB)),
                      ),
                    )
                  : GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: () {
                        if (_selectedExpense != null || _expandedExpenseId != null) {
                          setState(() {
                            _selectedExpense = null;
                            _expandedExpenseId = null;
                          });
                        }
                      },
                      child: ListView.builder(
                        key: const PageStorageKey('my_expenses_list_view'),
                        controller: _expenseScrollController,
                        padding: const EdgeInsets.only(left: 16, right: 16, bottom: 220),
                        itemCount: expenses.length,
                        itemBuilder: (context, index) {
                  final e = expenses[index];
                  final isExpanded = _expandedExpenseId == e.id;
                  final isSelected = _selectedExpense?.id == e.id;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark ? const Color(0xFF2A1515) : const Color(0xFFFFF1F1))
                          : (isDark ? const Color(0xFF1A1A2E) : Colors.white),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFFE53935)
                            : Colors.transparent,
                        width: 1.5,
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
                          return;
                        }
                        setState(() {
                          _expandedExpenseId = isExpanded ? null : e.id;
                        });
                      },
                      onLongPress: () {
                        setState(() {
                          _selectedExpense = (_selectedExpense?.id == e.id) ? null : e;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const AppSvgIcon(
                                  'receipt',
                                  size: 27,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.splitName.isNotEmpty ? e.splitName : 'Expense',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                        ),
                                      ),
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
                                Text(
                                  '₹${e.myShare.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: isDark ? Colors.white : Colors.black,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  isExpanded ? Icons.expand_less : Icons.chevron_right,
                                  size: 18,
                                  color: const Color(0xFF888888),
                                ),
                              ],
                            ),

                            // Expanded Details
                            if (isExpanded) ...[
                              const SizedBox(height: 12),
                              const Divider(height: 1),
                              const SizedBox(height: 10),
                              if (e.note.isNotEmpty) ...[
                                _buildDetailRow('📌 Note', e.note, isDark),
                                const SizedBox(height: 6),
                              ],
                              if (!e.isCustom && e.total > 0) ...[
                                _buildDetailRow('💰 Total bill', '₹${e.total.toStringAsFixed(2)}', isDark),
                                const SizedBox(height: 6),
                              ],
                              _buildDetailRow('My share', '₹${e.myShare.toStringAsFixed(2)}', isDark, isHighlight: true),
                              if (e.splitType.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                _buildDetailRow('Split type', e.splitType, isDark),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            ),
          ],
        ),
      );
      },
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

  // ── Transactions Content ────────────────────────────────────────────────────
  Widget _buildTransactionsContent(bool isDark) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _transactionsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final allTxns = snapshot.data ?? [];
        final txns = allTxns.where((m) {
          final d = Formatters.parseDate(m['createdAt']);
          if (d == null) return false;
          return d.month == (_selMonth + 1) && d.year == _selYear;
        }).toList();

        if (txns.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('💳', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 10),
                Text(
                  'No transactions in ${kMonthsShort[_selMonth]} $_selYear.',
                  style: const TextStyle(fontSize: 14, color: Color(0xFFBBBBBB)),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          key: const PageStorageKey('transactions_list_view'),
          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 120),
          itemCount: txns.length,
          itemBuilder: (context, index) {
            final txn = txns[index];
            final isSent = txn['senderUid'] == widget.user.uid;
            final friendName = txn['friendName'] ?? 'Friend';
            final amt = (txn['amount'] as num?)?.toDouble() ?? 0.0;
            final text = txn['text'] as String? ?? '';
            final date = Formatters.formatDate(txn['createdAt']);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isSent ? const Color(0xFFFEE2E2) : const Color(0xFFD4F7E7),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: AppSvgIcon(
                      isSent ? 'pay' : 'request',
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSent ? 'Paid to $friendName' : 'Received from $friendName',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                          ),
                        ),
                        if (text.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            text,
                            style: const TextStyle(fontSize: 12, color: Color(0xFF888888)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (date.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            date,
                            style: const TextStyle(fontSize: 11, color: Color(0xFFBBBBBB)),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Text(
                    '${isSent ? '-' : '+'}₹${amt.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isSent ? const Color(0xFFE74C3C) : const Color(0xFF27AE60),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ── Add Expense Modal ───────────────────────────────────────────────────────
  Widget _buildAddExpenseModal(bool isDark) {
    return Positioned.fill(
      child: GestureDetector(
        onTap: () => setState(() {
          _expenseError = '';
          _showAddModal = false;
        }),
        child: Container(
          color: Colors.black.withValues(alpha: 0.6),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: GestureDetector(
            onTap: () {}, // prevent tap from dismissing
            child: Material(
              color: isDark ? const Color(0xFF1A1A2E) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              elevation: 12,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '📝 Add Expense',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ShakeWidget(
                      key: _expenseNameShakeKey,
                      child: TextField(
                        controller: _nameController,
                        style: TextStyle(
                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                        ),
                        decoration: InputDecoration(
                          hintText: 'Expense name *',
                          hintStyle: TextStyle(
                            color: isDark ? Colors.white38 : const Color(0xFF888888),
                          ),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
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
                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                        ),
                        decoration: InputDecoration(
                          hintText: 'Amount ₹ *',
                          hintStyle: TextStyle(
                            color: isDark ? Colors.white38 : const Color(0xFF888888),
                          ),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _noteController,
                      style: TextStyle(
                        color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                      ),
                      decoration: InputDecoration(
                        hintText: 'Note (optional)',
                        hintStyle: TextStyle(
                          color: isDark ? Colors.white38 : const Color(0xFF888888),
                        ),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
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
                          setState(() => _selectedDate = picked);
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF252540) : const Color(0xFFF7F8FC),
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
                                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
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
                            onPressed: () => setState(() {
                              _expenseError = '';
                              _showAddModal = false;
                            }),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: BorderSide(
                                color: isDark ? const Color(0xFF3A3A55) : const Color(0xFFDDDDDD),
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
                            onPressed: _savingExpense ? null : _handleSaveExpense,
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
        ),
      ),
    );
  }
}
