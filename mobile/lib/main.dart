import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile/presentation/common%20widgets/bottom_bar.dart';
import 'package:mobile/presentation/common%20widgets/custom_app_bar.dart';
import 'package:mobile/presentation/screen/auth/login_screen.dart';
import 'package:mobile/presentation/screen/cu_dan_screen/cu_dan_screen.dart';
import 'package:mobile/presentation/screen/hoa_don_screen/hoa_don_screen.dart';
import 'package:mobile/presentation/screen/home_screen/cubit/home_cubit.dart';
import 'package:mobile/presentation/screen/home_screen/cubit/home_state.dart';
import 'package:mobile/presentation/screen/home_screen/home_screen.dart';
import 'package:mobile/presentation/screen/khieu_nai_screen/khieu_nai_screen.dart';
import 'package:mobile/presentation/screen/thong_bao_screen/thong_bao_screen.dart';
import 'package:mobile/presentation/screen/tien_ich_screen/tien_ich_screen.dart';

import 'package:mobile/common/services/notification_service.dart';
import 'package:mobile/common/services/auth_session.dart';
import 'configs/theme/app_color.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService().initialize();
  final isLoggedIn = await AuthSession.isLoggedIn();
  final residentId = isLoggedIn ? await AuthSession.getResidentId() : null;
  runApp(MyApp(isLoggedIn: isLoggedIn, residentId: residentId));
}

class AppScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

class MyApp extends StatelessWidget {
  final bool isLoggedIn;
  final String? residentId;

  const MyApp({
    super.key,
    this.isLoggedIn = false,
    this.residentId,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: NotificationService.navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Smart Building',
      scrollBehavior: AppScrollBehavior(),
      theme: ThemeData.light(),
      home: isLoggedIn && residentId != null && residentId!.isNotEmpty
          ? MainNavigationScreen(residentId: residentId!)
          : const LoginScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  final String residentId;

  const MainNavigationScreen({super.key, required this.residentId});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;
  bool _hasUnreadNotification = true;
  int _selectedApartmentIndex = 0;

  void _showProfileMenu(BuildContext context, String apartmentSubtitle) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      backgroundColor: Colors.white,
      builder: (bottomSheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // User header
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: AppColors.secondary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person,
                          color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tài khoản Cư dân',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          apartmentSubtitle,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),

                // Item 1: Thông tin cá nhân
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.lightBlueContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.person_outline_rounded,
                        color: AppColors.secondary),
                  ),
                  title: const Text(
                    'Thông tin cá nhân',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppColors.textPrimary),
                  ),
                  subtitle: const Text('Xem hồ sơ cư dân & hợp đồng cư trú',
                      style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: AppColors.textSecondary),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    setState(() {
                      _selectedIndex = 4; // Switch to Cư Dân tab
                    });
                  },
                ),
                const SizedBox(height: 4),

                // Item 2: Đăng xuất
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.logout_rounded, color: Colors.red),
                  ),
                  title: const Text(
                    'Đăng xuất',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.red),
                  ),
                  subtitle: const Text('Thoát khỏi tài khoản cư dân hiện tại',
                      style: TextStyle(fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: AppColors.textSecondary),
                  onTap: () {
                    Navigator.pop(bottomSheetContext);
                    _confirmLogout(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showApartmentPickerSheet(BuildContext context, HomeState state) {
    if (state is! HomeLoaded) return;
    final apartments = state.homeData.apartments.isNotEmpty
        ? state.homeData.apartments
        : (state.homeData.resident != null ? [state.homeData.resident!] : []);
    if (apartments.isEmpty) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Căn hộ của bạn (${apartments.length})',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),
                ...List.generate(apartments.length, (idx) {
                  final apt = apartments[idx];
                  final isSelected = idx ==
                      (_selectedApartmentIndex < apartments.length
                          ? _selectedApartmentIndex
                          : 0);
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isSelected
                          ? AppColors.secondary.withOpacity(0.15)
                          : Colors.grey.shade100,
                      child: Icon(
                        Icons.apartment_rounded,
                        color: isSelected ? AppColors.secondary : Colors.grey,
                      ),
                    ),
                    title: Text(
                      'Căn ${apt.apartmentNumber} · ${apt.buildingName}',
                      style: TextStyle(
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                        '${apt.floorNumber} · ${apt.area.toStringAsFixed(0)}m² · ${apt.contractType}'),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle,
                            color: AppColors.secondary)
                        : null,
                    onTap: () {
                      setState(() => _selectedApartmentIndex = idx);
                      Navigator.pop(ctx);
                      context.read<HomeCubit>().fetchHomeData(
                            residentId: widget.residentId,
                            apartmentId: apt.apartmentId,
                          );
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmLogout(BuildContext parentContext) {
    showDialog(
      context: parentContext,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Xác nhận đăng xuất',
            style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Bạn có chắc chắn muốn đăng xuất khỏi ứng dụng?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await AuthSession.clear();
              if (!parentContext.mounted) return;
              Navigator.pushAndRemoveUntil(
                parentContext,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          HomeCubit()..fetchHomeData(residentId: widget.residentId),
      child: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, state) {
          final apartments =
              state is HomeLoaded ? state.homeData.apartments : [];
          final safeIdx = _selectedApartmentIndex < apartments.length
              ? _selectedApartmentIndex
              : 0;
          final activeApt = apartments.isNotEmpty
              ? apartments[safeIdx]
              : (state is HomeLoaded ? state.homeData.resident : null);
          final activeApartmentId = activeApt?.apartmentId;

          final List<Widget> screens = [
            HomeScreen(
              residentId: widget.residentId,
              selectedApartmentIndex: _selectedApartmentIndex,
              onSelectApartment: (idx) {
                setState(() => _selectedApartmentIndex = idx);
              },
              onNavigateTab: (index) {
                setState(() {
                  _selectedIndex = index;
                });
              },
            ),
            HoaDonScreen(
              key: ValueKey('hoadon_${activeApartmentId ?? 'all'}'),
              residentId: widget.residentId,
              apartmentId: activeApartmentId,
            ),
            TienIchScreen(
              key: ValueKey('tienich_${activeApartmentId ?? 'all'}'),
              residentId: widget.residentId,
              apartmentId: activeApartmentId,
            ),
            KhieuNaiScreen(
              key: ValueKey('khieunai_${activeApartmentId ?? 'all'}'),
              residentId: widget.residentId,
              apartmentId: activeApartmentId,
            ),
            CuDanScreen(
              residentId: widget.residentId,
              selectedApartmentIndex: _selectedApartmentIndex,
            ),
          ];

          final title =
              activeApt != null ? activeApt.buildingName : "Tòa Ruby Suites";
          final subtitle = activeApt != null
              ? "Căn hộ ${activeApt.apartmentNumber}${apartments.length > 1 ? ' (${apartments.length} căn)' : ''}"
              : "Căn hộ RB-0101";

          return Scaffold(
            appBar: CustomAppBar(
              title: title,
              subtitle: subtitle,
              hasUnreadNotification: _hasUnreadNotification,
              onNotificationTap: () async {
                final result = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ThongBaoScreen(
                      residentId: widget.residentId,
                      onUnreadChanged: (hasUnread) {
                        setState(() {
                          _hasUnreadNotification = hasUnread;
                        });
                      },
                    ),
                  ),
                );
                if (result != null) {
                  setState(() {
                    _hasUnreadNotification = result;
                  });
                }
              },
              onProfileTap: () => _showProfileMenu(context, subtitle),
              onDropdownTap: () => _showApartmentPickerSheet(context, state),
            ),
            backgroundColor: AppColors.background,
            bottomNavigationBar: BottomBar(
              selectedIdx: _selectedIndex,
              onTap: (index) {
                setState(() {
                  _selectedIndex = index;
                });
              },
            ),
            body: IndexedStack(
              index: _selectedIndex,
              children: screens,
            ),
          );
        },
      ),
    );
  }
}
