import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/blazeup_api.dart';

/// Đăng nhập 2 bước như app BlazeUp: 1. email → danh sách tenant;
/// 2. chọn tenant + mật khẩu. Đăng nhập 1 lần, mật khẩu lưu trên máy.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.state});
  final AppState state;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final _email = TextEditingController(text: widget.state.blazeup.email);
  final _password = TextEditingController();
  final _otp = TextEditingController();
  List<TenantOption>? _tenants;
  TenantOption? _tenant;
  bool _busy = false;
  bool _obscure = true;
  bool _otpStep = false; // đang nhập mã 2FA
  bool _emailFactor = true; // true: mã gửi email; false: app xác thực
  String _otpEmail = '';
  String? _error;
  String? _info;

  BlazeupApi get api => widget.state.blazeup;
  bool get _step2 => _tenants != null;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Nhập email');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final list = await api.fetchTenants(email);
      setState(() {
        _tenants = list;
        _tenant = list.where((t) => t.id == api.tenantId).firstOrNull ??
            list.firstOrNull;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _login() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (password.isEmpty) {
      setState(() => _error = 'Nhập mật khẩu');
      return;
    }
    if ((_tenants?.isNotEmpty ?? false) && _tenant == null) {
      setState(() => _error = 'Chọn tenant');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final more = await api.login(
        email: email,
        password: password,
        tenant: _tenant,
      );
      if (more != null) {
        setState(() {
          _tenants = more;
          _tenant = more.firstOrNull;
          _error = 'Chọn tenant rồi bấm Đăng nhập';
        });
        return;
      }
      widget.state.changed();
    } on TwoFactorRequired catch (tf) {
      // Tài khoản bật 2FA: luôn mở ô nhập mã.
      _otpStep = true;
      _otpEmail = tf.email;
      _emailFactor = tf.emailFactor;
      if (tf.emailFactor) {
        // Thử gửi mã qua email; nếu lỗi (endpoint có thể hỏng) vẫn cho nhập mã.
        try {
          await api.requestEmailOtp();
          _info = 'Đã gửi mã xác thực tới email $_otpEmail';
          _error = null;
        } catch (e) {
          _info = null;
          _error = 'Không gửi được mã tự động ($e).\n'
              'Nhập mã bạn nhận trong email, hoặc bấm "Gửi lại mã".';
        }
      } else {
        _info = 'Nhập mã từ app xác thực (Authenticator).';
        _error = null;
      }
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otp.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Nhập mã xác thực');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.completeTwoFactor(code);
      widget.state.changed();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendOtp() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.requestEmailOtp();
      if (mounted) setState(() => _info = 'Đã gửi lại mã tới $_otpEmail');
    } catch (e) {
      if (mounted) setState(() => _error = 'Gửi lại mã lỗi: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back() => setState(() {
        _tenants = null;
        _tenant = null;
        _otpStep = false;
        _otp.clear();
        _password.clear();
        _error = null;
        _info = null;
      });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tenants = _tenants ?? const <TenantOption>[];
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.schedule, size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    'Chấm Công',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Đăng nhập bằng tài khoản BlazeUp',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _email,
                    enabled: !_step2,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.email],
                    onSubmitted: (_) => _continue(),
                    decoration: InputDecoration(
                      labelText: 'Email',
                      border: const OutlineInputBorder(),
                      suffixIcon: _step2
                          ? IconButton(
                              tooltip: 'Đổi email',
                              onPressed: _busy ? null : _back,
                              icon: const Icon(Icons.edit_outlined),
                            )
                          : null,
                    ),
                  ),
                  if (_otpStep) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _otp,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      onSubmitted: (_) => _verifyOtp(),
                      decoration: InputDecoration(
                        labelText: _emailFactor
                            ? 'Mã xác thực (gửi qua email)'
                            : 'Mã xác thực (app Authenticator)',
                        hintText: _emailFactor
                            ? 'Nhập mã trong email'
                            : 'Nhập mã 6 số từ app',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    if (_emailFactor) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _busy ? null : _resendOtp,
                          child: const Text('Gửi lại mã'),
                        ),
                      ),
                    ],
                  ] else if (_step2) ...[
                    if (tenants.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<TenantOption>(
                        isExpanded: true,
                        initialValue: _tenant,
                        decoration: const InputDecoration(
                          labelText: 'Tenant',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final t in tenants)
                            DropdownMenuItem(value: t, child: Text(t.name)),
                        ],
                        onChanged:
                            _busy ? null : (v) => setState(() => _tenant = v),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: _obscure,
                      autofocus: true,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                    ),
                  ],
                  if (_info != null) ...[
                    const SizedBox(height: 12),
                    Text(_info!,
                        style: TextStyle(color: theme.colorScheme.primary)),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : (_otpStep
                            ? _verifyOtp
                            : (_step2 ? _login : _continue)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_otpStep
                              ? 'Xác nhận'
                              : (_step2 ? 'Đăng nhập' : 'Tiếp tục')),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Đăng nhập 1 lần. Mật khẩu lưu an toàn trên máy để tự đăng '
                    'nhập lại khi phiên hết hạn.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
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
