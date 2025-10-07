import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart'; // Add intl for professional currency formatting

// --- BRANDING CONSTANTS ---
const Color _primaryBlue = Color(0xFF027DFF);
const Color _darkBackground = Color(0xFF1A1A1A);
const Color _cardColor = Color(0xFF282828); // Darker card color for depth
const Color _lightTextColor = Colors.white;
const Color _subtleTextColor = Color(0xFFAAAAAA); // Light gray for subtle text
// --------------------------

class TransactionHistoryPage extends StatefulWidget {
  const TransactionHistoryPage({super.key});

  @override
  State<TransactionHistoryPage> createState() => _TransactionHistoryPageState();
}

class _TransactionHistoryPageState extends State<TransactionHistoryPage> {
  final SupabaseClient _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _transactions = [];
  bool _isLoading = true;
  String? _error;

  final _currencyFormatter = NumberFormat.currency(locale: 'en_PH', symbol: '₱');


  @override
  void initState() {
    super.initState();
    _fetchTransactionHistory();
  }

  // Helper to safely format a date string
  String _formatDate(dynamic dateString) {
    if (dateString is! String) return 'N/A';
    try {
      // Format to "MMM dd, yyyy"
      return DateFormat('MMM dd, yyyy').format(DateTime.parse(dateString).toLocal());
    } catch (e) {
      return 'N/A';
    }
  }

  // Helper to format currency
  String _formatCurrency(dynamic amount) {
    if (amount is num) {
      return _currencyFormatter.format(amount);
    }
    return 'N/A';
  }


  // --- DATA FETCHING FUNCTION ---
  Future<void> _fetchTransactionHistory() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) {
        setState(() {
          _error = 'User not authenticated.';
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final List<Map<String, dynamic>> data = await _supabase
          .from('payments')
          .select('transaction_no, amount_paid, status, created_at, payment_method, fee_type')
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _transactions = data.map((payment) {
            final feeName = payment['fee_type'] as String? ?? 'Fee Detail N/A';
            final method = payment['payment_method'] as String? ?? 'Payment';

            return {
              ...payment,
              'fee_name_display': feeName,
              'payment_method_display': method,
            };
          }).toList();
          _isLoading = false;
        });
      }
    } on PostgrestException catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Database access error. Check RLS policies: ${e.message}';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'An unexpected error occurred: $e';
          _isLoading = false;
        });
      }
    }
  }

  // Helper to determine the color of the status badge
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
      case 'paid':
        return Colors.green.shade400;
      case 'pending':
        return Colors.amber.shade600; // Slightly deeper amber for contrast
      case 'rejected':
        return Colors.red.shade400;
      default:
        return Colors.blueGrey.shade400;
    }
  }

  // Helper function to show snack bar
  void _showSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  // --- Transaction Card Widget ---
  Widget _buildTransactionCard(BuildContext context, Map<String, dynamic> transaction) {
    final statusText = transaction['status'] as String? ?? 'N/A';
    final statusColor = _getStatusColor(statusText);
    final amount = transaction['amount_paid'] as num?;

    final feeName = transaction['fee_name_display'] as String? ?? 'N/A';
    final method = transaction['payment_method_display'] as String? ?? 'N/A';
    final date = _formatDate(transaction['created_at']);
    final refNo = transaction['transaction_no'] as String? ?? 'N/A';

    // Check if the amount is negative for visual distinction (optional)
    final bool isNegative = (amount ?? 0) < 0;
    final amountTextColor = isNegative ? Colors.redAccent : Colors.greenAccent;

    return Card(
      elevation: 6.0,
      color: _cardColor,
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: statusColor.withOpacity(0.3), width: 1.0), // Subtle border based on status
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Fee Name and Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    feeName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: _primaryBlue),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusText.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 18, thickness: 0.5, color: _subtleTextColor),

            // Row 2: Amount Paid
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Amount:', style: TextStyle(fontSize: 15, color: _subtleTextColor)),
                Text(
                  _formatCurrency(amount),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: amountTextColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Row 3: Date and Method
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_today, size: 14, color: _subtleTextColor),
                    const SizedBox(width: 4),
                    Text(date, style: const TextStyle(fontSize: 14, color: _subtleTextColor)),
                  ],
                ),
                Text('Method: $method', style: const TextStyle(fontSize: 14, color: _subtleTextColor)),
              ],
            ),
            const SizedBox(height: 4),

            // Row 4: Transaction Reference
            Text('Ref No: $refNo', style: const TextStyle(fontSize: 12, color: _subtleTextColor)),

            // Optional: Button for more details
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  _showSnackBar('Details for transaction $refNo');
                },
                icon: const Icon(Icons.chevron_right, size: 20),
                label: const Text('View Details'),
                style: TextButton.styleFrom(foregroundColor: _primaryBlue),
              ),
            )
          ],
        ),
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'Transaction History',
          style: TextStyle(
            color: _lightTextColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent, // Make transparent for body gradient
        foregroundColor: _lightTextColor,
        elevation: 0,
      ),
      body: Container(
        // ✅ Apply the dark blue gradient background to the body
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _primaryBlue,
              _darkBackground,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Padding(
          // Add padding to push content below the transparent AppBar
          padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + kToolbarHeight + 8.0),
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: _primaryBlue))
              : _error != null
              ? Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Text(
                _error!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 16),
                textAlign: TextAlign.center,
              ),
            ),
          )
              : _transactions.isEmpty
              ? Center(
            child: Text(
              'No transaction history found.',
              style: TextStyle(color: _lightTextColor.withOpacity(0.6), fontSize: 16),
            ),
          )
              : ListView.builder(
            itemCount: _transactions.length,
            itemBuilder: (context, index) {
              final transaction = _transactions[index];
              return _buildTransactionCard(context, transaction); // Use the modern card widget
            },
          ),
        ),
      ),
    );
  }
}