import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

// Constants for the new brand aesthetic
const Color _primaryBlue = Color(0xFF027DFF);
const Color _darkBackground = Color(0xFF1A1A1A);

class FeeListPage extends StatefulWidget {
  const FeeListPage({super.key});

  @override
  _FeeListPageState createState() => _FeeListPageState();
}

class _FeeListPageState extends State<FeeListPage> {
  // Assuming Supabase is initialized externally
  final _supabaseClient = Supabase.instance.client;
  List<Map<String, dynamic>> _feeList = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchFeeList();
  }

  Future<void> _fetchFeeList() async {
    setState(() {
      _isLoading = true;
    });
    try {
      // Fetching data from the 'fees' table
      final List<Map<String, dynamic>> data = await _supabaseClient
          .from('fees')
          .select('fee_name, amount, due_date');

      if (mounted) {
        setState(() {
          _feeList = data;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error fetching fee list: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'Fee List',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold, // Make app bar title bold
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
      ),
      body: Container(
        // Updated to a deep blue/dark gradient
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _primaryBlue, // Primary blue start
              _darkBackground, // Dark background end
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: _isLoading
            ? const Center(
          // Use white indicator on the dark background
          child: CircularProgressIndicator(color: Colors.white),
        )
            : _feeList.isEmpty
            ? const Center(
          child: Text(
            'No fee data available.',
            style: TextStyle(color: Colors.white, fontSize: 18),
          ),
        )
            : ListView.builder(
          // Increased vertical padding from 80.0 to 96.0 to push the cards down slightly.
          padding:
          const EdgeInsets.symmetric(horizontal: 16.0, vertical: 96.0),
          itemCount: _feeList.length,
          itemBuilder: (context, index) {
            final fee = _feeList[index];
            final feeName = fee['fee_name'] as String;
            final amount = fee['amount'] as num; // Use num to handle int or double
            final dueDate = fee['due_date'] != null
                ? DateFormat.yMMMd()
                .format(DateTime.parse(fee['due_date']))
                : 'N/A';

            return Card(
              margin: const EdgeInsets.symmetric(vertical: 8.0),
              color: Colors.white, // Use solid white for the card
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.0),
              ),
              elevation: 6, // Added elevation for depth
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      feeName,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _primaryBlue, // Use primary blue for the title
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Amount: ₱${amount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black87, // Dark text for readability
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Due Date: $dueDate',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black54, // Slightly lighter dark text for secondary info
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
