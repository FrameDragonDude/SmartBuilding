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
    required String vehicleType,
    required String licensePlate,
    required String rfidCardCode,
    String? brand,
    String? slotCode,
  });
}
