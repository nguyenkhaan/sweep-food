import 'package:dio/dio.dart';
import 'package:sweepfood/core/network/api_paths.dart';

/// Observes the existing OTP response only on an isolated local test backend.
class LiveOtpCapture extends Interceptor {
  String? _otp;
  static const _issuePaths = {
    ApiPaths.register,
    ApiPaths.registerResendOtp,
    ApiPaths.passwordReset,
    ApiPaths.passwordChange,
    ApiPaths.meEmailRequest,
    ApiPaths.mePhoneRequest,
  };

  bool _isIssue(RequestOptions options) =>
      options.method == 'POST' &&
      _issuePaths.any((path) => options.uri.path.endsWith(path));


  String takeOtp() {
    final otp = _otp;
    _otp = null;
    if (otp == null) {
      throw StateError('No OTP was issued by the local test backend');
    }
    return otp;
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final uri = options.uri;
    if (!{'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host) ||
        !{'http', 'https'}.contains(uri.scheme) || uri.userInfo.isNotEmpty) {
      handler.reject(DioException(
        requestOptions: options,
        error: StateError('Live OTP fixtures require a loopback backend'),
      ));
      return;
    }
    options.followRedirects = false;
    if (_isIssue(options)) _otp = null;
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    final data = response.data;
    if (_isIssue(response.requestOptions) &&
        data is Map &&
        data['otp'] is String) {
      _otp = data['otp'] as String;
    }
    handler.next(response);
  }
}
