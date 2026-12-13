import 'package:flutter/material.dart';
import '../../../../configs/theme/app_color.dart';

class BieuPhiDichVuModal extends StatefulWidget {
  const BieuPhiDichVuModal({super.key});

  @override
  State<BieuPhiDichVuModal> createState() => _BieuPhiDichVuModalState();
}

class _BieuPhiDichVuModalState extends State<BieuPhiDichVuModal>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.cardBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Header Row
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlueContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.policy_outlined,
                    color: AppColors.secondary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Biểu phí & Quy chế Dịch vụ',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Tab Bar — scrollable so labels không bị cắt
          Container(
            color: AppColors.lightSlateBackground,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: AppColors.secondary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.secondary,
              indicatorWeight: 3,
              labelPadding: const EdgeInsets.symmetric(horizontal: 16),
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
              tabs: const [
                Tab(
                  height: 48,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.price_change_outlined, size: 18),
                      SizedBox(width: 6),
                      Text('Biểu phí niêm yết'),
                    ],
                  ),
                ),
                Tab(
                  height: 48,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.rule_folder_outlined, size: 18),
                      SizedBox(width: 6),
                      Text('Quy chế & Mốc thời gian'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildPricingTab(),
                _buildPolicyTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPricingTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionHeader(
            icon: Icons.apartment_rounded,
            title: '1. Phí quản lý vận hành tòa nhà',
            color: AppColors.secondary,
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.lightBlueContainer.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.secondary.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Text(
                        'Đơn giá tiêu chuẩn:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '18.000 VNĐ / m² / tháng',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.secondary,
                        ),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Bao gồm: An ninh bảo vệ 24/7, vệ sinh khu vực công cộng, vận hành hệ thống thang máy, chăm sóc cảnh quan cây xanh, chiếu sáng hành lang, bảo trì thiết bị chung, sử dụng hồ bơi & các tiện ích nội khu.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          _buildSectionHeader(
            icon: Icons.bolt_rounded,
            title: '2. Biểu giá điện sinh hoạt 6 bậc (EVN)',
            color: AppColors.electricOrange,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.electricOrangeBg.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.electricOrange.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              children: [
                _buildRateRow('Bậc 1 (0 - 50 kWh)', '1.893 VNĐ / kWh'),
                _buildRateRow('Bậc 2 (51 - 100 kWh)', '1.956 VNĐ / kWh'),
                _buildRateRow('Bậc 3 (101 - 200 kWh)', '2.271 VNĐ / kWh'),
                _buildRateRow('Bậc 4 (201 - 300 kWh)', '2.860 VNĐ / kWh'),
                _buildRateRow('Bậc 5 (301 - 400 kWh)', '3.197 VNĐ / kWh'),
                _buildRateRow(
                  'Bậc 6 (Từ 401 kWh trở lên)',
                  '3.302 VNĐ / kWh',
                  isLast: true,
                ),
                const SizedBox(height: 6),
                const Text(
                  '* Đơn giá áp dụng theo quyết định điều chỉnh giá điện chính thức của Bộ Công Thương & EVN (đã gồm GTGT).',
                  style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          _buildSectionHeader(
            icon: Icons.water_drop_outlined,
            title: '3. Biểu giá nước sinh hoạt',
            color: AppColors.waterCyan,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.waterCyanBg.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.waterCyan.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              children: [
                _buildRateRow('Mức 1 (Đến 4 m³/người/tháng)', '7.500 VNĐ / m³'),
                _buildRateRow(
                  'Mức 2 (Trên 4 - 6 m³/người/tháng)',
                  '13.600 VNĐ / m³',
                ),
                _buildRateRow(
                  'Mức 3 (Trên 6 m³/người/tháng)',
                  '15.900 VNĐ / m³',
                  isLast: true,
                ),
                const SizedBox(height: 6),
                const Text(
                  '* Đơn giá đã bao gồm thuế GTGT (5%) & Phí bảo vệ môi trường (10%).',
                  style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          _buildSectionHeader(
            icon: Icons.local_parking_rounded,
            title: '4. Biểu phí trông giữ xe thẻ chip RFID',
            color: AppColors.secondary,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightSlateBackground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              children: [
                _buildRateRow(
                  'Xe Ô tô (Hầm B1/B2 cố định)',
                  '1.500.000 VNĐ / xe / tháng',
                ),
                _buildRateRow(
                  'Xe Máy (Hầm M1 cư dân)',
                  '120.000 VNĐ / xe / tháng',
                ),
                _buildRateRow(
                  'Xe Điện / Xe Đạp điện',
                  '50.000 VNĐ / xe / tháng',
                  isLast: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildPolicyTab() {
    final milestones = [
      (
        day: '25',
        title: 'Chốt chỉ số Điện - Nước',
        subtitle:
            'BQL tiến hành chụp ảnh chốt số đo đồng hồ điện nước thực tế tại từng căn hộ.',
        icon: Icons.speed_rounded,
        color: Colors.blue.shade700,
      ),
      (
        day: '01',
        title: 'Phát hành Hóa đơn Cước tập trung',
        subtitle:
            'Hệ thống tự động tổng hợp phí quản lý, điện, nước, gửi xe và gửi hóa đơn trên ứng dụng.',
        icon: Icons.receipt_long_rounded,
        color: AppColors.secondary,
      ),
      (
        day: '15',
        title: 'Hạn thanh toán định kỳ',
        subtitle:
            'Cư dân thực hiện thanh toán cước phí bằng VNPay, VietQR hoặc chuyển khoản.',
        icon: Icons.event_available_rounded,
        color: Colors.green.shade700,
      ),
      (
        day: '20',
        title: 'Hết thời gian ân hạn',
        subtitle:
            'Hạn chót tính ân hạn thanh toán trước khi phát sinh phạt trễ hạn.',
        icon: Icons.timer_outlined,
        color: Colors.amber.shade800,
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Các mốc thời gian quản lý cước hàng tháng',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),

          // Vertical timeline
          ...List.generate(milestones.length, (index) {
            final m = milestones[index];
            final isLast = index == milestones.length - 1;
            return _buildTimelineItem(
              day: m.day,
              title: m.title,
              subtitle: m.subtitle,
              icon: m.icon,
              color: m.color,
              isLast: isLast,
            );
          }),

          const SizedBox(height: 8),
          const Text(
            'Quy định Chế tài & Lãi phạt trễ hạn',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.red.shade700,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Mức phí phạt & Chế tài xử lý',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade800,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildPolicyBullet(
                  'Sau ngày 20 hàng tháng: Tính lãi phạt trễ hạn 0.05%/ngày trên tổng số tiền cước chưa thanh toán.',
                ),
                _buildPolicyBullet(
                  'Trễ hạn > 15 ngày: BQL gửi thông báo nhắc nợ lần 2 và tạm dừng cung cấp các dịch vụ tiện ích giữ xe/hồ bơi.',
                ),
                _buildPolicyBullet(
                  'Trễ hạn > 30 ngày: BQL tạm ngừng cấp điện, nước sinh hoạt & khóa thẻ từ thang máy theo đúng Nội quy Tòa nhà.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildTimelineItem({
    required String day,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isLast,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Left rail: day badge + connector line
          SizedBox(
            width: 56,
            child: Column(
              children: [
                Container(
                  width: 48,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        day,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: color,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Hàng tháng',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w600,
                          color: color,
                          height: 1.1,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),

          // Content card
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: color, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRateRow(String label, String rate, {bool isLast = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Text(
                  rate,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          if (!isLast) const Divider(height: 10, color: AppColors.cardDivider),
        ],
      ),
    );
  }

  Widget _buildPolicyBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '• ',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.red.shade700,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                color: Colors.red.shade900,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void showBieuPhiDichVuModal(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const BieuPhiDichVuModal(),
  );
}
