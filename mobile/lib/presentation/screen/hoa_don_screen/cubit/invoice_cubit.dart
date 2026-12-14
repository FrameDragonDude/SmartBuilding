import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repo/invoice_repository.dart';
import '../../../../domain/usecases/get_invoice_detail_usecase.dart';
import '../../../../domain/usecases/get_resident_invoices_usecase.dart';
import '../../../../domain/usecases/submit_payment_usecase.dart';
import 'invoice_state.dart';

class InvoiceCubit extends Cubit<InvoiceState> {
  final GetResidentInvoicesUseCase getResidentInvoicesUseCase;
  final GetInvoiceDetailUseCase getInvoiceDetailUseCase;
  final SubmitPaymentUseCase submitPaymentUseCase;

  InvoiceCubit({
    GetResidentInvoicesUseCase? getResidentInvoicesUseCase,
    GetInvoiceDetailUseCase? getInvoiceDetailUseCase,
    SubmitPaymentUseCase? submitPaymentUseCase,
  })  : getResidentInvoicesUseCase = getResidentInvoicesUseCase ??
            GetResidentInvoicesUseCase(InvoiceRepository()),
        getInvoiceDetailUseCase = getInvoiceDetailUseCase ??
            GetInvoiceDetailUseCase(InvoiceRepository()),
        submitPaymentUseCase =
            submitPaymentUseCase ?? SubmitPaymentUseCase(InvoiceRepository()),
        super(InvoiceInitial());

  String _currentResidentId = 'Res1';
  String? _currentApartmentId;
  Timer? _autoRefreshTimer;

  void _ensureAutoRefresh() {
    _autoRefreshTimer ??= Timer.periodic(const Duration(seconds: 5), (_) {
      silentRefresh();
    });
  }

  Future<void> silentRefresh() async {
    if (state is! InvoiceLoaded) return;
    final current = state as InvoiceLoaded;
    try {
      final summary = await getResidentInvoicesUseCase.execute(
        residentId: _currentResidentId,
        apartmentId: _currentApartmentId,
      );
      final prevFirstId = current.summary.invoices.isNotEmpty
          ? current.summary.invoices.first.id
          : null;
      final newFirstId =
          summary.invoices.isNotEmpty ? summary.invoices.first.id : null;
      final changed =
          summary.invoices.length != current.summary.invoices.length ||
              summary.totalUnpaidAmount != current.summary.totalUnpaidAmount ||
              prevFirstId != newFirstId ||
              (summary.invoices.isNotEmpty &&
                  current.summary.invoices.isNotEmpty &&
                  summary.invoices.first.status !=
                      current.summary.invoices.first.status);

      if (changed && !isClosed) {
        final targetId = current.selectedDetail?.id ?? newFirstId;
        final detail = targetId != null
            ? await getInvoiceDetailUseCase.execute(targetId)
            : null;
        if (!isClosed) {
          emit(current.copyWith(
              summary: summary,
              selectedDetail: detail ?? current.selectedDetail));
        }
      }
    } catch (_) {
      // Ignore silent background polling errors
    }
  }

  @override
  Future<void> close() {
    _autoRefreshTimer?.cancel();
    return super.close();
  }

  Future<void> fetchInvoices({
    String residentId = 'Res1',
    String? status,
    int? year = 2026,
    String? apartmentId,
  }) async {
    _currentResidentId = residentId;
    _currentApartmentId = apartmentId;
    _ensureAutoRefresh();
    emit(InvoiceLoading());
    try {
      final summary = await getResidentInvoicesUseCase.execute(
        residentId: residentId,
        status: status,
        year: year == 0 ? null : year,
        apartmentId: apartmentId,
      );

      if (summary.invoices.isNotEmpty) {
        final latestInvoice = summary.invoices.first;
        final detail = await getInvoiceDetailUseCase.execute(latestInvoice.id);
        emit(InvoiceLoaded(
          summary: summary,
          selectedDetail: detail,
          selectedYear: year ?? 2026,
        ));
      } else {
        emit(InvoiceLoaded(
          summary: summary,
          selectedYear: year ?? 2026,
        ));
      }
    } catch (e) {
      emit(InvoiceError(e.toString().replaceAll('Exception: ', '')));
    }
  }

  Future<void> selectYear(int year, {String residentId = 'Res1'}) async {
    final currentTab =
        state is InvoiceLoaded ? (state as InvoiceLoaded).activeTab : 2;
    await fetchInvoices(
      residentId: residentId,
      year: year,
      apartmentId: _currentApartmentId,
    );
    changeTab(currentTab);
  }

  Future<void> selectInvoiceDetail(String invoiceId) async {
    if (state is InvoiceLoaded) {
      final currentState = state as InvoiceLoaded;
      try {
        final detail = await getInvoiceDetailUseCase.execute(invoiceId);
        emit(currentState.copyWith(selectedDetail: detail));
      } catch (_) {}
    }
  }

  void changeTab(int tabIndex) {
    if (state is InvoiceLoaded) {
      final currentState = state as InvoiceLoaded;
      emit(currentState.copyWith(activeTab: tabIndex));
    }
  }

  Future<void> payInvoice({
    required String invoiceId,
    required double amount,
    String paymentMethod = 'VNPay',
    String? payerNote,
  }) async {
    try {
      final success = await submitPaymentUseCase.execute(
        invoiceId: invoiceId,
        amount: amount,
        paymentMethod: paymentMethod,
        payerNote: payerNote,
      );
      if (success) {
        emit(const InvoicePaymentSuccess("Thanh toán hóa đơn thành công!"));
        await fetchInvoices(
          residentId: _currentResidentId,
          apartmentId: _currentApartmentId,
        );
      }
    } catch (e) {
      emit(InvoiceError(e.toString().replaceAll('Exception: ', '')));
      await fetchInvoices(
        residentId: _currentResidentId,
        apartmentId: _currentApartmentId,
      );
    }
  }
}
