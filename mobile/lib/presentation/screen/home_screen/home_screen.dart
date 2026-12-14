import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'cubit/home_cubit.dart';
import 'cubit/home_state.dart';
import 'widgets/resident_welcome_card.dart';
import 'widgets/quick_actions_grid.dart';
import 'widgets/invoice_summary_card.dart';
import 'widgets/vehicle_parking_section.dart';
import 'widgets/amenity_booking_card.dart';
import 'widgets/announcement_card.dart';

class HomeScreen extends StatefulWidget {
  final String? residentId;
  final ValueChanged<int>? onNavigateTab;
  final int selectedApartmentIndex;
  final ValueChanged<int>? onSelectApartment;

  const HomeScreen({
    super.key,
    this.residentId,
    this.onNavigateTab,
    this.selectedApartmentIndex = 0,
    this.onSelectApartment,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedAptIndex = 0;

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedApartmentIndex != widget.selectedApartmentIndex) {
      _selectedAptIndex = widget.selectedApartmentIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HomeCubit, HomeState>(
      builder: (context, state) {
        if (state is HomeLoading) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        } else if (state is HomeError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    'Lỗi tải dữ liệu: ${state.message}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      context.read<HomeCubit>().fetchHomeData(
                          residentId: widget.residentId ?? 'Res1');
                    },
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            ),
          );
        } else if (state is HomeLoaded) {
          final data = state.homeData;
          final apartments = data.apartments;
          final safeIdx =
              _selectedAptIndex < apartments.length ? _selectedAptIndex : 0;
          final activeResident =
              apartments.isNotEmpty ? apartments[safeIdx] : data.resident;

          return RefreshIndicator(
            onRefresh: () async {
              await context
                  .read<HomeCubit>()
                  .fetchHomeData(residentId: widget.residentId ?? 'Res1');
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                  if (apartments.length > 1)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            const Icon(Icons.apartment_rounded,
                                size: 18, color: Color(0xFF2563EB)),
                            const SizedBox(width: 8),
                            ...List.generate(apartments.length, (idx) {
                              final apt = apartments[idx];
                              final selected = idx == safeIdx;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                      '${apt.apartmentNumber} · ${apt.buildingName}'),
                                  selected: selected,
                                  onSelected: (_) {
                                    setState(() => _selectedAptIndex = idx);
                                    widget.onSelectApartment?.call(idx);
                                    context.read<HomeCubit>().fetchHomeData(
                                          residentId:
                                              widget.residentId ?? 'Res1',
                                          apartmentId: apt.apartmentId,
                                        );
                                  },
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  if (activeResident != null)
                    ResidentWelcomeCard(
                      residentName: activeResident.fullName,
                      apartmentNumber: activeResident.apartmentNumber,
                      floorNumber: activeResident.floorNumber,
                      buildingName: activeResident.buildingName,
                      area: activeResident.area,
                      contractType: activeResident.contractType,
                      startDate: activeResident.startDate,
                      endDate: activeResident.endDate,
                    )
                  else
                    const ResidentWelcomeCard(),
                  QuickActionsGrid(onNavigateTab: widget.onNavigateTab),
                  if (data.invoice != null)
                    InvoiceSummaryCard(
                      monthYear:
                          "${data.invoice!.billingMonth.toString().padLeft(2, '0')}/${data.invoice!.billingYear}",
                      invoiceCode: data.invoice!.invoiceCode,
                      totalAmount: data.invoice!.totalAmount,
                      paidAmount: data.invoice!.paidAmount,
                      status: data.invoice!.status,
                      paymentGateway: data.invoice!.paymentMethod,
                      paymentDate: data.invoice!.paymentDate,
                      onTap: () => widget.onNavigateTab?.call(1),
                    )
                  else
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.receipt_long_outlined,
                              color: Color(0xFF64748B)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Căn ${activeResident?.apartmentNumber ?? ''} chưa có hóa đơn phát sinh.',
                              style: const TextStyle(
                                  color: Color(0xFF64748B), fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  VehicleParkingSection(vehicles: data.vehicles),
                  AmenityBookingCard(booking: data.upcomingBooking),
                  AnnouncementCard(announcement: data.announcement),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        }

        return const Center(child: CircularProgressIndicator());
      },
    );
  }
}
