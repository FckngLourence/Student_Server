import 'package:flutter/material.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// --- BRANDING CONSTANTS ---
const Color _primaryBlue = Color(0xFF027DFF);
const Color _darkBackground = Color(0xFF1A1A1A);
const Color _cardColor = Color(0xFF282828);
const Color _lightTextColor = Colors.white;
// --------------------------

class EWalletPayPage extends StatefulWidget {
  const EWalletPayPage({super.key});

  @override
  State<EWalletPayPage> createState() => _EWalletPayPageState();
}

class _EWalletPayPageState extends State<EWalletPayPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _transactionNoController;
  File? _eReceiptImage;
  bool _isProcessing = false;

  // --- STATE FOR DYNAMIC FEES ---
  List<Map<String, Object?>> _fetchedFees = [];
  bool _isLoadingFees = true;

  // --- STATE FOR USER SELECTIONS ---
  String? _selectedFeeType;
  String? _selectedEWallet;
  double _selectedFeeAmount = 0.0;

  // Getter for the dropdown list items
  List<String> get _feeOptions =>
      _fetchedFees.map((fee) => fee['fee_name'] as String).toList();

  final List<String> _eWalletOptions = ['GCash', 'Maya'];
  // -------------------------------------

  final SupabaseClient supabase = Supabase.instance.client;

  // Supabase configuration
  static const String _storageBucketName = 'reciepts';
  static const String _dbTableName = 'payments';

  // Corrected paths to use 'image/' directory
  final String gcashQrCodePath = 'image/gcash_qr.png';
  final String mayaQrCodePath = 'image/maya_qr.jpg';

  @override
  void initState() {
    super.initState();
    _transactionNoController = TextEditingController();
    _fetchFees();
    _selectedEWallet = _eWalletOptions.first;
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.red : Colors.green,
        ),
      );
    }
  }

  Future<void> _fetchFees() async {
    try {
      final List<dynamic> response = await supabase
          .from('fees')
          .select('fee_name, amount')
          .order('fee_name', ascending: true);

      if (mounted) {
        setState(() {
          _fetchedFees = response.cast<Map<String, Object?>>();
          _isLoadingFees = false;

          if (_fetchedFees.isNotEmpty) {
            _selectedFeeType = _fetchedFees.first['fee_name'] as String;
            _selectedFeeAmount = (_fetchedFees.first['amount'] as num).toDouble();
          }
        });
      }
    } on PostgrestException catch (e) {
      _showSnackBar('Error loading fees: ${e.message}', isError: true);
      if (mounted) {
        setState(() => _isLoadingFees = false);
      }
    } catch (e) {
      _showSnackBar(
          'An unexpected error occurred while fetching fees: ${e.toString()}',
          isError: true);
      if (mounted) {
        setState(() => _isLoadingFees = false);
      }
    }
  }

  @override
  void dispose() {
    _transactionNoController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile =
    await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);

    if (pickedFile != null) {
      setState(() {
        _eReceiptImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _submitPayment() async {
    if (_fetchedFees.isEmpty && !_isLoadingFees) {
      _showSnackBar('No fees available to select. Please try again later.', isError: true);
      return;
    }

    if (!_formKey.currentState!.validate() || _eReceiptImage == null || _selectedFeeType == null || _selectedEWallet == null || _selectedFeeAmount <= 0.0) {
      _showSnackBar(
        'Please ensure you have selected a valid fee, chosen an E-Wallet, uploaded a receipt, and entered the transaction number.',
        isError: true,
      );
      return;
    }

    setState(() => _isProcessing = true);

    try {
      await supabase.auth.refreshSession();

      final String transactionNo = _transactionNoController.text.trim();
      final File receiptFile = _eReceiptImage!;
      final String? userId = supabase.auth.currentUser?.id;

      if (userId == null) {
        _showSnackBar('Authentication required. Please ensure you are logged in.', isError: true);
        return;
      }

      final String fileExt = receiptFile.path.split('.').last;
      final String filePath = '$userId/${DateTime.now().millisecondsSinceEpoch}.$fileExt';

      await supabase.storage.from(_storageBucketName).upload(
        filePath,
        receiptFile,
        fileOptions: const FileOptions(
          contentType: 'image/jpeg',
          cacheControl: '3600',
        ),
      );

      await supabase.from(_dbTableName).insert({
        'user_id': userId,
        'transaction_no': transactionNo,
        'amount_paid': _selectedFeeAmount,
        'receipt_path': filePath,
        'fee_type': _selectedFeeType,
        'payment_method': 'E-Wallet ($_selectedEWallet)',
        'status': 'Pending',
      });

      _transactionNoController.clear();
      if (mounted) {
        _showSnackBar('Payment submitted! Transaction $transactionNo recorded for manual confirmation.');
        setState(() {
          _eReceiptImage = null;
          if (_fetchedFees.isNotEmpty) {
            _selectedFeeType = _fetchedFees.first['fee_name'] as String;
            _selectedFeeAmount = (_fetchedFees.first['amount'] as num).toDouble();
          } else {
            _selectedFeeType = null;
            _selectedFeeAmount = 0.0;
          }
          _selectedEWallet = _eWalletOptions.first;
        });
      }
    } on StorageException catch (e) {
      String userMessage = 'File upload failed. Please check your internet connection.';
      if (e.message.contains('Bucket not found') || e.message.contains('Policy forbids')) {
        userMessage = 'Upload failed! RLS policy is missing/incorrect on the "$_storageBucketName" bucket.';
      }
      _showSnackBar(userMessage, isError: true);
    } on PostgrestException catch (e) {
      _showSnackBar('Submission failed (Database Error): ${e.message}. Check Database RLS/Schema.', isError: true);
    } catch (e) {
      _showSnackBar('An unexpected error occurred: ${e.toString()}', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Widget _buildDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    bool isFeeDropdown = false,
  }) {
    final outlineBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: _primaryBlue.withOpacity(0.5), width: 1.5),
    );

    return DropdownButtonFormField<String>(
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: _lightTextColor.withOpacity(0.8)),
        border: outlineBorder,
        enabledBorder: outlineBorder,
        focusedBorder: outlineBorder.copyWith(
            borderSide: const BorderSide(color: _primaryBlue, width: 2)),
        filled: true,
        fillColor: _cardColor,
      ),
      value: value,
      dropdownColor: _cardColor,
      style: const TextStyle(color: _lightTextColor),
      icon: const Icon(Icons.arrow_drop_down, color: _primaryBlue),
      items: items.map((String item) {
        return DropdownMenuItem(
          value: item,
          child: Text(item, style: const TextStyle(color: _lightTextColor)),
        );
      }).toList(),
      onChanged: (newValue) {
        onChanged(newValue);
        if (isFeeDropdown && newValue != null) {
          final selectedFeeData = _fetchedFees.firstWhere(
                (fee) => fee['fee_name'] == newValue,
            orElse: () => {'amount': 0.0},
          );
          setState(() {
            _selectedFeeAmount = (selectedFeeData['amount'] as num).toDouble();
          });
        }
      },
      validator: (val) {
        if (val == null || val.isEmpty) {
          return 'Please make a selection for the $label.';
        }
        return null;
      },
    );
  }

  Widget _buildQrCodeView(String name, String imagePath) {
    return Column(
      children: [
        Text(
          'Pay using $name:',
          style: const TextStyle(
              fontSize: 18, fontWeight: FontWeight.w600, color: _primaryBlue),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(8.0),
          decoration: BoxDecoration(
            border: Border.all(color: _primaryBlue.withOpacity(0.6)),
            borderRadius: BorderRadius.circular(10),
            color: Colors.white,
          ),
          child: Image.asset(
            imagePath,
            height: 180,
            errorBuilder: (context, error, stackTrace) => const SizedBox(
              height: 180,
              child: Center(
                child: Text('QR Code\n(Asset Not Found)',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _primaryBlue)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // 💡 FIX: Calculate the padding needed to push content below the AppBar
    final double statusBarHeight = MediaQuery.of(context).padding.top;
    const double appBarHeight = kToolbarHeight;
    final double topPadding = statusBarHeight + appBarHeight;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('E-Wallet Payment',
            style: TextStyle(color: _lightTextColor, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _lightTextColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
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
        child: Center(
          child: SingleChildScrollView(
            // ✅ Apply the calculated top padding here
            padding: EdgeInsets.fromLTRB(
              24.0,
              topPadding + 24.0, // Push content down past AppBar + add default top margin
              24.0,
              24.0,
            ),
            child: _isLoadingFees
                ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: _lightTextColor),
                const SizedBox(height: 16),
                const Text("Fetching available fees...",
                    style: TextStyle(color: _lightTextColor, fontSize: 16)),
              ],
            )
                : Form(
              key: _formKey,
              child: Card(
                elevation: 8.0,
                color: _cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.0),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Fee Payment Submission',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: _primaryBlue,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),

                      // Fee Type Dropdown
                      _buildDropdown(
                        label: 'Select Fee to Pay',
                        value: _selectedFeeType,
                        items: _feeOptions,
                        isFeeDropdown: true,
                        onChanged: (newValue) {
                          setState(() {
                            _selectedFeeType = newValue;
                          });
                        },
                      ),
                      const SizedBox(height: 16),

                      // Display Fee Amount
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: _primaryBlue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: _primaryBlue.withOpacity(0.3)),
                        ),
                        child: Text(
                          'Amount Due: ₱${_selectedFeeAmount.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: _primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // E-Wallet Selection Dropdown
                      _buildDropdown(
                        label: 'Select E-Wallet for Payment',
                        value: _selectedEWallet,
                        items: _eWalletOptions,
                        onChanged: (newValue) {
                          setState(() {
                            _selectedEWallet = newValue;
                          });
                        },
                      ),
                      const SizedBox(height: 30),

                      // Step 1 Title
                      const Text(
                        'Step 1: Pay via QR Code',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: _primaryBlue,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),

                      // Display QR Code based on selection
                      Center(
                        child: _buildQrCodeView(
                          _selectedEWallet!,
                          _selectedEWallet == 'GCash'
                              ? gcashQrCodePath
                              : mayaQrCodePath,
                        ),
                      ),
                      const SizedBox(height: 30),

                      // Step 2 Title
                      const Text(
                        'Step 2: Submit Proof of Payment',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: _primaryBlue,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),

                      // Transaction Number Input
                      TextFormField(
                        controller: _transactionNoController,
                        style: const TextStyle(color: _lightTextColor),
                        decoration: InputDecoration(
                          labelText: 'Transaction Number',
                          hintText: 'e.g., 1234567890',
                          hintStyle:
                          TextStyle(color: _lightTextColor.withOpacity(0.5)),
                          labelStyle:
                          TextStyle(color: _lightTextColor.withOpacity(0.8)),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                                color: _primaryBlue.withOpacity(0.5), width: 1.5),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                                color: _primaryBlue.withOpacity(0.5), width: 1.5),
                          ),
                          focusedBorder: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(10)),
                            borderSide: BorderSide(color: _primaryBlue, width: 2),
                          ),
                          prefixIcon:
                          const Icon(Icons.receipt, color: _primaryBlue),
                          filled: true,
                          fillColor: _cardColor,
                        ),
                        keyboardType: TextInputType.text,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter the transaction number from your receipt.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // E-Receipt Upload Button
                      OutlinedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.upload_file),
                        label: Text(_eReceiptImage == null
                            ? 'Upload E-Receipt Screenshot'
                            : 'Receipt Uploaded: Ready to Submit'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _primaryBlue,
                          side: const BorderSide(color: _primaryBlue),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.0),
                          ),
                        ),
                      ),

                      if (_eReceiptImage != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 16.0),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10.0),
                            child: Image.file(
                              _eReceiptImage!,
                              height: 150,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),

                      const SizedBox(height: 24),

                      // Submit Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isProcessing ? null : _submitPayment,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryBlue,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10.0),
                            ),
                            elevation: 5.0,
                          ),
                          child: _isProcessing
                              ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                              : const Text(
                            'Confirm & Submit Payment',
                            style: TextStyle(
                                fontSize: 18, color: Colors.white),
                          ),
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
    );
  }
}