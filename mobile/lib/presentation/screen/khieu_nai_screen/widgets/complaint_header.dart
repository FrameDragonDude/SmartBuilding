import 'package:flutter/material.dart';
import '../../../../configs/theme/app_color.dart';

class ComplaintHeader extends StatelessWidget {
  const ComplaintHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          'Quản lý Phản ánh',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Theo dõi & Xử lý sự cố tòa nhà Ruby Suites',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
