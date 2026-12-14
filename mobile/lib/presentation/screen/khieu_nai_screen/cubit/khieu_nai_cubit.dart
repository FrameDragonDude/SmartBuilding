import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../common/services/notification_service.dart';
import '../../../../data/repo/complaint_repository.dart';
import '../../../../domain/usecases/create_complaint_usecase.dart';
import '../../../../domain/usecases/get_complaints_usecase.dart';
import 'khieu_nai_state.dart';

class KhieuNaiCubit extends Cubit<KhieuNaiState> {
  final GetComplaintsUseCase getComplaintsUseCase;
  final CreateComplaintUseCase createComplaintUseCase;

  KhieuNaiCubit({
    GetComplaintsUseCase? getComplaintsUseCase,
    CreateComplaintUseCase? createComplaintUseCase,
  })  : getComplaintsUseCase =
            getComplaintsUseCase ?? GetComplaintsUseCase(ComplaintRepository()),
        createComplaintUseCase = createComplaintUseCase ??
            CreateComplaintUseCase(ComplaintRepository()),
        super(KhieuNaiInitial());

  String? _currentApartmentId;

  Future<void> fetchComplaints({
    String residentId = 'Res1',
    String? apartmentId,
    String? filter,
  }) async {
    _currentApartmentId = apartmentId ?? _currentApartmentId;
    emit(KhieuNaiLoading());
    try {
      String? statusParam;
      if (filter == 'Chờ tiếp nhận') statusParam = 'Pending';
      if (filter == 'Đang xử lý') statusParam = 'Processing';
      if (filter == 'Đã hoàn thành') statusParam = 'Resolved';

      final summary = await getComplaintsUseCase.execute(
        residentId: residentId,
        apartmentId: _currentApartmentId,
        status: statusParam,
      );

      emit(
          KhieuNaiLoaded(summary: summary, selectedFilter: filter ?? 'Tất cả'));
    } catch (e) {
      emit(KhieuNaiError(e.toString().replaceAll('Exception: ', '')));
    }
  }

  void filterComplaints(String filter,
      {String residentId = 'Res1', String? apartmentId}) {
    fetchComplaints(
        residentId: residentId,
        apartmentId: apartmentId ?? _currentApartmentId,
        filter: filter);
  }

  Future<void> createComplaint({
    required String residentId,
    String? apartmentId,
    required String title,
    required String content,
    String category = 'Sanitation',
    String? attachedImageUrl,
  }) async {
    try {
      final targetAptId = apartmentId ?? _currentApartmentId;
      final success = await createComplaintUseCase.execute(
        residentId: residentId,
        apartmentId: targetAptId,
        title: title,
        content: content,
        category: category,
        attachedImageUrl: attachedImageUrl,
      );
      if (success) {
        emit(const ComplaintCreatedSuccess(
            "Tạo khiếu nại/phản hồi thành công!"));
        await NotificationService().showNotificationPopup(
          id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
          title: '[Phản hồi mới] $title',
          body:
              'BQL vừa tiếp nhận phản hồi sự cố của bạn. Nhấn để xem trạng thái chi tiết trong ứng dụng.',
        );
        await fetchComplaints(residentId: residentId, apartmentId: targetAptId);
      }
    } catch (e) {
      emit(KhieuNaiError(e.toString().replaceAll('Exception: ', '')));
    }
  }
}
