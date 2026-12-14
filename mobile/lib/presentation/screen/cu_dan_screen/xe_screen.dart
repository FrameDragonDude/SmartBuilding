import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../configs/theme/app_color.dart';
import '../../../data/model/resident_profile_model.dart';
import '../../../data/repo/resident_repository.dart';

class XeScreen extends StatefulWidget {
  final String residentId;
  final String? apartmentId;
  final List<ResidentVehicleModel> vehicles;

  const XeScreen({
    super.key,
    required this.residentId,
    this.apartmentId,
    required this.vehicles,
  });

  @override
  State<XeScreen> createState() => _XeScreenState();
}

class _XeScreenState extends State<XeScreen> {
  Future<void> _openRegistrationForm() async {
    final registered = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _VehicleRegistrationForm(
        residentId: widget.residentId,
        apartmentId: widget.apartmentId,
      ),
    );
    if (registered == true && mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Phương tiện & Thẻ RFID'),
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0.5,
      ),
      body: widget.vehicles.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Bạn chưa đăng ký phương tiện nào.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: widget.vehicles.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) =>
                  _VehicleCard(vehicle: widget.vehicles[index]),
            ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: ElevatedButton.icon(
          onPressed: _openRegistrationForm,
          icon: const Icon(Icons.add),
          label: const Text('Đăng ký phương tiện mới'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.secondary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  final ResidentVehicleModel vehicle;

  const _VehicleCard({required this.vehicle});

  @override
  Widget build(BuildContext context) {
    final vehicleTypeLabel = switch (vehicle.vehicleType) {
      'Car' => 'Ô tô',
      'Motorbike' => 'Xe máy',
      'ElectricBicycle' => 'Xe đạp điện',
      _ => vehicle.vehicleType,
    };
    final parkingLocation =
        vehicle.slotCode == null || vehicle.slotCode!.isEmpty
            ? 'Chưa được phân ô đỗ tầng hầm'
            : '${vehicle.basementLevel ?? 'Tầng hầm'} · Ô ${vehicle.slotCode}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.directions_car, color: AppColors.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  vehicle.brand?.isNotEmpty == true
                      ? '$vehicleTypeLabel ${vehicle.brand}'
                      : vehicleTypeLabel,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                vehicle.isActive ? 'Đang hoạt động' : 'Đã ngừng',
                style: TextStyle(
                  color: vehicle.isActive ? AppColors.mintGreen : Colors.grey,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Biển số: ${vehicle.licensePlate}',
            style: const TextStyle(
              color: AppColors.secondary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightBlueContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: SelectableText(
              'Mã thẻ RFID: ${vehicle.rfidCardCode}',
              style: const TextStyle(
                color: AppColors.secondary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.local_parking,
                  size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  parkingLocation,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
          if (vehicle.registrationPaperUrl != null ||
              vehicle.vehicleImageUrl != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (vehicle.registrationPaperUrl != null)
                  Expanded(
                    child: _VehicleImage(
                      label: 'Ảnh cà-vẹt',
                      url: vehicle.registrationPaperUrl!,
                    ),
                  ),
                if (vehicle.registrationPaperUrl != null &&
                    vehicle.vehicleImageUrl != null)
                  const SizedBox(width: 10),
                if (vehicle.vehicleImageUrl != null)
                  Expanded(
                    child: _VehicleImage(
                      label: 'Ảnh phương tiện',
                      url: vehicle.vehicleImageUrl!,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _VehicleImage extends StatelessWidget {
  final String label;
  final String url;

  const _VehicleImage({required this.label, required this.url});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style:
                const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            url,
            height: 110,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              height: 110,
              color: AppColors.lightSlateContainer,
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined),
            ),
          ),
        ),
      ],
    );
  }
}

class _VehicleRegistrationForm extends StatefulWidget {
  final String residentId;
  final String? apartmentId;

  const _VehicleRegistrationForm({
    required this.residentId,
    this.apartmentId,
  });

  @override
  State<_VehicleRegistrationForm> createState() =>
      _VehicleRegistrationFormState();
}

class _VehicleRegistrationFormState extends State<_VehicleRegistrationForm> {
  static const _maxImageBytes = 10 * 1024 * 1024;
  static final _platePattern = RegExp(r'^\d{2}[A-Z]{1,2}\d?-\d{3}\.?\d{2}$');
  static const _vehicleTypes = {
    'Motorbike': 'Xe máy',
    'Car': 'Ô tô',
    'ElectricBicycle': 'Xe đạp điện',
  };

  final _formKey = GlobalKey<FormState>();
  final _brandController = TextEditingController();
  final _plateController = TextEditingController();
  final _picker = ImagePicker();
  final _repository = ResidentRepository();

  String _vehicleType = 'Motorbike';
  XFile? _registrationPaper;
  XFile? _vehicleImage;
  String? _registrationPaperError;
  String? _vehicleImageError;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _brandController.dispose();
    _plateController.dispose();
    super.dispose();
  }

  Future<void> _pickImage({required bool isRegistrationPaper}) async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (image == null || !mounted) return;

      final extension = image.name.split('.').last.toLowerCase();
      final allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};
      if (!allowedExtensions.contains(extension) ||
          await image.length() > _maxImageBytes) {
        setState(() {
          if (isRegistrationPaper) {
            _registrationPaper = null;
            _registrationPaperError =
                'Chọn ảnh JPG, PNG hoặc WebP có dung lượng tối đa 10 MB.';
          } else {
            _vehicleImage = null;
            _vehicleImageError =
                'Chọn ảnh JPG, PNG hoặc WebP có dung lượng tối đa 10 MB.';
          }
        });
        return;
      }

      setState(() {
        if (isRegistrationPaper) {
          _registrationPaper = image;
          _registrationPaperError = null;
        } else {
          _vehicleImage = image;
          _vehicleImageError = null;
        }
      });
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể mở thư viện ảnh.')),
      );
    }
  }

  Future<void> _submit() async {
    final formIsValid = _formKey.currentState?.validate() ?? false;
    setState(() {
      _registrationPaperError =
          _registrationPaper == null ? 'Vui lòng chọn ảnh cà-vẹt xe.' : null;
      _vehicleImageError =
          _vehicleImage == null ? 'Vui lòng chọn ảnh phương tiện.' : null;
    });
    if (!formIsValid || _registrationPaper == null || _vehicleImage == null) {
      return;
    }
    if (widget.apartmentId == null || widget.apartmentId!.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cư dân chưa có căn hộ đang hiệu lực để đăng ký xe.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final registrationPaperUrl =
          await _repository.uploadVehicleImage(_registrationPaper!.path);
      final vehicleImageUrl =
          await _repository.uploadVehicleImage(_vehicleImage!.path);
      final registered = await _repository.registerVehicle(
        residentId: widget.residentId,
        apartmentId: widget.apartmentId,
        vehicleType: _vehicleType,
        licensePlate: _plateController.text
            .trim()
            .toUpperCase()
            .replaceAll(RegExp(r'\s+'), ''),
        brand: _brandController.text.trim().isEmpty
            ? null
            : _brandController.text.trim(),
        registrationPaperUrl: registrationPaperUrl,
        vehicleImageUrl: vehicleImageUrl,
      );
      if (!registered) {
        throw Exception('Đăng ký phương tiện thất bại.');
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Widget _imagePicker({
    required String label,
    required XFile? image,
    required String? error,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: _isSubmitting ? null : onTap,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(image == null ? 'Chọn $label' : 'Đổi $label'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: AppColors.secondary,
            side: BorderSide(
              color: error == null ? AppColors.cardBorder : Colors.red,
            ),
          ),
        ),
        if (image != null) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.file(
              File(image.path),
              height: 130,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(error, style: const TextStyle(color: Colors.red, fontSize: 12)),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Đăng ký phương tiện',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed:
                          _isSubmitting ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _vehicleType,
                  decoration: const InputDecoration(
                    labelText: 'Loại phương tiện',
                    border: OutlineInputBorder(),
                  ),
                  items: _vehicleTypes.entries
                      .map((entry) => DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ))
                      .toList(),
                  onChanged: _isSubmitting
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _vehicleType = value);
                          }
                        },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _brandController,
                  maxLength: 50,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Hãng / mẫu xe (không bắt buộc)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if ((value?.trim().length ?? 0) > 50) {
                      return 'Tối đa 50 ký tự.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _plateController,
                  maxLength: 20,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'[A-Za-z0-9.\-\s]')),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Biển số xe',
                    hintText: 'Ví dụ: 59E1-888.88',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final plate = (value ?? '')
                        .trim()
                        .toUpperCase()
                        .replaceAll(RegExp(r'\s+'), '');
                    if (plate.isEmpty) return 'Vui lòng nhập biển số xe.';
                    if (!_platePattern.hasMatch(plate)) {
                      return 'Biển số chưa đúng định dạng.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ảnh hồ sơ xe',
                  style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                _imagePicker(
                  label: 'ảnh cà-vẹt',
                  image: _registrationPaper,
                  error: _registrationPaperError,
                  onTap: () => _pickImage(isRegistrationPaper: true),
                ),
                const SizedBox(height: 12),
                _imagePicker(
                  label: 'ảnh phương tiện',
                  image: _vehicleImage,
                  error: _vehicleImageError,
                  onTap: () => _pickImage(isRegistrationPaper: false),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('GỬI ĐĂNG KÝ'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
