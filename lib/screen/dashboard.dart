import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:student_server/screen/login.dart';
import 'package:student_server/screen/profile.dart'; // Import the profile page
import 'package:student_server/screen/fee_list.dart'; // Import the new fee list page
import 'package:student_server/screen/pay.dart'; // Import the new payment page
import 'package:student_server/screen/payment_status.dart';
import 'package:student_server/screen/transaction_history.dart';

// Define the new primary colors for consistency
const Color _primaryBlue = Color(0xFF027DFF);
const Color _logoutRed = Color(0xFFD32F2F); // Red color for the critical logout button

class DashboardPage extends StatefulWidget {
  final String fullName;
  final String email;

  const DashboardPage({
    super.key,
    required this.fullName,
    required this.email,
  });

  @override
  _DashboardPageState createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final SupabaseClient _supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
  }

  // --- Navigation & Auth Methods ---

  Future<void> _signOut() async {
    try {
      await _supabase.auth.signOut();
      if (mounted) {
        // Use pushAndRemoveUntil to clear the navigation stack
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const LoginPage()),
              (Route<dynamic> route) => false,
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('An unexpected error occurred')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Basic null check, though mandatory properties should always be provided
    if (widget.fullName.isEmpty || widget.email.isEmpty) {
      return const Center(child: Text('User data is missing.', style: TextStyle(color: Colors.white)));
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Dashboard', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        actions: const [
          SizedBox(width: 16),
        ],
      ),
      body: Container(
        // Updated gradient: Blue (0xFF027DFF) to Black (0xFF000000)
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _primaryBlue,       // Bright blue for gradient start
              Color(0xFF000000),  // Black for gradient end
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- USER INFO CARD (Transparent Black) ---
                Center(
                  child: Card(
                    // Set card width to 90% of screen width for a responsive look
                    child: Container(
                      width: MediaQuery.of(context).size.width * 0.9,
                      // Ensure the Card's internal content is aligned to the start
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min, // Use minimum space required
                          children: [
                            const Text(
                              'Welcome,',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w300,
                                color: Colors.white70, // Lighter text color for dark background
                              ),
                            ),
                            Text(
                              widget.fullName,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                color: Colors.white, // White for the main name
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              widget.email,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                color: Colors.white60, // Lighter text color for dark background
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    elevation: 8,
                    color: Colors.black.withOpacity(0.3), // Black with low opacity
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: Colors.white.withOpacity(0.1), width: 1), // Subtle white border
                    ),
                  ),
                ),
                // End of User Info Card

                const SizedBox(height: 32),

                // Button Grid Section
                Expanded(
                  child: GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16.0,
                    mainAxisSpacing: 16.0,
                    childAspectRatio: 1.2,
                    children: [
                      _buildDashboardButton(
                        context,
                        Icons.person,
                        'Profile',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const ProfileScreen(),
                            ),
                          );
                        },
                      ),
                      _buildDashboardButton(
                        context,
                        Icons.monetization_on,
                        'Fee List',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const FeeListPage(),
                            ),
                          );
                        },
                      ),
                      _buildDashboardButton(
                        context,
                        Icons.payments,
                        'Payment',
                        onTap: () {
                          // The `EWalletPayPage` is likely what you meant by `pay.dart`
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const EWalletPayPage(),
                            ),
                          );
                        },
                      ),
                      _buildDashboardButton(
                        context,
                        Icons.check_circle_outline,
                        'Payment Status',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const StudentPaymentStatusScreen(),
                            ),
                          );
                        },
                      ),
                      _buildDashboardButton(
                        context,
                        Icons.history,
                        'Transaction History',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const TransactionHistoryPage(),
                            ),
                          );
                        },
                      ),
                      // The Sign Out button is the last item in the grid, styled in red.
                      _buildDashboardButton(
                        context,
                        Icons.logout,
                        'Sign Out',
                        onTap: _signOut,
                        isCritical: true, // This triggers the red styling
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Updated _buildDashboardButton to handle 'isCritical' styling for Sign Out
  Widget _buildDashboardButton(
      BuildContext context,
      IconData icon,
      String label,
      {required VoidCallback onTap, bool isCritical = false}) {
    // Critical (Sign Out): Red Card, White Text/Icon
    // Standard: White Card, Blue Text/Icon
    final Color contentColor = isCritical ? Colors.white : _primaryBlue;
    final Color cardColor = isCritical ? _logoutRed : Colors.white;

    return InkWell(
      onTap: onTap,
      child: Card(
        color: cardColor,
        elevation: 6.0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.0),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 48,
              color: contentColor,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: contentColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
