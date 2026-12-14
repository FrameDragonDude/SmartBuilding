const apiUrl = 'http://localhost:5169/api'

export type Resident = {
  apartmentId: string
  apartmentNumber: string
  apartmentStatus: string
  residentId: string | null
  fullName: string | null
  phoneNumber: string | null
  email: string | null
  contractType: string | null
}

export type Parking = {
  slotId: string
  slotCode: string
  basementLevel: string
  slotType: string
  isOccupied: boolean
  vehicleId: string | null
  vehicleType: string | null
  licensePlate: string | null
  rfidCardCode: string | null
  brand: string | null
  fullName: string | null
  phoneNumber: string | null
  apartmentNumber: string | null
}

export type ParkingSummaryMetrics = {
  totalSlots: number
  occupiedSlots: number
  availableSlots: number
  b1Total: number
  b1Occupied: number
  b2Total: number
  b2Occupied: number
  carSlotsTotal: number
  carSlotsOccupied: number
  motoSlotsTotal: number
  motoSlotsOccupied: number
}

export type ParkingDetail = {
  slotId: string
  slotCode: string
  basementLevel: string
  slotType: string
  isOccupied: boolean
  vehicleId: string | null
  vehicleType: string | null
  licensePlate: string | null
  rfidCardCode: string | null
  brand: string | null
  isActive: boolean | null
  registeredAt: string | null
  residentId: string | null
  fullName: string | null
  phoneNumber: string | null
  identityCardNumber: string | null
  apartmentId: string | null
  apartmentNumber: string | null
  buildingName: string
}

export type RegisterVehiclePayload = {
  residentId: string
  apartmentId: string
  vehicleType: string
  licensePlate: string
  rfidCardCode: string
  brand?: string
  slotId?: string
}

export type VehicleDto = {
  id: string
  vehicleType: string
  licensePlate: string
  rfidCardCode: string
  brand: string | null
}

export type DocumentDto = {
  id: string
  documentType: string
  documentNumber: string | null
  issuedDate: string | null
  issuedPlace: string | null
  attachmentUrl: string
  verificationStatus: string
}

export type InvoiceDto = {
  id: string
  invoiceCode: string
  billingMonth: number
  billingYear: number
  totalAmount: number
  paidAmount: number
  status: string
  dueDate: string
}

export type ResidentDetail = {
  residentId: string | null
  fullName: string | null
  identityCardNumber: string | null
  phoneNumber: string | null
  email: string | null
  dateOfBirth: string | null
  gender: string | null
  avatarUrl: string | null
  residentCreatedAt: string | null
  apartmentId: string
  apartmentNumber: string
  area: number
  roomsCount: number
  bathroomsCount: number
  apartmentStatus: string
  floorDescription: string | null
  buildingName: string | null
  contractType: string | null
  contractStartDate: string | null
  contractEndDate: string | null
  contractFileUrl: string | null
  vehicles: VehicleDto[]
  documents: DocumentDto[]
  invoices: InvoiceDto[]
}

export type ResidentSummaryMetrics = {
  totalApartments: number
  occupiedApartments: number
  availableApartments: number
  totalResidents: number
  pendingApprovals: number
}

export type ApartmentOption = {
  id: string
  apartmentNumber: string
  status: string
  area: number
  floorNumber: number
  buildingName: string
}

export type CreateResidentPayload = {
  residentId?: string
  fullName: string
  identityCardNumber: string
  phoneNumber: string
  email?: string
  dateOfBirth: string
  gender: string
  apartmentId: string
  contractType: string
  startDate: string
  antiSpeculationCommitted?: boolean
  holdingMonths?: number
  contractNote?: string
  contractFileUrl?: string
}

// -------------------------------------------------------------
// BUILDINGS APIs
// -------------------------------------------------------------
export type BuildingItem = {
  id: string
  buildingCode: string
  name: string
  totalFloors: number
  totalBasements: number
  address: string
  totalApartments: number
}

export async function getBuildings(): Promise<BuildingItem[]> {
  const result = await fetch(`${apiUrl}/buildings`)
  if (!result.ok) throw new Error('Không thể tải danh sách tòa nhà')
  return result.json()
}

// Residents APIs
export async function getResidents(params?: {
  search?: string
  status?: string
  contractType?: string
  buildingId?: string
  debtStatus?: string
}): Promise<Resident[]> {
  const query = new URLSearchParams()
  if (params?.search) query.set('search', params.search)
  if (params?.status && params.status !== 'All') query.set('status', params.status)
  if (params?.contractType && params.contractType !== 'All') query.set('contractType', params.contractType)
  if (params?.buildingId && params.buildingId !== 'All') query.set('buildingId', params.buildingId)
  if (params?.debtStatus && params.debtStatus !== 'All') query.set('debtStatus', params.debtStatus)

  const url = `${apiUrl}/residents${query.toString() ? `?${query.toString()}` : ''}`
  const result = await fetch(url)
  if (!result.ok) throw new Error('Không thể tải dữ liệu cư dân')
  return result.json()
}

export async function getResidentDetail(apartmentId: string): Promise<ResidentDetail> {
  const result = await fetch(`${apiUrl}/residents/${encodeURIComponent(apartmentId)}/detail`)
  if (!result.ok) throw new Error('Không thể tải chi tiết cư dân')
  return result.json()
}

export async function getResidentMetrics(buildingId?: string): Promise<ResidentSummaryMetrics> {
  const query = buildingId && buildingId !== 'All' ? `?buildingId=${encodeURIComponent(buildingId)}` : ''
  const result = await fetch(`${apiUrl}/residents/summary${query}`)
  if (!result.ok) throw new Error('Không thể tải thống kê cư dân')
  return result.json()
}

export async function getApartments(buildingId?: string): Promise<ApartmentOption[]> {
  const query = buildingId && buildingId !== 'All' ? `?buildingId=${encodeURIComponent(buildingId)}` : ''
  const result = await fetch(`${apiUrl}/apartments${query}`)
  if (!result.ok) throw new Error('Không thể tải danh sách căn hộ')
  return result.json()
}

export async function createResident(payload: CreateResidentPayload): Promise<{ id: string; message: string }> {
  const result = await fetch(`${apiUrl}/residents`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json'
    },
    body: JSON.stringify(payload)
  })

  if (!result.ok) {
    const errorData = await result.json().catch(() => null)
    throw new Error(errorData?.message || errorData?.detail || 'Lỗi khi tạo mới cư dân')
  }

  return result.json()
}

export type FloorOption = {
  id: string
  buildingId: string
  floorNumber: number
  totalApartments: number
  usedArea: number
  maxArea: number
  remainingArea: number
  description: string
}

export async function getBuildingFloors(buildingId: string): Promise<FloorOption[]> {
  const result = await fetch(`${apiUrl}/buildings/${encodeURIComponent(buildingId)}/floors`)
  if (!result.ok) throw new Error('Không thể tải danh sách tầng')
  return result.json()
}

export async function createBuilding(payload: {
  buildingCode: string
  name: string
  totalFloors: number
  totalBasements: number
  address: string
}): Promise<{ id: string; message: string }> {
  const result = await fetch(`${apiUrl}/buildings`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  if (!result.ok) {
    const err = await result.json().catch(() => null)
    throw new Error(err?.message || 'Lỗi khi thêm tòa nhà')
  }
  return result.json()
}

export async function updateBuilding(id: string, payload: {
  buildingCode: string
  name: string
  totalFloors: number
  totalBasements: number
  address: string
}): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/buildings/${encodeURIComponent(id)}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  if (!result.ok) {
    const err = await result.json().catch(() => null)
    throw new Error(err?.message || 'Lỗi khi cập nhật tòa nhà')
  }
  return result.json()
}

export async function deleteBuilding(id: string): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/buildings/${encodeURIComponent(id)}`, {
    method: 'DELETE'
  })
  if (!result.ok) {
    const err = await result.json().catch(() => null)
    throw new Error(err?.message || 'Lỗi khi xóa tòa nhà')
  }
  return result.json()
}

export async function createApartment(payload: {
  floorId: string
  apartmentNumber: string
  area: number
  roomsCount: number
  bathroomsCount: number
  status?: string
}): Promise<{ id: string; message: string }> {
  const result = await fetch(`${apiUrl}/apartments`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  if (!result.ok) {
    const err = await result.json().catch(() => null)
    throw new Error(err?.message || 'Lỗi khi thêm căn hộ')
  }
  return result.json()
}

export async function updateApartment(id: string, payload: {
  apartmentNumber: string
  area: number
  roomsCount: number
  bathroomsCount: number
  status: string
}): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/apartments/${encodeURIComponent(id)}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  if (!result.ok) {
    const err = await result.json().catch(() => null)
    throw new Error(err?.message || 'Lỗi khi cập nhật căn hộ')
  }
  return result.json()
}

export async function deleteApartment(id: string): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/apartments/${encodeURIComponent(id)}`, {
    method: 'DELETE'
  })
  if (!result.ok) {
    const err = await result.json().catch(() => null)
    throw new Error(err?.message || 'Lỗi khi xóa căn hộ')
  }
  return result.json()
}

export type CheckoutResult = {
  ok: boolean
  code?: 'UNPAID_DEBT' | 'ANTI_SPECULATION_LOCK'
  unpaidCount?: number
  unpaidTotal?: number
  invoiceCodes?: string[]
  lockUntil?: string
  message: string
}

export async function checkoutApartment(
  apartmentId: string,
  payload: {
    settleDebt?: boolean
    paymentMethod?: 'Cash' | 'BankTransfer'
    overrideAntiSpeculationWithPenalty?: boolean
    note?: string
  }
): Promise<CheckoutResult> {
  const result = await fetch(`${apiUrl}/apartments/${encodeURIComponent(apartmentId)}/checkout`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  const data = await result.json().catch(() => ({ message: 'Lỗi xử lý trả căn' }))
  return { ok: result.ok, ...data }
}

export async function sendResidentNotification(payload: {
  title: string
  content: string
  buildingId?: string
  category?: string
  priority?: string
}): Promise<{ id: string; message: string }> {
  const result = await fetch(`${apiUrl}/notifications`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  if (!result.ok) {
    const err = await result.json().catch(() => null)
    throw new Error(err?.message || 'Không thể gửi thông báo')
  }
  return result.json()
}

export async function updateApartmentContractFile(apartmentId: string, contractFileUrl: string): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/residents/${encodeURIComponent(apartmentId)}/contract`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ contractFileUrl })
  })
  if (!result.ok) {
    const errorData = await result.json().catch(() => null)
    throw new Error(errorData?.message || 'Lỗi khi cập nhật ảnh hợp đồng')
  }
  return result.json()
}

// Parking APIs
export async function getParking(params?: {
  search?: string
  basement?: string
  slotType?: string
  isOccupied?: boolean
  buildingId?: string
} | string): Promise<Parking[]> {
  const query = new URLSearchParams()
  if (typeof params === 'string') {
    if (params) query.set('search', params)
  } else if (params) {
    if (params.search) query.set('search', params.search)
    if (params.basement && params.basement !== 'All') query.set('basement', params.basement)
    if (params.slotType && params.slotType !== 'All') query.set('slotType', params.slotType)
    if (params.isOccupied !== undefined) query.set('isOccupied', String(params.isOccupied))
    if (params.buildingId && params.buildingId !== 'All') query.set('buildingId', params.buildingId)
  }

  const url = `${apiUrl}/parking${query.toString() ? `?${query.toString()}` : ''}`
  const result = await fetch(url)
  if (!result.ok) throw new Error('Không thể tải dữ liệu bãi xe')
  return result.json()
}

export async function getParkingSummary(buildingId?: string): Promise<ParkingSummaryMetrics> {
  const query = buildingId && buildingId !== 'All' ? `?buildingId=${encodeURIComponent(buildingId)}` : ''
  const result = await fetch(`${apiUrl}/parking/summary${query}`)
  if (!result.ok) throw new Error('Không thể tải thống kê bãi xe')
  return result.json()
}

export async function getParkingDetail(slotId: string): Promise<ParkingDetail> {
  const result = await fetch(`${apiUrl}/parking/${encodeURIComponent(slotId)}/detail`)
  if (!result.ok) throw new Error('Không thể tải chi tiết vị trí đỗ')
  return result.json()
}

export async function registerVehicle(payload: RegisterVehiclePayload): Promise<{ vehicleId: string; message: string }> {
  const result = await fetch(`${apiUrl}/parking/register`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json'
    },
    body: JSON.stringify(payload)
  })

  if (!result.ok) {
    const errorData = await result.json().catch(() => null)
    throw new Error(errorData?.message || errorData?.detail || 'Lỗi khi đăng ký xe')
  }

  return result.json()
}

export async function releaseParkingSlot(slotId: string): Promise<{ success: boolean; message: string }> {
  const result = await fetch(`${apiUrl}/parking/${encodeURIComponent(slotId)}/release`, {
    method: 'POST'
  })

  if (!result.ok) {
    const errorData = await result.json().catch(() => null)
    throw new Error(errorData?.message || errorData?.detail || 'Lỗi khi trả vị trí đỗ')
  }

  return result.json()
}

// -------------------------------------------------------------
// INVOICES & BILLING & RECONCILIATION APIs
// -------------------------------------------------------------
export type InvoiceItem = {
  id: string
  invoiceCode: string
  apartmentId: string
  apartmentNumber: string
  residentName: string | null
  phoneNumber: string | null
  billingMonth: number
  billingYear: number
  managementFee: number
  electricityFee: number
  waterFee: number
  parkingFee: number
  totalAmount: number
  paidAmount: number
  status: string
  dueDate: string
  overdueDays: number
  penaltyAmount: number
}

export type InvoiceSummary = {
  totalAmount: number
  paidAmount: number
  pendingAmount: number
  overdueAmount: number
  cashFundAmount: number
  totalInvoices: number
  paidCount: number
  pendingCount: number
  overdueCount: number
}

export type PendingPayment = {
  paymentId: string
  invoiceId: string
  invoiceCode: string
  apartmentNumber: string
  residentName: string | null
  transactionCode: string
  paymentMethod: string
  amount: number
  proofReceiptUrl: string | null
  paymentDate: string
  payerNote: string | null
}

export type PenaltyRecord = {
  penaltyId: string
  invoiceId: string
  invoiceCode: string
  apartmentNumber: string
  residentName: string | null
  overdueDays: number
  originalAmount: number
  penaltyAmount: number
  reason: string
  isResolved: boolean
}

export type RevenueStructure = {
  managementTotal: number
  electricityTotal: number
  waterAndParkingTotal: number
  grandTotal: number
}

export async function getInvoices(params?: {
  search?: string
  filterTab?: string
  month?: number
  year?: number
  buildingId?: string
}): Promise<InvoiceItem[]> {
  const query = new URLSearchParams()
  if (params?.search) query.set('search', params.search)
  if (params?.filterTab && params.filterTab !== 'All') query.set('filterTab', params.filterTab)
  if (params?.month) query.set('month', String(params.month))
  if (params?.year) query.set('year', String(params.year))
  if (params?.buildingId && params.buildingId !== 'All') query.set('buildingId', params.buildingId)

  const url = `${apiUrl}/invoices${query.toString() ? `?${query.toString()}` : ''}`
  const result = await fetch(url)
  if (!result.ok) throw new Error('Không thể tải danh sách hóa đơn')
  return result.json()
}

export async function getInvoiceSummary(month?: number, year?: number, buildingId?: string): Promise<InvoiceSummary> {
  const query = new URLSearchParams()
  if (month) query.set('month', String(month))
  if (year) query.set('year', String(year))
  if (buildingId && buildingId !== 'All') query.set('buildingId', buildingId)

  const url = `${apiUrl}/invoices/summary${query.toString() ? `?${query.toString()}` : ''}`
  const result = await fetch(url)
  if (!result.ok) throw new Error('Không thể tải tổng hợp tài chính')
  return result.json()
}

export async function getPendingPayments(): Promise<PendingPayment[]> {
  const result = await fetch(`${apiUrl}/invoices/pending-payments`)
  if (!result.ok) throw new Error('Không thể tải danh sách chứng từ chờ duyệt')
  return result.json()
}

export async function getPenalties(): Promise<PenaltyRecord[]> {
  const result = await fetch(`${apiUrl}/invoices/penalties`)
  if (!result.ok) throw new Error('Không thể tải danh sách nợ & lãi phạt')
  return result.json()
}

export async function getRevenueStructure(month?: number, year?: number): Promise<RevenueStructure> {
  const query = new URLSearchParams()
  if (month) query.set('month', String(month))
  if (year) query.set('year', String(year))

  const url = `${apiUrl}/invoices/revenue-structure${query.toString() ? `?${query.toString()}` : ''}`
  const result = await fetch(url)
  if (!result.ok) throw new Error('Không thể tải cơ cấu doanh thu')
  return result.json()
}

export async function approvePayment(paymentId: string): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/invoices/payments/${encodeURIComponent(paymentId)}/approve`, {
    method: 'POST'
  })
  if (!result.ok) throw new Error('Lỗi khi duyệt chứng từ')
  return result.json()
}

export async function rejectPayment(paymentId: string): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/invoices/payments/${encodeURIComponent(paymentId)}/reject`, {
    method: 'POST'
  })
  if (!result.ok) throw new Error('Lỗi khi từ chối chứng từ')
  return result.json()
}

export async function waivePenalty(penaltyId: string): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/invoices/penalties/${encodeURIComponent(penaltyId)}/waive`, {
    method: 'POST'
  })
  if (!result.ok) throw new Error('Lỗi khi duyệt miễn phạt')
  return result.json()
}

export async function sendBatchReminders(): Promise<{ count: number; message: string }> {
  const result = await fetch(`${apiUrl}/invoices/reminders/send-batch`, {
    method: 'POST'
  })
  if (!result.ok) throw new Error('Lỗi khi gửi nhắc nợ đồng loạt')
  return result.json()
}

export async function generateMonthlyInvoices(month: number, year: number): Promise<{ count: number; message: string }> {
  const result = await fetch(`${apiUrl}/invoices/generate-monthly`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ month, year })
  })
  if (!result.ok) throw new Error('Lỗi khi tính toán hóa đơn mới')
  return result.json()
}

// -------------------------------------------------------------
// SERVICE TARIFFS CONFIGURATION APIs
// -------------------------------------------------------------
export type TariffItem = {
  id: string
  serviceType: string
  tierName: string
  fromUnit: number
  toUnit: number | null
  unitPrice: number
  vatRate: number
  effectiveDate: string
}

export type TariffRules = {
  meterCutoffDay: number
  invoiceIssueDay: number
  dueDay: number
  gracePeriodDays: number
  lateInterestRatePercent: number
  blockRfidDays: number
  autoWaiveWithExtensionRequest: boolean
}

export type TariffAuditLog = {
  period: string
  itemName: string
  oldPrice: string
  newPrice: string
  changePercent: string
  approvedBy: string
}

export type ForecastRevenue = {
  managementRevenue: number
  parkingRevenue: number
  utilityRevenue: number
  totalMonthlyForecast: number
}

export type TariffConfig = {
  managementTariffs: TariffItem[]
  electricityTariffs: TariffItem[]
  waterTariffs: TariffItem[]
  parkingTariffs: TariffItem[]
  rules: TariffRules
  auditLogs: TariffAuditLog[]
  forecast: ForecastRevenue
}

export async function getTariffConfig(): Promise<TariffConfig> {
  const result = await fetch(`${apiUrl}/tariffs`)
  if (!result.ok) throw new Error('Không thể tải cấu hình biểu phí')
  return result.json()
}

export async function updateTariffPrice(tariffId: string, newUnitPrice: number): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/tariffs/price`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ tariffId, newUnitPrice })
  })
  if (!result.ok) throw new Error('Lỗi khi cập nhật đơn giá biểu phí')
  return result.json()
}

export async function updateTariffRules(rules: TariffRules): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/tariffs/rules`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(rules)
  })
  if (!result.ok) throw new Error('Lỗi khi cập nhật quy tắc vận hành')
  return result.json()
}

export async function approveDraftTariff(): Promise<{ message: string }> {
  const result = await fetch(`${apiUrl}/tariffs/approve-draft`, {
    method: 'POST'
  })
  if (!result.ok) throw new Error('Lỗi khi phê duyệt dự thảo biểu phí')
  return result.json()
}

// ==================== MEP & CHỈ SỐ ĐIỆN NƯỚC (LONG - TRANG 3) ====================

export type UtilityMeterItem = {
  id: string
  apartmentId: string
  apartmentNumber: string
  buildingId: string
  buildingName: string
  floorNumber: number
  meterType: 'Electricity' | 'Water'
  meterSerialNumber: string
  installationDate: string
  isActive: boolean
}

export type UtilityUsageItem = {
  id: string
  meterId: string
  apartmentId: string
  apartmentNumber: string
  buildingId: string
  buildingName: string
  floorNumber: number
  meterType: 'Electricity' | 'Water'
  meterSerialNumber: string
  billingMonth: number
  billingYear: number
  previousReading: number
  currentReading: number
  consumption: number
  calculatedAmount: number
  proofImageUrl: string | null
  recordedAt: string | null
  isRecorded: boolean
  hasAnomaly: boolean
  anomalyReason: string | null
}

export type UtilitySummary = {
  totalMeters: number
  electricityMetersCount: number
  waterMetersCount: number
  recordedCount: number
  pendingCount: number
  totalElectricityKwh: number
  totalWaterM3: number
  anomalyAlertsCount: number
}

export async function getUtilitySummary(buildingId?: string, month?: number, year?: number): Promise<UtilitySummary> {
  const params = new URLSearchParams()
  if (buildingId) params.append('buildingId', buildingId)
  if (month) params.append('month', month.toString())
  if (year) params.append('year', year.toString())

  const res = await fetch(`${apiUrl}/utility/summary?${params.toString()}`)
  if (!res.ok) throw new Error('Không thể tải tổng quan MEP')
  return res.json()
}

export async function getUtilityMeters(buildingId?: string, meterType?: string, search?: string): Promise<UtilityMeterItem[]> {
  const params = new URLSearchParams()
  if (buildingId) params.append('buildingId', buildingId)
  if (meterType && meterType !== 'All') params.append('meterType', meterType)
  if (search) params.append('search', search)

  const res = await fetch(`${apiUrl}/utility-meters?${params.toString()}`)
  if (!res.ok) throw new Error('Không thể tải danh sách công tơ')
  return res.json()
}

export async function getUtilityUsages(
  buildingId?: string,
  floorNumber?: number,
  meterType?: string,
  month?: number,
  year?: number,
  search?: string
): Promise<UtilityUsageItem[]> {
  const params = new URLSearchParams()
  if (buildingId) params.append('buildingId', buildingId)
  if (floorNumber) params.append('floorNumber', floorNumber.toString())
  if (meterType && meterType !== 'All') params.append('meterType', meterType)
  if (month) params.append('month', month.toString())
  if (year) params.append('year', year.toString())
  if (search) params.append('search', search)

  const res = await fetch(`${apiUrl}/utility-usages?${params.toString()}`)
  if (!res.ok) throw new Error('Không thể tải chỉ số điện nước')
  return res.json()
}

export async function recordUtilityReading(data: {
  meterId: string
  billingMonth: number
  billingYear: number
  currentReading: number
  proofImageUrl?: string
}): Promise<{ usageId: string; message: string }> {
  const res = await fetch(`${apiUrl}/utility/record`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data)
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi ghi nhận chỉ số')
  return json
}

export async function registerUtilityMeter(data: {
  apartmentId: string
  meterType: string
  meterSerialNumber: string
  installationDate?: string
}): Promise<{ meterId: string; message: string }> {
  const res = await fetch(`${apiUrl}/utility/meters`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data)
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi đăng ký công tơ')
  return json
}

export async function lockUtilityCycle(buildingId: string, month: number, year: number): Promise<{ success: boolean; message: string }> {
  const res = await fetch(`${apiUrl}/utility/lock-cycle?buildingId=${buildingId}&month=${month}&year=${year}`, {
    method: 'POST'
  })
  return res.json()
}

// ==================== PHẢN ÁNH SỰ CỐ & NGHIỆM THU (LONG - TRANG 9) ====================

export type ComplaintItem = {
  id: string
  residentId: string
  residentName: string
  phoneNumber: string
  apartmentId: string
  apartmentNumber: string
  buildingId: string
  buildingName: string
  category: 'Sanitation' | 'Noise' | 'Security' | 'FacilityDamage'
  title: string
  content: string
  attachedImageUrl: string | null
  resolvedImageUrl: string | null
  status: 'Pending' | 'Assigned' | 'Processing' | 'Resolved' | 'Closed'
  createdAt: string
  resolvedAt: string | null
}

export type ComplaintSummary = {
  totalComplaints: number
  pendingCount: number
  assignedCount: number
  processingCount: number
  resolvedCount: number
  closedCount: number
}

export async function getComplaintsSummary(buildingId?: string): Promise<ComplaintSummary> {
  const params = new URLSearchParams()
  if (buildingId) params.append('buildingId', buildingId)

  const res = await fetch(`${apiUrl}/complaints/summary?${params.toString()}`)
  if (!res.ok) throw new Error('Không thể tải tổng quan sự cố')
  return res.json()
}

export async function getComplaints(
  buildingId?: string,
  category?: string,
  status?: string,
  search?: string
): Promise<ComplaintItem[]> {
  const params = new URLSearchParams()
  if (buildingId) params.append('buildingId', buildingId)
  if (category && category !== 'All') params.append('category', category)
  if (status && status !== 'All') params.append('status', status)
  if (search) params.append('search', search)

  const res = await fetch(`${apiUrl}/complaints?${params.toString()}`)
  if (!res.ok) throw new Error('Không thể tải danh sách khiếu nại')
  return res.json()
}

export async function getComplaintDetail(id: string): Promise<ComplaintItem> {
  const res = await fetch(`${apiUrl}/complaints/${id}`)
  if (!res.ok) throw new Error('Không tìm thấy sự cố')
  return res.json()
}

export async function createComplaint(data: {
  residentId: string
  apartmentId: string
  category: string
  title: string
  content: string
  attachedImageUrl?: string
}): Promise<{ id: string; message: string }> {
  const res = await fetch(`${apiUrl}/complaints`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data)
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi tiếp nhận phản ánh')
  return json
}

export async function assignComplaint(
  id: string,
  assignedToRoleOrName: string,
  note?: string
): Promise<{ message: string }> {
  const res = await fetch(`${apiUrl}/complaints/${id}/assign`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ complaintId: id, assignedToRoleOrName, note })
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi phân công xử lý')
  return json
}

export async function resolveComplaint(
  id: string,
  resolvedImageUrl: string,
  resolutionNote?: string
): Promise<{ message: string }> {
  const res = await fetch(`${apiUrl}/complaints/${id}/resolve`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ complaintId: id, resolvedImageUrl, resolutionNote })
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi nghiệm thu sự cố')
  return json
}

export async function updateComplaintStatus(
  id: string,
  status: string
): Promise<{ message: string }> {
  const res = await fetch(`${apiUrl}/complaints/${id}/status`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ complaintId: id, status })
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi cập nhật trạng thái')
  return json
}

// ==========================================
// TIỆN ÍCH & ĐẶT LỊCH (AMENITIES FOR WEB)
// ==========================================

export type AmenityItem = {
  id: string
  name: string
  imageUrl: string | null
  maxCapacity: number
  openTime: string
  closeTime: string
  slotDurationMinutes: number
  isActive: boolean
}

export type AmenityBookingItem = {
  id: string
  amenityId: string
  amenityName: string
  residentName: string
  residentPhone: string
  apartmentNumber: string
  bookingDate: string
  startTime: string
  endTime: string
  numberOfGuests: number
  status: 'Confirmed' | 'Cancelled' | 'Completed' | string
  createdAt: string
}

export async function getAllAmenities(): Promise<AmenityItem[]> {
  const res = await fetch(`${apiUrl}/amenities`)
  if (!res.ok) throw new Error('Không thể tải danh sách tiện ích')
  return res.json()
}

export async function getAllAmenityBookings(params?: {
  status?: string
  amenityId?: string
}): Promise<AmenityBookingItem[]> {
  const query = new URLSearchParams()
  if (params?.status && params.status !== 'All') query.set('status', params.status)
  if (params?.amenityId && params.amenityId !== 'All') query.set('amenityId', params.amenityId)

  const url = `${apiUrl}/amenities/all-bookings${query.toString() ? `?${query.toString()}` : ''}`
  const res = await fetch(url)
  if (!res.ok) throw new Error('Không thể tải danh sách đặt lịch')
  return res.json()
}

export async function updateBookingStatus(
  bookingId: string,
  status: 'Confirmed' | 'Cancelled' | 'Completed'
): Promise<{ message: string }> {
  const res = await fetch(`${apiUrl}/amenities/bookings/${bookingId}/status`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ status })
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi cập nhật trạng thái đặt lịch')
  return json
}

// ==========================================
// TÀI KHOẢN, PHÂN QUYỀN & AUDIT TRAILS
// ==========================================

export type StaffAccountItem = {
  id: string
  username: string
  email: string
  isActive: boolean
  managedBuildingId?: string | null
  managedBuildingName?: string | null
  roleCode: string
  roleName: string
  roleDescription: string
  createdAt: string
}

export type AuditTrailItem = {
  id: string
  accountId: string | null
  username: string
  actionType: 'INSERT' | 'UPDATE' | 'DELETE' | 'LOGIN' | string
  tableName: string
  recordId: string
  oldValues: string | null
  newValues: string | null
  ipAddress: string | null
  timestamp: string
}

export type ResidentAccountItem = {
  id: string
  residentId: string
  username: string
  email: string
  isActive: boolean
  fullName: string
  phone: string
  residentType: string
  apartmentCode: string
  createdAt: string
}

export async function getStaffAccounts(): Promise<StaffAccountItem[]> {
  const res = await fetch(`${apiUrl}/accounts/staff`)
  if (!res.ok) throw new Error('Không thể tải danh sách nhân viên')
  return res.json()
}

export type AvailableResidentForAccountItem = {
  residentId: string
  fullName: string
  phoneNumber: string
  email: string
  apartmentNumber: string
}

export async function getAvailableResidentsForAccount(): Promise<AvailableResidentForAccountItem[]> {
  const res = await fetch(`${apiUrl}/accounts/residents/available`)
  if (!res.ok) throw new Error('Không thể tải danh sách cư dân chưa có tài khoản')
  return res.json()
}

export async function createResidentAccount(payload: {
  residentId: string
  username: string
  email: string
  password: string
  actorAccountId?: string
}): Promise<{ accountId: string; message: string }> {
  const res = await fetch(`${apiUrl}/accounts/residents`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi tạo tài khoản cư dân')
  return json
}

export async function updateResidentAccount(
  id: string,
  payload: {
    username: string
    email?: string
    fullName?: string
    phone?: string
    newPassword?: string
    actorAccountId?: string
  }
): Promise<{ message: string }> {
  const res = await fetch(`${apiUrl}/accounts/residents/${id}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi cập nhật tài khoản cư dân')
  return json
}

export async function getResidentAccounts(): Promise<ResidentAccountItem[]> {
  const res = await fetch(`${apiUrl}/accounts/residents`)
  if (!res.ok) throw new Error('Không thể tải danh sách tài khoản cư dân')
  return res.json()
}

export async function toggleAccountStatus(id: string): Promise<{ message: string }> {
  const res = await fetch(`${apiUrl}/accounts/${id}/toggle-status`, {
    method: 'POST'
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Lỗi đổi trạng thái tài khoản')
  return json
}

export async function getAuditTrails(): Promise<AuditTrailItem[]> {
  const res = await fetch(`${apiUrl}/audit-trails`)
  if (!res.ok) throw new Error('Không thể tải nhật ký kiểm toán')
  return res.json()
}

export async function loginStaff(usernameOrEmail: string, password: string): Promise<{
  accountId: string
  username: string
  fullName: string
  email: string
  roleCode?: string
  roleName?: string
  role?: string
  managedBuildingId?: string | null
  managedBuildingName?: string | null
  message: string
}> {
  const res = await fetch(`${apiUrl}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ usernameOrEmail, password })
  })
  const json = await res.json()
  if (!res.ok) throw new Error(json.message || 'Đăng nhập không thành công')
  return json
}

// ==========================================
// PHÂN QUYỀN ĐỘNG (DYNAMIC RBAC)
// ==========================================

export type RbacMatrixMap = Record<string, Record<string, boolean>>

export type RbacRoleItem = {
  id: string
  roleCode: string
  roleName: string
  description: string
}

export async function getRbacRoles(): Promise<RbacRoleItem[]> {
  const res = await fetch(`${apiUrl}/rbac/roles`)
  if (!res.ok) throw new Error('Không thể tải danh sách vai trò')
  return res.json()
}

async function parseJsonSafe(res: Response) {
  const text = await res.text()
  if (!text) return {}
  try {
    return JSON.parse(text)
  } catch {
    return { message: text }
  }
}

export async function createRbacRole(payload: {
  roleName: string
  description?: string
  assignedAccountIds?: string[]
  initialPermissions?: string[]
  actorAccountId?: string
}): Promise<{ id: string; roleCode: string; roleName: string; message: string }> {
  const res = await fetch(`${apiUrl}/rbac/roles`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) {
    if (res.status === 404) {
      throw new Error('Backend chưa nạp API mới. Vui lòng tắt rồi chạy lại Backend (dotnet run)!')
    }
    throw new Error(json.message || 'Không thể tạo vai trò mới')
  }
  return json
}

export type CustomPermItem = {
  id: string
  name: string
  isAction: boolean
}

export async function getCustomPermissions(): Promise<CustomPermItem[]> {
  const res = await fetch(`${apiUrl}/rbac/actions`)
  if (!res.ok) return []
  return res.json()
}

export async function createCustomPermission(payload: {
  permName: string
  isAction?: boolean
  actorAccountId?: string
}): Promise<{ id: string; name: string; isAction: boolean; message: string }> {
  const res = await fetch(`${apiUrl}/rbac/actions`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) {
    if (res.status === 404) {
      throw new Error('Backend chưa nạp API mới. Vui lòng tắt rồi chạy lại Backend (dotnet run)!')
    }
    throw new Error(json.message || 'Không thể thêm quyền mới')
  }
  return json
}

export async function updateCustomPermission(
  id: string,
  payload: {
    permName: string
    isAction?: boolean
    actorAccountId?: string
  }
): Promise<{ id: string; name: string; isAction: boolean; message: string }> {
  const res = await fetch(`${apiUrl}/rbac/actions/${encodeURIComponent(id)}`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) {
    if (res.status === 404) {
      throw new Error(json.message || 'Không tìm thấy quyền để sửa (hoặc Backend chưa restart).')
    }
    throw new Error(json.message || 'Không thể cập nhật quyền')
  }
  return json
}

export async function deleteCustomPermission(id: string, actorAccountId?: string): Promise<{ message: string }> {
  const query = actorAccountId ? `?actorAccountId=${encodeURIComponent(actorAccountId)}` : ''
  const res = await fetch(`${apiUrl}/rbac/actions/${encodeURIComponent(id)}${query}`, {
    method: 'DELETE'
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) {
    if (res.status === 404) {
      throw new Error(json.message || 'Không tìm thấy quyền để xóa (hoặc Backend chưa restart).')
    }
    throw new Error(json.message || 'Không thể xóa quyền')
  }
  return json
}

export async function getRbacMatrix(): Promise<RbacMatrixMap> {
  const res = await fetch(`${apiUrl}/rbac/matrix`)
  if (!res.ok) throw new Error('Không thể tải ma trận phân quyền')
  return res.json()
}

export async function getRolePermissions(roleCode: string): Promise<{ roleCode: string; allowedModules: string[] }> {
  const res = await fetch(`${apiUrl}/rbac/permissions?role=${encodeURIComponent(roleCode)}`)
  if (!res.ok) throw new Error('Không thể tải quyền của vai trò')
  return res.json()
}

export async function createStaffAccount(payload: {
  username: string
  email: string
  password: string
  roleCode: string
  actorAccountId?: string
}): Promise<{ accountId: string; message: string }> {
  const res = await fetch(`${apiUrl}/accounts/staff`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) {
    if (res.status === 404) {
      throw new Error('Backend chưa nạp API mới. Vui lòng tắt rồi chạy lại Backend (dotnet run)!')
    }
    throw new Error(json.message || 'Không thể tạo tài khoản')
  }
  return json
}

export async function toggleRbacPermission(
  moduleId: string,
  roleCode: string,
  allowed: boolean,
  actorAccountId?: string
): Promise<{ message: string; moduleId: string; roleCode: string; allowed: boolean }> {
  const res = await fetch(`${apiUrl}/rbac/toggle`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ moduleId, roleCode, allowed, actorAccountId })
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) throw new Error(json.message || 'Không thể cập nhật quyền')
  return json
}

export async function uploadImageFile(file: File, folder: 'uploads' | 'complaints' | 'meters' | 'docs' | 'vehicles' = 'uploads'): Promise<string> {
  const form = new FormData()
  form.append('file', file)
  const res = await fetch(`${apiUrl}/upload?folder=${encodeURIComponent(folder)}`, {
    method: 'POST',
    body: form
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) {
    if (res.status === 404) {
      throw new Error('Backend chưa nạp API /api/upload. Hãy dừng và chạy lại dotnet run!')
    }
    throw new Error(json.message || `Không thể tải ảnh lên máy chủ (HTTP ${res.status})`)
  }
  return json.url as string
}

export async function updateStaffBuilding(id: string, managedBuildingId: string | null): Promise<{ message: string }> {
  const res = await fetch(`${apiUrl}/accounts/staff/${id}/building`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ managedBuildingId })
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) throw new Error(json.message || 'Không thể cập nhật tòa nhà phụ trách')
  return json
}

export type ViewingRequestItem = {
  id: string
  fullName: string
  phoneNumber: string
  email: string
  buildingId: string | null
  buildingName: string
  apartmentNumber: string
  preferredDate: string
  note: string
  status: 'Pending' | 'Confirmed' | 'Completed' | 'Cancelled' | string
  createdAt: string
}

export async function getViewingRequests(buildingId?: string): Promise<ViewingRequestItem[]> {
  const query = buildingId && buildingId !== 'All' ? `?buildingId=${encodeURIComponent(buildingId)}` : ''
  const res = await fetch(`${apiUrl}/viewing-requests${query}`)
  if (!res.ok) return []
  return res.json()
}

export async function createViewingRequest(payload: {
  fullName: string
  phoneNumber: string
  email?: string
  buildingId?: string
  apartmentNumber?: string
  preferredDate?: string
  note?: string
}): Promise<{ id: string; message: string }> {
  const res = await fetch(`${apiUrl}/viewing-requests`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) throw new Error(json.message || 'Không thể gửi đăng ký xem nhà')
  return json
}

export async function updateViewingRequestStatus(id: string, status: string): Promise<{ message: string; emailSent?: boolean; contactEmail?: string; contactPhone?: string }> {
  const res = await fetch(`${apiUrl}/viewing-requests/${id}/status`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ status })
  })
  const json = await parseJsonSafe(res)
  if (!res.ok) throw new Error(json.message || 'Không thể cập nhật trạng thái')
  return json
}


