import '../repo/i_resident_repository.dart';

class RegisterVehicleUseCase {
  final IResidentRepository repository;

  RegisterVehicleUseCase(this.repository);

  Future<bool> execute({
    required String residentId,
    String? apartmentId,
    required String vehicleType,
    required String licensePlate,
    String? rfidCardCode,
    String? brand,
    String? slotCode,
    required String registrationPaperUrl,
    required String vehicleImageUrl,
  }) {
    return repository.registerVehicle(
      residentId: residentId,
      apartmentId: apartmentId,
      vehicleType: vehicleType,
      licensePlate: licensePlate,
      rfidCardCode: rfidCardCode,
      brand: brand,
      slotCode: slotCode,
      registrationPaperUrl: registrationPaperUrl,
      vehicleImageUrl: vehicleImageUrl,
    );
  }
}
