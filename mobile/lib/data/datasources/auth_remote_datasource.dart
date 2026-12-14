import 'package:dio/dio.dart';
import '../../common/network/api_client.dart';
import '../model/auth_models.dart';
import '../url/api_urls.dart';

abstract class IAuthRemoteDataSource {
  Future<AuthResponseModel> login(LoginRequestModel request);
  Future<AuthResponseModel> register(RegisterRequestModel request);
  Future<Map<String, dynamic>> requestPasswordReset(String contact);
  Future<String> confirmPasswordReset({
    required String contact,
    required String otp,
    required String newPassword,
  });
}

class AuthRemoteDataSourceImpl implements IAuthRemoteDataSource {
  final ApiClient apiClient;

  AuthRemoteDataSourceImpl({ApiClient? apiClient}) : apiClient = apiClient ?? ApiClient();

  @override
  Future<AuthResponseModel> login(LoginRequestModel request) async {
    try {
      final response = await apiClient.dio.post(
        ApiUrls.login,
        data: request.toJson(),
      );
      return AuthResponseModel.fromJson(response.data);
    } on DioException catch (e) {
      final data = e.response?.data;
      String? message;
      if (data is Map) {
        final value = data['message'] ?? data['detail'];
        if (value is String) message = value;
      } else if (data is String && data.trim().isNotEmpty) {
        message = data.trim();
      }
      throw Exception(message ?? 'Tên đăng nhập hoặc mật khẩu không chính xác!');
    } catch (e) {
      throw Exception('Không thể kết nối đến server: $e');
    }
  }

  @override
  Future<AuthResponseModel> register(RegisterRequestModel request) async {
    try {
      final response = await apiClient.dio.post(
        ApiUrls.register,
        data: request.toJson(),
      );
      return AuthResponseModel.fromJson(response.data);
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? e.response?.data?['detail'] ?? 'Đăng ký thất bại!';
      throw Exception(msg);
    } catch (e) {
      throw Exception('Lỗi đăng ký tài khoản: $e');
    }
  }

  @override
  Future<Map<String, dynamic>> requestPasswordReset(String contact) async {
    try {
      final response = await apiClient.dio.post(
        ApiUrls.requestPasswordReset,
        data: {'contact': contact},
      );
      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (e) {
      final data = e.response?.data;
      final message = data is Map
          ? data['message'] ?? data['title'] ?? data['detail']
          : null;
      throw Exception(message ?? 'Không thể gửi mã OTP.');
    } catch (e) {
      throw Exception('Không thể kết nối đến server: $e');
    }
  }

  @override
  Future<String> confirmPasswordReset({
    required String contact,
    required String otp,
    required String newPassword,
  }) async {
    try {
      final response = await apiClient.dio.post(
        ApiUrls.confirmPasswordReset,
        data: {
          'contact': contact,
          'otp': otp,
          'newPassword': newPassword,
        },
      );
      return response.data['message'] as String? ??
          'Đặt lại mật khẩu thành công.';
    } on DioException catch (e) {
      final data = e.response?.data;
      final message = data is Map
          ? data['message'] ?? data['title'] ?? data['detail']
          : null;
      throw Exception(message ?? 'Không thể đặt lại mật khẩu.');
    } catch (e) {
      throw Exception('Không thể kết nối đến server: $e');
    }
  }
}
