import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repo/resident_repository.dart';
import '../../../../domain/usecases/get_resident_profile_usecase.dart';
import '../../../../domain/usecases/register_vehicle_usecase.dart';
import 'cu_dan_state.dart';

class CuDanCubit extends Cubit<CuDanState> {
  final ResidentRepository residentRepository;
  final GetResidentProfileUseCase getResidentProfileUseCase;
  final RegisterVehicleUseCase registerVehicleUseCase;

  CuDanCubit({
    ResidentRepository? residentRepository,
    GetResidentProfileUseCase? getResidentProfileUseCase,
    RegisterVehicleUseCase? registerVehicleUseCase,
  })  : residentRepository = residentRepository ?? ResidentRepository(),
        getResidentProfileUseCase = getResidentProfileUseCase ?? GetResidentProfileUseCase(ResidentRepository()),
        registerVehicleUseCase = registerVehicleUseCase ?? RegisterVehicleUseCase(ResidentRepository()),
        super(CuDanInitial());

  Future<void> fetchResidentProfile({String residentId = 'Res1'}) async {
    emit(CuDanLoading());
    try {
      final profile = await getResidentProfileUseCase.execute(residentId);
      emit(CuDanLoaded(profile));
    } catch (e) {
      emit(CuDanError(e.toString().replaceAll('Exception: ', '')));
    }
  }

  Future<void> updateProfile({
    required String residentId,
    required String fullName,
    required String phoneNumber,
    String? email,
    String? avatarUrl,
  }) async {
    try {
      final success = await residentRepository.updateProfile(
        residentId: residentId,
        fullName: fullName,
        phoneNumber: phoneNumber,
        email: email,
        avatarUrl: avatarUrl,
      );
      if (success) {
        await fetchResidentProfile(residentId: residentId);
      }
    } catch (e) {
      emit(CuDanError(e.toString().replaceAll('Exception: ', '')));
    }
  }

  Future<void> registerVehicle({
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
      final success = await registerVehicleUseCase.execute(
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
      if (success) {
        await fetchResidentProfile(residentId: residentId);
      }
    } catch (e) {
      emit(CuDanError(e.toString().replaceAll('Exception: ', '')));
    }
  }
}
