import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'dart:typed_data';
import 'package:printing/printing.dart';

// --- BRANDING CONSTANTS ---
const Color _primaryBlue = Color(0xFF027DFF);
const Color _darkBackground = Color(0xFF1A1A1A);
const Color _cardColor = Color(0xFF282828);
const Color _lightTextColor = Colors.white;
const Color _subtleTextColor = Color(0xFFAAAAAA);
// --------------------------

class StudentPaymentStatusScreen extends StatefulWidget {
  const StudentPaymentStatusScreen({super.key});

  @override
  State<StudentPaymentStatusScreen> createState() => _StudentPaymentStatusScreenState();
}

class _StudentPaymentStatusScreenState extends State<StudentPaymentStatusScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _myPayments = [];
  bool _isLoading = true;
  bool _isProcessing = false; // <<< ADDED: Variable to track file processing/download state

  // Constants and Formatters
  static const String _pdfBucketName = 'receipt_pdfs';
  static const String _proofBucketName = 'receipts';

  final _currencyFormatter = NumberFormat.currency(locale: 'en_PH', symbol: '₱');
  final _dateTimeFormatter = DateFormat('MMM dd, yyyy h:mm a');

  @override
  void initState() {
    super.initState();
    _fetchMyPayments();
  }

  // --- Utility Functions ---

  /// Helper to determine color and icon based on payment status string.
  (Color, IconData, bool) getStatusStyle(String status) {
    switch (status) {
      case 'Confirmed':
        return (Colors.green, Icons.check_circle_rounded, true);
      case 'Rejected':
        return (Colors.redAccent, Icons.cancel_rounded, false);
      default: // Pending, Unknown
        return (Colors.amber, Icons.schedule_rounded, false);
    }
  }

  // --- Data Fetching (Simple Select) ---
  Future<void> _fetchMyPayments() async {
    if (!mounted) return;

    final currentUserId = _supabase.auth.currentUser?.id;
    if (currentUserId == null) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar('Error: User not logged in.', isError: true);
      }
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await _supabase
          .from('payments')
          .select('fee_type, amount_paid, payment_method, created_at, status, receipt_path, transaction_no')
          .eq('user_id', currentUserId)
          .order('created_at', ascending: false);

      if (!mounted) return;
      setState(() {
        _myPayments = List<Map<String, dynamic>>.from(response);
      });

    } on PostgrestException catch (e) {
      if (!mounted) return;
      _showSnackBar(
        'DB Error: ${e.message.contains('policy') ? 'RLS Policy Issue. Check Supabase.' : 'Failed to load payments.'}',
        isError: true,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('An unexpected error occurred.', isError: true);
    } finally {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.redAccent : Colors.green,
        ),
      );
    }
  }

  // --- File Download Logic ---
  Future<Uint8List> _downloadFile(String bucketName, String filePath) async {
    try {
      final bytes = await _supabase.storage.from(bucketName).download(filePath);
      return bytes;
    } catch (e) {
      throw Exception('Failed to download file from $bucketName. Check Storage RLS policy: $e');
    }
  }

  // --- File Action Logic ---
  void _handleFileAction(String bucketName, String filePath, bool isPdf) async {
    setState(() => _isProcessing = true);

    // 1. Download the file bytes first
    Uint8List fileBytes;
    try {
      fileBytes = await _downloadFile(bucketName, filePath);
    } catch (e) {
      if (mounted) {
        _showSnackBar('Failed to download file: ${e.toString().split(':').last}', isError: true);
      }
      setState(() => _isProcessing = false);
      return;
    }

    if (isPdf) {
      // 2. FOR PDF (Confirmed Status): Directly trigger the share/save dialog
      if (mounted) {
        _showSnackBar('Preparing PDF for download...');
      }
      try {
        await Printing.sharePdf(
          bytes: fileBytes,
          filename: 'e-receipt_${filePath.split('/').last.split('.').first}.pdf',
        );
      } catch (e) {
        if (mounted) {
          _showSnackBar('Failed to open share dialog. Error: ${e.toString()}', isError: true);
        }
      }
    } else {
      // 3. FOR IMAGE (Proof of Payment): Show a preview dialog
      if (mounted) {
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              backgroundColor: _cardColor,
              title: const Text('Submitted Proof of Payment', style: TextStyle(color: _lightTextColor)),
              contentPadding: const EdgeInsets.fromLTRB(10.0, 10.0, 10.0, 0.0),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 500, maxWidth: 350),
                child: Image.memory(
                  fileBytes,
                  fit: BoxFit.contain,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close', style: TextStyle(color: _primaryBlue)),
                ),
              ],
            );
          },
        );
      }
    }

    setState(() => _isProcessing = false);
  }


  // --- Widget Build ---
  @override
  Widget build(BuildContext context) {
    // 💡 Fix: Calculate the padding needed to push content below the AppBar
    final double statusBarHeight = MediaQuery.of(context).padding.top;
    const double appBarHeight = kToolbarHeight;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Payment Status', style: TextStyle(fontWeight: FontWeight.bold, color: _lightTextColor)),
        backgroundColor: Colors.transparent,
        foregroundColor: _lightTextColor,
        elevation: 0,
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: (_isLoading || _isProcessing) ? null : _fetchMyPayments, // Use _isProcessing here
            tooltip: 'Refresh Payments',
            color: _lightTextColor,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Container(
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
          padding: EdgeInsets.only(top: statusBarHeight + appBarHeight + 12.0), // Apply calculated padding
          child: _isLoading
              ? Center(child: CircularProgressIndicator(color: _lightTextColor))
              : _myPayments.isEmpty
              ? Center(child: _buildEmptyState())
              : ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 0),
            itemCount: _myPayments.length,
            itemBuilder: (context, index) {
              final payment = _myPayments[index];
              return _buildPaymentCard(context, payment);
            },
          ),
        ),
      ),
    );
  }

  // --- Helper Widgets ---

  Widget _buildEmptyState() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.receipt_long, size: 80, color: _subtleTextColor),
        const SizedBox(height: 20),
        const Text(
          'No Payments Submitted Yet.',
          style: TextStyle(color: _lightTextColor, fontSize: 20, fontWeight: FontWeight.w500),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: (_isLoading || _isProcessing) ? null : _fetchMyPayments, // Use _isProcessing here
          icon: const Icon(Icons.refresh, color: _primaryBlue),
          label: const Text('Refresh', style: TextStyle(color: _primaryBlue, fontWeight: FontWeight.bold)),
          style: OutlinedButton.styleFrom(
            backgroundColor: _cardColor,
            side: const BorderSide(color: _primaryBlue, width: 1.5),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );
  }

  // --- Payment Card ---
  Widget _buildPaymentCard(BuildContext context, Map<String, dynamic> payment) {
    final String status = payment['status'] as String? ?? 'Pending';
    final (statusColor, statusIcon, isConfirmed) = getStatusStyle(status);

    final String feeType = payment['fee_type'] as String? ?? 'Fee N/A';
    final double amountPaid = (payment['amount_paid'] as num?)?.toDouble() ?? 0.0;
    final String paymentMethod = payment['payment_method'] as String? ?? 'Method N/A';
    final String transactionNo = payment['transaction_no'] as String? ?? 'N/A';
    final String? createdAtString = payment['created_at'] as String?;
    final String? filePath = payment['receipt_path'] as String?;

    final bool isFileAvailable = filePath != null;

    final formattedAmount = _currencyFormatter.format(amountPaid);

    String formattedDate;
    if (createdAtString != null) {
      try {
        formattedDate = _dateTimeFormatter.format(DateTime.parse(createdAtString).toLocal());
      } catch (_) {
        formattedDate = 'Invalid Date';
      }
    } else {
      formattedDate = 'Date N/A';
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      elevation: 6,
      color: _cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: statusColor.withOpacity(0.5), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Header: Status Icon and Fee Type ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    feeType,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _primaryBlue,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                // Status Chip
                Chip(
                  avatar: Icon(statusIcon, color: _lightTextColor, size: 18),
                  label: Text(status.toUpperCase(), style: const TextStyle(color: _lightTextColor, fontWeight: FontWeight.bold)),
                  backgroundColor: statusColor,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
              ],
            ),
            const Divider(height: 20, thickness: 0.5, color: _subtleTextColor),

            // --- Details: Amount & Transaction Info ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Amount Paid:', style: TextStyle(fontSize: 16, color: _subtleTextColor)),
                Text(
                  formattedAmount,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.greenAccent),
                ),
              ],
            ),
            const SizedBox(height: 10),

            Text('Transaction #: $transactionNo', style: const TextStyle(fontSize: 15, color: _lightTextColor)),
            const SizedBox(height: 4),
            Text('Method: $paymentMethod', style: const TextStyle(fontSize: 14, color: _subtleTextColor)),
            const SizedBox(height: 4),
            Text('Submitted: $formattedDate', style: const TextStyle(fontSize: 12, color: _subtleTextColor)),

            const Divider(height: 30, thickness: 0.5, color: _subtleTextColor),

            // --- Action: View Receipt/Proof Button ---
            if (isFileAvailable)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: _isProcessing
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: _primaryBlue))
                      : Icon(isConfirmed ? Icons.file_download : Icons.receipt_long, size: 20),
                  label: Text(isConfirmed
                      ? 'Download Official E-Receipt (PDF)'
                      : 'View Submitted Proof of Payment'),
                  onPressed: (_isLoading || _isProcessing)
                      ? null
                      : () => _handleFileAction(
                      isConfirmed ? _pdfBucketName : _proofBucketName,
                      filePath!,
                      isConfirmed
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primaryBlue,
                    backgroundColor: _cardColor,
                    side: const BorderSide(color: _primaryBlue, width: 1.5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              )
            else
              const Center(child: Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Text('No file submitted or file path missing.', style: TextStyle(color: _subtleTextColor)),
              )),
          ],
        ),
      ),
    );
  }
}