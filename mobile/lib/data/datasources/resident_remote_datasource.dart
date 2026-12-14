import 'package:dio/dio.dart';
import '../../common/network/api_client.dart';
import '../model/resident_profile_model.dart';
import '../url/api_urls.dart';

abstract class IResidentRemoteDataSource {
  Future<ResidentProfileDataModel> getResidentProfile(String residentId);

  Future<bool> updateProfile({
    required String residentId,
    required String fullName,
    required String phoneNumber,
    String? email,
    String? avatarUrl,
  });

  Future<bool> registerVehicle({
    required String residentId,
    String? apartmentId,
    required String vehicleType,
    required String licensePlate,
    String? rfidCardCode,
    String? brand,
    String? slotCode,
    required String registrationPaperUrl,
    required String vehicleImageUrl,
  });

  Future<String> uploadVehicleImage(String filePath);
}

class ResidentRemoteDataSourceImpl implements IResidentRemoteDataSource {
  final ApiClient apiClient;

  ResidentRemoteDataSourceImpl({ApiClient? apiClient}) : apiClient = apiClient ?? ApiClient();

  @override
  Future<ResidentProfileDataModel> getResidentProfile(String residentId) async {
    try {
      final response = await apiClient.dio.get(ApiUrls.residentProfile(residentId));
      return ResidentProfileDataModel.fromJson(response.data);
    } catch (e) {
      throw Exception('Không thể tải thông tin cư dân: $e');
    }
  }

  @override
  Future<bool> updateProfile({
    required String residentId,
    required String fullName,
    required String phoneNumber,
    String? email,
    String? avatarUrl,
  }) async {
    try {
      final response = await apiClient.dio.put(
        '/residents/$residentId/profile',
        data: {
          'fullName': fullName,
          'phoneNumber': phoneNumber,
          'email': email,
          'avatarUrl': avatarUrl,
        },
      );
      return response.statusCode == 200;
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? 'Cập nhật hồ sơ thất bại!';
      throw Exception(msg);
    } catch (e) {
      throw Exception('Lỗi cập nhật hồ sơ: $e');
    }
  }

  @override
  Future<bool> registerVehicle({
    required String residentId,
    String? apartmentId,
    required String vehicleType,
    required String licensePlate,
    String? rfidCardCode,
    String? brand,
    String? slotCode,
    required String registrationPaperUrl,
    required String vehicleImageUrl,
  }) async {
    try {
      final response = await apiClient.dio.post(
        ApiUrls.registerVehicle,
        data: {
          'residentId': residentId,
          if (apartmentId != null) 'apartmentId': apartmentId,
          'vehicleType': vehicleType,
          'licensePlate': licensePlate,
          if (rfidCardCode != null) 'rfidCardCode': rfidCardCode,
          'brand': brand,
          'slotCode': slotCode,
          'registrationPaperUrl': registrationPaperUrl,
          'vehicleImageUrl': vehicleImageUrl,
        },
      );
      return response.statusCode == 201 || response.statusCode == 200;
    } on DioException catch (e) {
      final data = e.response?.data;
      final message = data is Map
          ? data['message'] ?? data['detail'] ?? data['title']
          : null;
      throw Exception(message is String ? message : 'Đăng ký phương tiện thất bại!');
    } catch (e) {
      throw Exception('Lỗi đăng ký phương tiện: $e');
    }
  }

  @override
  Future<String> uploadVehicleImage(String filePath) async {
    try {
      final response = await apiClient.dio.post(
        ApiUrls.uploadVehicleImage,
        data: FormData.fromMap({
          'file': await MultipartFile.fromFile(filePath),
        }),
        options: Options(contentType: 'multipart/form-data'),
      );
      final data = response.data;
      if (data is Map && data['url'] is String) {
        return data['url'] as String;
      }
      throw Exception('Máy chủ không trả về đường dẫn ảnh.');
    } on DioException catch (e) {
      final data = e.response?.data;
      final message = data is Map
          ? data['message'] ?? data['detail'] ?? data['title']
          : null;
      throw Exception(message ?? 'Tải ảnh phương tiện thất bại.');
    }
  }
}
