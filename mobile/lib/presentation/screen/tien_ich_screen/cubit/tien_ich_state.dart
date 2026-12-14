import 'package:equatable/equatable.dart';
import '../../../../data/model/amenity_model.dart';
import '../../../../data/model/amenity_data_model.dart';

enum BookingHistoryFilter { all, active, cancelled }

abstract class TienIchState extends Equatable {
  const TienIchState();

  @override
  List<Object?> get props => [];
}

class TienIchInitial extends TienIchState {}

class TienIchLoading extends TienIchState {}

class TienIchLoaded extends TienIchState {
  final List<AmenityModel> amenities;
  final List<AmenityBookingModel> myBookings;
  final int activeTab;
  final BookingHistoryFilter bookingHistoryFilter;

  const TienIchLoaded({
    required this.amenities,
    required this.myBookings,
    this.activeTab = 0,
    this.bookingHistoryFilter = BookingHistoryFilter.all,
  });

  TienIchLoaded copyWith({
    List<AmenityModel>? amenities,
    List<AmenityBookingModel>? myBookings,
    int? activeTab,
    BookingHistoryFilter? bookingHistoryFilter,
  }) {
    return TienIchLoaded(
      amenities: amenities ?? this.amenities,
      myBookings: myBookings ?? this.myBookings,
      activeTab: activeTab ?? this.activeTab,
      bookingHistoryFilter: bookingHistoryFilter ?? this.bookingHistoryFilter,
    );
  }

  @override
  List<Object?> get props => [
        amenities,
        myBookings,
        activeTab,
        bookingHistoryFilter,
      ];
}

class TienIchError extends TienIchState {
  final String message;

  const TienIchError(this.message);

  @override
  List<Object?> get props => [message];
}

class BookingSuccessState extends TienIchState {
  final String message;
  final String? bookingId;

  const BookingSuccessState(this.message, {this.bookingId});

  @override
  List<Object?> get props => [message, bookingId];
}
