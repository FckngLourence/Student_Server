import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Define the primary blue color for consistency
const Color _primaryBlue = Color(0xFF027DFF);
// Define a secondary light blue/cyan color for text and subtle elements
const Color _secondaryLightBlue = Color(0xFF88D0FF);

// Assuming Supabase is initialized in your main.dart file.
final supabase = Supabase.instance.client;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _fullNameController = TextEditingController();
  final _roleController = TextEditingController();
  final _yearController = TextEditingController();
  final _courseController = TextEditingController();
  final _addressController = TextEditingController();
  final _contactNoController = TextEditingController();

  String _currentRole = 'Loading...';
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw Exception('User is not logged in');
      }

      // --- 1. Fetch main profile and role ---
      final profileResponse = await supabase
          .from('profiles')
          .select('full_name, role')
          .eq('id', user.id)
          .limit(1)
          .maybeSingle();

      if (profileResponse == null) {
        throw Exception('Profile record not found for user.');
      }

      _fullNameController.text = profileResponse['full_name'] as String? ?? '';
      _currentRole = profileResponse['role'] as String? ?? 'Unknown';
      _roleController.text = _currentRole;

      // --- 2. Clear all role-specific controllers before populating ---
      _yearController.clear();
      _courseController.clear();
      _addressController.clear();
      _contactNoController.clear();

      // --- 3. Fetch data from the role-specific table ---
      if (_currentRole == 'student') {
        final studentInfoResponse = await supabase
            .from('student_info')
            .select('year, course, address, contact_no')
            .eq('student_id', user.id)
            .maybeSingle();

        if (studentInfoResponse != null) {
          // 'year' is int4 in DB, converting to String
          _yearController.text = (studentInfoResponse['year'] as int?)?.toString() ?? '';
          _courseController.text = studentInfoResponse['course'] as String? ?? '';
          _addressController.text = studentInfoResponse['address'] as String? ?? '';
          _contactNoController.text = studentInfoResponse['contact_no'] as String? ?? '';
        }
      } else if (_currentRole == 'admin') {
        final adminInfoResponse = await supabase
            .from('admin_info')
            .select('address, contact_no')
            .eq('admin_id', user.id)
            .maybeSingle();

        if (adminInfoResponse != null) {
          _addressController.text = adminInfoResponse['address'] as String? ?? '';
          _contactNoController.text = adminInfoResponse['contact_no'] as String? ?? '';
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error fetching profile: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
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

  Future<void> _updateProfile() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
    });

    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw Exception('User is not logged in');
      }

      // --- 1. Update main profile data ---
      final Map<String, dynamic> profileUpdates = {
        'full_name': _fullNameController.text,
      };

      // Only allow admins to update their role
      if (_currentRole == 'admin') {
        profileUpdates['role'] = _roleController.text;
      }

      await supabase
          .from('profiles')
          .update(profileUpdates)
          .eq('id', user.id);

      // --- 2. Update the role-specific data using upsert ---
      if (_currentRole == 'student') {
        // Explicitly handle empty string for 'year' to ensure it's saved as null if empty
        final int? parsedYear = _yearController.text.isNotEmpty
            ? int.tryParse(_yearController.text)
            : null;

        final studentData = {
          'student_id': user.id,
          'year': parsedYear,
          'course': _courseController.text,
          'address': _addressController.text,
          'contact_no': _contactNoController.text,
        };
        await supabase
            .from('student_info')
            .upsert(studentData, onConflict: 'student_id');
      } else if (_currentRole == 'admin') {
        final adminData = {
          'admin_id': user.id,
          'address': _addressController.text,
          'contact_no': _contactNoController.text,
        };
        await supabase
            .from('admin_info')
            .upsert(adminData, onConflict: 'admin_id');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating profile: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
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
  void dispose() {
    _fullNameController.dispose();
    _roleController.dispose();
    _yearController.dispose();
    _courseController.dispose();
    _addressController.dispose();
    _contactNoController.dispose();
    super.dispose();
  }

  // Helper method to create a themed TextFormField
  Widget _buildTextFormField({
    required TextEditingController controller,
    required String labelText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool readOnly = false,
  }) {
    // Define the border style once
    final outlineBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      // Use white with opacity for the border
      borderSide: BorderSide(color: Colors.white.withOpacity(0.4), width: 1),
    );

    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      readOnly: readOnly,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), // <-- Updated text style
      decoration: InputDecoration(
        labelText: labelText,
        labelStyle: const TextStyle(
          color: Colors.white, // <-- Updated label color to white
          fontWeight: FontWeight.bold, // <-- Updated label to bold
        ),
        border: outlineBorder,
        enabledBorder: outlineBorder,
        focusedBorder: outlineBorder.copyWith(
          borderSide: const BorderSide(color: _primaryBlue, width: 2),
        ),
        prefixIcon: Icon(icon, color: _primaryBlue),
        filled: true,
        fillColor: Colors.black.withOpacity(0.5), // Increased opacity for better field contrast
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black, // <-- Ensure scaffold background is black
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'Edit Profile',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Container(
        // Background gradient from the dashboard
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              _primaryBlue,
              Color(0xFF000000),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        // Moved SingleChildScrollView inside the Container
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Added padding to account for the transparent AppBar height
              const SizedBox(height: 70),

              _isLoading
                  ? const Center(
                child: Padding(
                  padding: EdgeInsets.only(top: 50.0),
                  child: CircularProgressIndicator(color: _primaryBlue),
                ),
              )
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // -------------------------
                  // Profile Image Placeholder
                  // -------------------------
                  Center(
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _primaryBlue.withOpacity(0.2),
                        border: Border.all(color: Colors.white, width: 3), // <-- Updated border color to white
                      ),
                      child: const Icon(
                        Icons.account_circle,
                        size: 70,
                        color: Colors.white, // <-- Updated icon color to white
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // -------------------------
                  // General Info Fields
                  // -------------------------
                  _buildTextFormField(
                    controller: _fullNameController,
                    labelText: 'Full Name',
                    icon: Icons.person,
                  ),
                  const SizedBox(height: 16),
                  _buildTextFormField(
                    controller: _roleController,
                    labelText: 'Role',
                    icon: Icons.person_pin,
                    readOnly: _currentRole != 'admin',
                  ),
                  const SizedBox(height: 16),

                  // -------------------------
                  // Role-Specific Fields
                  // -------------------------
                  if (_currentRole == 'student')
                    Column(
                      children: [
                        _buildTextFormField(
                          controller: _yearController,
                          labelText: 'Year',
                          icon: Icons.numbers,
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 16),
                        _buildTextFormField(
                          controller: _courseController,
                          labelText: 'Course',
                          icon: Icons.school,
                        ),
                      ],
                    ),
                  if (_currentRole == 'student' || _currentRole == 'admin')
                    Column(
                      children: [
                        if (_currentRole == 'student') const SizedBox(height: 16),
                        _buildTextFormField(
                          controller: _addressController,
                          labelText: 'Address',
                          icon: Icons.location_on,
                        ),
                        const SizedBox(height: 16),
                        _buildTextFormField(
                          controller: _contactNoController,
                          labelText: 'Contact Number',
                          icon: Icons.phone,
                          keyboardType: TextInputType.phone,
                        ),
                      ],
                    ),

                  const SizedBox(height: 32),

                  // -------------------------
                  // Save Changes Button
                  // -------------------------
                  ElevatedButton(
                    onPressed: _isLoading ? null : _updateProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryBlue,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 5,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2), // <-- Updated loading color to white
                    )
                        : const Text(
                      'Save Changes',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 32), // <-- Added padding at the bottom to ensure scrollability and no white space
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
