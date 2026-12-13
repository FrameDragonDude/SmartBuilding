import 'package:flutter/material.dart';
import '../../../../configs/theme/app_color.dart';
import '../../../../data/model/resident_profile_model.dart';

class ApartmentMembersSection extends StatefulWidget {
  final List<ApartmentMemberModel> members;

  const ApartmentMembersSection({
    super.key,
    this.members = const [],
  });

  @override
  State<ApartmentMembersSection> createState() => _ApartmentMembersSectionState();
}

class _ApartmentMembersSectionState extends State<ApartmentMembersSection> {
  bool _isExpanded = false;

  List<ApartmentMemberModel> get _displayMembers {
    if (widget.members.isNotEmpty) {
      return widget.members;
    }

    // Default fallback members if list is empty
    return [
      ApartmentMemberModel(
        id: 'Mem1',
        fullName: 'Trần Bích Thủy',
        relationship: 'Vợ (Thành viên gia đình)',
        phoneNumber: '0988776655',
        identityCardNumber: '079198005544',
        verificationStatus: 'Đã xác minh CCCD',
        avatarUrl: 'https://images.unsplash.com/photo-1544005313-94ddf0286df2?auto=format&fit=crop&w=200&q=80',
      ),
      ApartmentMemberModel(
        id: 'Mem2',
        fullName: 'Vũ Quốc Bảo',
        relationship: 'Con (Thành viên gia đình)',
        phoneNumber: '0912334455',
        identityCardNumber: '079204001122',
        verificationStatus: 'Đã xác minh CCCD',
        avatarUrl: 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=200&q=80',
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final list = _displayMembers;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Title Header (Clickable for collapse/expand)
        InkWell(
          onTap: () {
            setState(() {
              _isExpanded = !_isExpanded;
            });
          },
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0),
            child: Row(
              children: [
                const Icon(
                  Icons.people_outline_rounded,
                  color: AppColors.secondary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Thành viên Căn hộ',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),

                // Members Count Pill
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.lightBlueContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${list.length} thành viên',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.secondary,
                    ),
                  ),
                ),
                const Spacer(),

                Icon(
                  _isExpanded ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_right_rounded,
                  color: AppColors.textSecondary,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        if (_isExpanded) ...[
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: list.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final member = list[index];
              return _buildMemberCard(member);
            },
          ),
        ],
      ],
    );
  }

  Widget _buildMemberCard(ApartmentMemberModel member) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Member Avatar
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: (member.avatarUrl != null && member.avatarUrl!.isNotEmpty)
                ? Image.network(
                    member.avatarUrl!,
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 46,
                      height: 46,
                      color: AppColors.lightBlueContainer,
                      child: const Icon(Icons.person, color: AppColors.secondary, size: 24),
                    ),
                  )
                : Container(
                    width: 46,
                    height: 46,
                    color: AppColors.lightBlueContainer,
                    child: const Icon(Icons.person, color: AppColors.secondary, size: 24),
                  ),
          ),
          const SizedBox(width: 12),

          // Details Column
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        member.fullName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),

                    // Verification Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.lightBlueContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_outlined,
                            size: 12,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            member.verificationStatus,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // Relationship Tag
                Text(
                  member.relationship,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(height: 6),

                // Contact & CCCD Subtext
                Row(
                  children: [
                    Icon(Icons.phone_outlined, size: 13, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      member.phoneNumber.isNotEmpty ? member.phoneNumber : 'Chưa cập nhật SĐT',
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: 14),
                    Icon(Icons.badge_outlined, size: 13, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      member.identityCardNumber.isNotEmpty ? member.identityCardNumber : 'Chưa nộp CCCD',
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
