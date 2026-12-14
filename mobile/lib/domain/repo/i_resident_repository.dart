import '../../data/model/resident_profile_model.dart';

abstract class IResidentRepository {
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
