import '../../domain/repo/i_complaint_repository.dart';
import '../datasources/complaint_remote_datasource.dart';
import '../model/complaint_data_model.dart';

class ComplaintRepository implements IComplaintRepository {
  final IComplaintRemoteDataSource remoteDataSource;

  ComplaintRepository({IComplaintRemoteDataSource? remoteDataSource})
      : remoteDataSource = remoteDataSource ?? ComplaintRemoteDataSourceImpl();

  @override
  Future<ComplaintSummaryDataModel> getComplaints({
    String residentId = 'Res1',
    String? apartmentId,
    String? category,
    String? status,
  }) {
    return remoteDataSource.getComplaints(
      residentId: residentId,
      apartmentId: apartmentId,
      category: category,
      status: status,
    );
  }

  @override
  Future<bool> createComplaint({
    required String residentId,
    String? apartmentId,
    required String category,
    required String title,
    required String content,
    String? attachedImageUrl,
  }) {
    return remoteDataSource.createComplaint(
      residentId: residentId,
      apartmentId: apartmentId,
      category: category,
      title: title,
      content: content,
      attachedImageUrl: attachedImageUrl,
    );
  }
}
