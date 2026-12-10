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
import 'package:mobile/presentation/screen/tien_ich_screen/tien_ich_screen.dart';

import 'configs/theme/app_color.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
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
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Building',
      scrollBehavior: AppScrollBehavior(),
      theme: ThemeData.light(),
      home: const LoginScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  final String residentId;

  const MainNavigationScreen({super.key, this.residentId = 'Res1'});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;
  int _selectedApartmentIndex = 0;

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
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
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
                  final isSelected = idx == (_selectedApartmentIndex < apartments.length ? _selectedApartmentIndex : 0);
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isSelected ? AppColors.secondary.withOpacity(0.15) : Colors.grey.shade100,
                      child: Icon(
                        Icons.apartment_rounded,
                        color: isSelected ? AppColors.secondary : Colors.grey,
                      ),
                    ),
                    title: Text(
                      'Căn ${apt.apartmentNumber} · ${apt.buildingName}',
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                    subtitle: Text('${apt.floorNumber} · ${apt.area.toStringAsFixed(0)}m² · ${apt.contractType}'),
                    trailing: isSelected
                        ? const Icon(Icons.check_circle, color: AppColors.secondary)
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

  void _showNotificationsSheet(BuildContext context, HomeState state) {
    final homeData = state is HomeLoaded ? state.homeData : null;
    final announcement = homeData?.announcement;
    final invoice = homeData?.invoice;
    final booking = homeData?.upcomingBooking;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Thông báo cư dân',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),
                if (announcement != null && announcement.title.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFEFF6FF),
                      child: Icon(Icons.campaign, color: Color(0xFF2563EB)),
                    ),
                    title: Text(
                      announcement.title,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    subtitle: Text(
                      '${announcement.content}\n${announcement.date} • Hotline BQL: ${announcement.hotline}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ),
                if (invoice != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: invoice.status == 'Paid'
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFFFF7ED),
                      child: Icon(
                        Icons.receipt_long,
                        color: invoice.status == 'Paid'
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFEA580C),
                      ),
                    ),
                    title: Text(
                      'Hóa đơn T${invoice.billingMonth}/${invoice.billingYear} (${invoice.invoiceCode})',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    subtitle: Text(
                      invoice.status == 'Paid'
                          ? 'Đã thanh toán đầy đủ.'
                          : 'Trạng thái: ${invoice.status}. Nhấn để xem chi tiết & thanh toán.',
                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() => _selectedIndex = 1);
                    },
                  ),
                if (booking != null && booking.amenityName.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFF0FDF4),
                      child: Icon(Icons.event_available, color: Color(0xFF16A34A)),
                    ),
                    title: Text(
                      'Lịch đặt tiện ích: ${booking.amenityName}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    subtitle: Text(
                      '${booking.bookingDate} (${booking.startTime} - ${booking.endTime}) • ${booking.status}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() => _selectedIndex = 2);
                    },
                  ),
                if ((announcement == null || announcement.title.isEmpty) &&
                    invoice == null &&
                    booking == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'Hiện chưa có thông báo mới từ Ban Quản Lý.',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => HomeCubit()..fetchHomeData(residentId: widget.residentId),
      child: BlocBuilder<HomeCubit, HomeState>(
        builder: (context, state) {
          final apartments = state is HomeLoaded ? state.homeData.apartments : [];
          final safeIdx = _selectedApartmentIndex < apartments.length ? _selectedApartmentIndex : 0;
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

          final title = activeApt != null
              ? activeApt.buildingName
              : "Tòa Ruby Suites";
          final subtitle = activeApt != null
              ? "Căn hộ ${activeApt.apartmentNumber}${apartments.length > 1 ? ' (${apartments.length} căn)' : ''}"
              : "Căn hộ RB-0101";

          return Scaffold(
            appBar: CustomAppBar(
              title: title,
              subtitle: subtitle,
              onDropdownTap: () => _showApartmentPickerSheet(context, state),
              onNotificationTap: () => _showNotificationsSheet(context, state),
              onProfileTap: () {
                setState(() {
                  _selectedIndex = 4;
                });
              },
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
