import 'package:flutter/material.dart';
import '../../../configs/theme/app_color.dart';
import '../../../data/datasources/auth_remote_datasource.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _contactFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _contactController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _authDataSource = AuthRemoteDataSourceImpl();

  bool _otpRequested = false;
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  String? _debugOtp;

  @override
  void dispose() {
    _contactController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateContact(String? value) {
    final contact = value?.trim() ?? '';
    final isEmail = contact.contains('@');
    final validEmail = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(contact);
    final normalizedPhone = contact.replaceAll(RegExp(r'[\s\-().]'), '');
    final validPhone =
        RegExp(r'^(?:0\d{9}|\+84\d{9})$').hasMatch(normalizedPhone);

    if (contact.isEmpty) return 'Vui lòng nhập email hoặc số điện thoại.';
    if (isEmail ? !validEmail : !validPhone) {
      return 'Vui lòng nhập email hoặc số điện thoại hợp lệ.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.length < 8 || password.length > 128) {
      return 'Mật khẩu phải có từ 8 đến 128 ký tự.';
    }
    if (!RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Cần có chữ hoa, chữ thường và chữ số.';
    }
    return null;
  }

  Future<void> _requestOtp() async {
    if (!_contactFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final result = await _authDataSource.requestPasswordReset(
        _contactController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _otpRequested = true;
        _debugOtp = result['debugOtp'] as String?;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(result['message'] as String? ?? 'Đã yêu cầu gửi mã OTP.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resetPassword() async {
    if (!_resetFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final message = await _authDataSource.confirmPasswordReset(
        contact: _contactController.text.trim(),
        otp: _otpController.text.trim(),
        newPassword: _passwordController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: AppColors.tertiary),
      );
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
        backgroundColor: AppColors.warningRed,
      ),
    );
  }

  InputDecoration _decoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: AppColors.textSecondary),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.secondary, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Quên mật khẩu'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.lock_reset_rounded,
                    color: AppColors.secondary,
                    size: 56,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Đặt lại mật khẩu',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Nhập email hoặc số điện thoại đã đăng ký để nhận mã OTP.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 28),
                  Form(
                    key: _contactFormKey,
                    child: TextFormField(
                      controller: _contactController,
                      enabled: !_otpRequested && !_isLoading,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      decoration: _decoration(
                        hint: 'Email hoặc số điện thoại',
                        icon: Icons.person_outline,
                      ),
                      validator: _validateContact,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_otpRequested) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _isLoading
                            ? null
                            : () => setState(() {
                                  _otpRequested = false;
                                  _debugOtp = null;
                                }),
                        child: const Text('Đổi email / số điện thoại'),
                      ),
                    ),
                    Form(
                      key: _resetFormKey,
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _otpController,
                            keyboardType: TextInputType.number,
                            maxLength: 6,
                            decoration: _decoration(
                              hint: 'Mã OTP gồm 6 chữ số',
                              icon: Icons.verified_user_outlined,
                            ),
                            validator: (value) {
                              if (value == null ||
                                  !RegExp(r'^\d{6}$').hasMatch(value.trim())) {
                                return 'Vui lòng nhập mã OTP gồm 6 chữ số.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: !_isPasswordVisible,
                            textInputAction: TextInputAction.next,
                            decoration: _decoration(
                              hint: 'Mật khẩu mới',
                              icon: Icons.lock_outline,
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () =>
                                      _isPasswordVisible = !_isPasswordVisible,
                                ),
                                icon: Icon(
                                  _isPasswordVisible
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            validator: _validatePassword,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _confirmPasswordController,
                            obscureText: true,
                            textInputAction: TextInputAction.done,
                            decoration: _decoration(
                              hint: 'Xác nhận mật khẩu mới',
                              icon: Icons.lock_outline,
                            ),
                            validator: (value) {
                              if (value != _passwordController.text) {
                                return 'Mật khẩu xác nhận không khớp.';
                              }
                              return null;
                            },
                            onFieldSubmitted: (_) => _resetPassword(),
                          ),
                        ],
                      ),
                    ),
                    if (_debugOtp != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.electricOrangeBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'OTP môi trường phát triển: $_debugOtp',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.textPrimary),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isLoading
                        ? null
                        : (_otpRequested ? _resetPassword : _requestOtp),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            _otpRequested ? 'ĐẶT LẠI MẬT KHẨU' : 'GỬI MÃ OTP',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
