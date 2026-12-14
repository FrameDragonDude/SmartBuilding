import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../configs/theme/app_color.dart';
import 'cubit/khieu_nai_cubit.dart';
import 'cubit/khieu_nai_state.dart';
import 'widgets/complaint_header.dart';
import 'widgets/complaint_stats_section.dart';
import 'widgets/complaint_filter_chips.dart';
import 'widgets/complaint_card.dart';
import 'widgets/floating_report_button.dart';

class KhieuNaiScreen extends StatelessWidget {
  final String? residentId;
  final String? apartmentId;

  const KhieuNaiScreen({super.key, this.residentId, this.apartmentId});

  ComplaintStatusType _getStatusType(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return ComplaintStatusType.pending;
      case 'assigned':
        return ComplaintStatusType.assigned;
      case 'processing':
        return ComplaintStatusType.processing;
      case 'resolved':
      case 'closed':
        return ComplaintStatusType.completed;
      default:
        return ComplaintStatusType.pending;
    }
  }

  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Chờ tiếp nhận';
      case 'assigned':
        return 'Đã phân công';
      case 'processing':
        return 'Đang xử lý';
      case 'resolved':
        return 'Đã giải quyết';
      case 'closed':
        return 'Đã đóng';
      default:
        return 'Chờ tiếp nhận';
    }
  }

  void _showCreateComplaintModal(
    BuildContext parentContext, {
    required String residentId,
    String? apartmentId,
  }) {
    final titleController = TextEditingController();
    final contentController = TextEditingController();
    final customCategoryController = TextEditingController();
    String selectedCategory = 'Sanitation';
    XFile? selectedImageFile;
    final ImagePicker picker = ImagePicker();
    final cubit = parentContext.read<KhieuNaiCubit>();

    showModalBottomSheet(
      context: parentContext,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bottomSheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Future<void> pickImage(ImageSource source) async {
              try {
                final XFile? image = await picker.pickImage(
                  source: source,
                  maxWidth: 1024,
                  maxHeight: 1024,
                  imageQuality: 80,
                );
                if (image != null) {
                  setModalState(() {
                    selectedImageFile = image;
                  });
                }
              } catch (_) {}
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Gửi phản ánh sự cố mới',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 12),

                    // Category Selector Dropdown
                    const Text('Danh mục sự cố:',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCategory,
                      decoration: InputDecoration(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'Sanitation',
                            child: Text('Vệ sinh môi trường')),
                        DropdownMenuItem(
                            value: 'Noise', child: Text('Tiếng ồn & An ninh')),
                        DropdownMenuItem(
                            value: 'FacilityDamage',
                            child: Text('Hỏng hóc hạ tầng & Thiết bị')),
                        DropdownMenuItem(
                            value: 'Security', child: Text('An ninh & Thẻ từ')),
                        DropdownMenuItem(
                            value: 'Other',
                            child: Text('Khác (Tự nhập danh mục)')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => selectedCategory = val);
                        }
                      },
                    ),
                    if (selectedCategory == 'Other') ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: customCategoryController,
                        decoration: InputDecoration(
                          hintText: 'Nhập tên danh mục sự cố mới...',
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),

                    // Title TextField
                    const Text('Tiêu đề phản ánh:',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: titleController,
                      decoration: InputDecoration(
                        hintText: 'Ví dụ: Đèn hành lang tầng 3 bị hỏng...',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Content TextField
                    const Text('Nội dung chi tiết:',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: contentController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText:
                            'Mô tả chi tiết vị trí và tình trạng sự cố...',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Image Attachment Section
                    const Text('Hình ảnh đính kèm minh chứng:',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    if (selectedImageFile != null) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              File(selectedImageFile!.path),
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: GestureDetector(
                              onTap: () {
                                setModalState(() {
                                  selectedImageFile = null;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close,
                                    color: Colors.white, size: 18),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => pickImage(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_outlined,
                                  size: 18, color: AppColors.secondary),
                              label: const Text('Thư viện ảnh',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.secondary)),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                    color: AppColors.secondary),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => pickImage(ImageSource.camera),
                              icon: const Icon(Icons.camera_alt_outlined,
                                  size: 18, color: AppColors.secondary),
                              label: const Text('Chụp ảnh',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.secondary)),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                    color: AppColors.secondary),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),

                    // Submit Button
                    ElevatedButton.icon(
                      onPressed: () async {
                        if (titleController.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Vui lòng nhập tiêu đề phản ánh!')),
                          );
                          return;
                        }

                        final finalCategory = (selectedCategory == 'Other' &&
                                customCategoryController.text.trim().isNotEmpty)
                            ? customCategoryController.text.trim()
                            : selectedCategory;

                        // Generate an image URL for the attached image or sample photo
                        String? imageUrl;
                        if (selectedImageFile != null) {
                          imageUrl =
                              'https://storage.bms.vn/complaints/res_${DateTime.now().millisecondsSinceEpoch}.jpg';
                        }

                        Navigator.pop(context); // Close bottom sheet

                        await cubit.createComplaint(
                          residentId: residentId,
                          apartmentId: apartmentId,
                          title: titleController.text.trim(),
                          content: contentController.text.trim(),
                          category: finalCategory,
                          attachedImageUrl: imageUrl,
                        );
                      },
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: const Text('GỬI PHẢN ÁNH SỰ CỐ',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentResId = residentId ?? 'Res1';
    return BlocProvider(
      create: (context) => KhieuNaiCubit()
        ..fetchComplaints(residentId: currentResId, apartmentId: apartmentId),
      child: Scaffold(
        backgroundColor: AppColors.background,
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton: Builder(
          builder: (scaffoldContext) {
            return FloatingReportButton(
              onPressed: () {
                _showCreateComplaintModal(
                  scaffoldContext,
                  residentId: currentResId,
                  apartmentId: apartmentId,
                );
              },
            );
          },
        ),
        body: BlocConsumer<KhieuNaiCubit, KhieuNaiState>(
          listener: (context, state) {
            if (state is KhieuNaiError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: Colors.redAccent,
                ),
              );
            } else if (state is ComplaintCreatedSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.tertiary,
                ),
              );
            }
          },
          builder: (context, state) {
            if (state is KhieuNaiLoading) {
              return const Center(child: CircularProgressIndicator());
            } else if (state is KhieuNaiLoaded) {
              final summary = state.summary;
              final complaints = summary.complaints;

              final cardDataList = complaints.map((item) {
                return ComplaintCardData(
                  code: item.id,
                  location: 'Căn ${item.apartmentNumber}',
                  title: item.title,
                  description: item.content,
                  status: _getStatusType(item.status),
                  statusText: _getStatusText(item.status),
                  timeText: item.createdAt,
                  imageUrl: item.attachedImageUrl,
                  attachmentText:
                      item.attachedImageUrl != null ? '1 ảnh đính kèm' : null,
                );
              }).toList();

              return RefreshIndicator(
                onRefresh: () async {
                  await context.read<KhieuNaiCubit>().fetchComplaints(
                        residentId: currentResId,
                        apartmentId: apartmentId,
                      );
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      const ComplaintHeader(),
                      const SizedBox(height: 16),

                      // Stats Cards Section
                      ComplaintStatsSection(
                        totalCount: summary.totalCount,
                        processingCount:
                            summary.pendingCount + summary.processingCount,
                        completedCount: summary.resolvedCount,
                      ),
                      const SizedBox(height: 16),

                      // Category Filter Chips
                      ComplaintFilterChips(
                        selectedFilter: state.selectedFilter,
                        onFilterSelected: (filter) {
                          context.read<KhieuNaiCubit>().filterComplaints(
                                filter,
                                residentId: currentResId,
                                apartmentId: apartmentId,
                              );
                        },
                      ),
                      const SizedBox(height: 16),

                      // List of Complaint Cards
                      if (cardDataList.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Text('Không có khiếu nại/phản hồi nào'),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: cardDataList.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            return ComplaintCard(
                              data: cardDataList[index],
                              onTap: () => _showComplaintDetailDialog(
                                  context, cardDataList[index]),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              );
            }

            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
  }

  void _showComplaintDetailDialog(
      BuildContext context, ComplaintCardData data) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.lightSlateContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                data.code,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.secondary),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                data.title,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.lightBlueContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _buildDetailRow('Vị trí:', data.location),
                    const Divider(height: 12),
                    _buildDetailRow(
                        'Thời gian gửi:', data.timeText ?? 'Gần đây'),
                    const Divider(height: 12),
                    _buildDetailRow('Trạng thái xử lý:', data.statusText),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Nội dung phản ánh:',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                data.description,
                style: const TextStyle(
                    fontSize: 13, height: 1.4, color: AppColors.textSecondary),
              ),
              if (data.imageUrl != null && data.imageUrl!.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text(
                  'Hình ảnh minh chứng:',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    data.imageUrl!,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 120,
                      color: AppColors.lightSlateContainer,
                      child: const Center(
                        child: Icon(Icons.broken_image_outlined,
                            size: 40, color: Colors.grey),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.secondary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style:
                const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
