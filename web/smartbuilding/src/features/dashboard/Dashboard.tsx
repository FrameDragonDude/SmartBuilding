import { useEffect, useState } from 'react'
import { metrics as defaultMetrics, residentRequests as defaultRequests, workOrders as defaultWorkOrders } from '../../data/dashboard'
import { Icon } from '../../components/Icon'
import {
  getResidentMetrics,
  getComplaints,
  getInvoiceSummary,
  getViewingRequests,
  updateViewingRequestStatus,
  type ResidentSummaryMetrics,
  type ComplaintItem,
  type InvoiceSummary,
  type ViewingRequestItem
} from '../../data/api'

export function Dashboard({ query, buildingId, onNavigate }: { query: string; buildingId?: string; onNavigate?: (moduleId: string) => void }) {
  const [resMetrics, setResMetrics] = useState<ResidentSummaryMetrics | null>(null)
  const [complaints, setComplaints] = useState<ComplaintItem[]>([])
  const [invSummary, setInvSummary] = useState<InvoiceSummary | null>(null)
  const [viewingRequests, setViewingRequests] = useState<ViewingRequestItem[]>([])
  const [showAllComplaints, setShowAllComplaints] = useState(false)

  const loadViewingRequests = () => {
    getViewingRequests(buildingId !== 'All' ? buildingId : undefined)
      .then(data => setViewingRequests(data))
      .catch(() => {})
  }

  useEffect(() => {
    getResidentMetrics(buildingId)
      .then(data => setResMetrics(data))
      .catch(() => {})

    getComplaints(buildingId !== 'All' ? buildingId : undefined)
      .then(data => setComplaints(data))
      .catch(() => {})

    getInvoiceSummary(undefined, undefined, buildingId !== 'All' ? buildingId : undefined)
      .then((data: InvoiceSummary) => setInvSummary(data))
      .catch(() => {})

    loadViewingRequests()
  }, [buildingId])

  // Computed live metrics with fallback to defaults
  const totalApartments = resMetrics ? resMetrics.totalApartments.toString() : defaultMetrics[0].value
  const occupancyRate = resMetrics
    ? `${((resMetrics.occupiedApartments / (resMetrics.totalApartments || 1)) * 100).toFixed(1)}%`
    : '96.8%'

  const paidAmountText = invSummary
    ? invSummary.paidAmount >= 1_000_000_000
      ? `${(invSummary.paidAmount / 1_000_000_000).toFixed(2)} tỷ`
      : invSummary.paidAmount >= 1_000_000
      ? `${(invSummary.paidAmount / 1_000_000).toFixed(1)} triệu`
      : `${invSummary.paidAmount.toLocaleString('vi-VN')} đ`
    : defaultMetrics[1].value

  const collectionRateText = invSummary && invSummary.totalAmount > 0
    ? `${((invSummary.paidAmount / invSummary.totalAmount) * 100).toFixed(1)}% đã thu`
    : '0% đã thu'

  const maintenanceCount = resMetrics
    ? Math.max(0, resMetrics.totalApartments - resMetrics.occupiedApartments - resMetrics.availableApartments)
    : 0

  const technicalCount = complaints.length
    ? complaints.filter(c => c.status !== 'Resolved' && c.status !== 'Closed').length.toString()
    : defaultMetrics[2].value

  const overdueCount = invSummary
    ? invSummary.overdueCount.toString()
    : defaultMetrics[3].value

  const liveMetrics = [
    { icon: 'apartment', tone: 'blue', label: 'Tổng căn hộ', value: totalApartments, note: `${occupancyRate} đã lấp đầy`, trend: 'trending_up' },
    { icon: 'payments', tone: 'green', label: 'Tổng đã thu', value: paidAmountText, note: collectionRateText, trend: 'trending_up' },
    { icon: 'engineering', tone: 'amber', label: 'Yêu cầu sự cố', value: technicalCount, note: `${technicalCount} đang xử lý`, trend: 'schedule' },
    { icon: 'warning', tone: 'red', label: 'Hóa đơn quá hạn', value: overdueCount, note: 'Theo dõi cước phát sinh', trend: 'priority_high' },
  ]

  // Live resident requests from database complaints
  const visibleComplaints = showAllComplaints ? complaints : complaints.slice(0, 5)
  const liveRequests = complaints.length > 0
    ? visibleComplaints.map(c => ({
        unit: c.apartmentNumber ? `Căn ${c.apartmentNumber}` : 'Căn hộ',
        name: c.residentName || 'Cư dân',
        detail: c.title,
        time: c.createdAt ? new Date(c.createdAt).toLocaleDateString('vi-VN') : 'Gần đây',
        status: c.status === 'Pending' ? 'Chờ duyệt' : c.status === 'Processing' ? 'Đang xử lý' : c.status === 'Resolved' ? 'Đã hoàn tất' : c.status,
        tone: c.status === 'Pending' ? 'amber' : c.status === 'Processing' ? 'blue' : 'green'
      }))
    : defaultRequests

  const filteredRequests = liveRequests.filter((item) =>
    `${item.unit} ${item.name} ${item.detail}`.toLowerCase().includes(query.toLowerCase())
  )

  const liveWorkOrders = complaints.length > 0
    ? complaints.slice(0, 4).map(c => ({
        code: c.id,
        title: c.title,
        location: `Căn ${c.apartmentNumber} · ${c.category}`,
        status: c.status === 'Pending' ? 'Chờ phân công' : c.status === 'Processing' ? 'Đang xử lý' : c.status === 'Resolved' ? 'Đã xử lý' : 'Đã đóng'
      }))
    : defaultWorkOrders

  return (
    <>
      <section className="metric-grid">
        {liveMetrics.map((item) => (
          <article className="metric-card" key={item.label}>
            <span className={`metric-icon ${item.tone}`}><Icon name={item.icon} /></span>
            <label>{item.label}</label>
            <strong>{item.value}</strong>
            <small className={item.tone}><Icon name={item.trend} />{item.note}</small>
          </article>
        ))}
      </section>

      <section className="insight-grid">
        <article className="panel finance">
          <PanelTitle eyebrow="TÀI CHÍNH" title="Tiến độ thu phí" />
          <div className="amount">
            <strong>{invSummary ? `${(invSummary.paidAmount).toLocaleString('vi-VN')} đ` : '2.860.000.000 đ'}</strong>
            <span>trên {invSummary ? `${(invSummary.totalAmount).toLocaleString('vi-VN')} đ` : '3.398.000.000 đ'}</span>
          </div>
          <div className="progress"><i /></div>
          <div className="chart">
            {[38, 52, 45, 70, 60, 86, 76].map((height, index) => (
              <i key={index} className={index === 6 ? 'today' : ''} style={{ height: `${height}%` }} />
            ))}
          </div>
          <div className="chart-labels">
            <span>T2</span><span>T3</span><span>T4</span><span>T5</span><span>T6</span><span>T7</span><span>CN</span>
          </div>
        </article>

        <article className="panel occupancy">
          <PanelTitle eyebrow="CÔNG SUẤT" title="Trạng thái căn hộ" />
          <div className="donut">
            <div>
              <strong>{occupancyRate}</strong>
              <span>Đã lấp đầy</span>
            </div>
          </div>
          <div className="legend">
            <span><i className="occupied" />Đang ở <b>{resMetrics ? resMetrics.occupiedApartments : '0'}</b></span>
            <span><i className="available" />Còn trống <b>{resMetrics ? resMetrics.availableApartments : '0'}</b></span>
            <span><i className="maintenance" />Bảo trì <b>{maintenanceCount}</b></span>
          </div>
        </article>

        <article className="panel systems">
          <PanelTitle eyebrow="HỆ THỐNG" title="Trạm vận hành" />
          <span className="online"><i />TRỰC TUYẾN</span>
          <Node icon="dns" title="API Gateway Central" note="Kết nối MySQL ổn định (28 bảng)" rate="99,98%" />
          <Node icon="videocam" title="Hệ thống thẻ xe RFID" note="Đã đồng bộ cổng kiểm soát" rate="100%" />
          <button className="link-button" onClick={() => onNavigate?.('roles')}>Xem phân quyền & nhật ký hệ thống <Icon name="arrow_forward" /></button>
        </article>
      </section>

      <section className="content-grid">
        <article className="panel">
          <PanelTitle
            eyebrow="CƯ DÂN"
            title={`Phản ánh & Yêu cầu từ Mobile (${complaints.length})`}
            action={showAllComplaints ? 'Thu gọn' : `Xem tất cả (${complaints.length})`}
            onAction={() => setShowAllComplaints(prev => !prev)}
          />
          {filteredRequests.map((item, idx) => (
            <div
              className="resident-row"
              key={`${item.unit}-${idx}`}
              style={{ cursor: onNavigate ? 'pointer' : 'default' }}
              onClick={() => onNavigate?.('complaints')}
              title="Bấm để mở trang Phản ánh & Nghiệm thu"
            >
              <span className="resident-avatar">{item.name ? item.name[0] : 'C'}</span>
              <div>
                <strong>{item.name}</strong>
                <small>{item.detail}</small>
              </div>
              <div className="unit">
                <strong>{item.unit}</strong>
                <small>{item.time}</small>
              </div>
              <span className={`badge ${item.tone}`}>{item.status}</span>
              <Icon name="chevron_right" />
            </div>
          ))}
          {!filteredRequests.length && <p className="empty">Không tìm thấy yêu cầu phù hợp.</p>}
          {onNavigate && complaints.length > 0 && (
            <div style={{ marginTop: '10px', textAlign: 'right' }}>
              <button className="link-button" onClick={() => onNavigate('complaints')}>
                Mở trang Phản ánh & Nghiệm thu <Icon name="arrow_forward" />
              </button>
            </div>
          )}
        </article>

        <article className="panel">
          <PanelTitle eyebrow="KỸ THUẬT" title="Phiếu công việc sự cố (Work Orders)" />
          {liveWorkOrders.map((item) => (
            <div className="work-order" key={item.code}>
              <span className="work-icon"><Icon name="construction" /></span>
              <div>
                <strong>{item.title}</strong>
                <small>{item.code} · {item.location}</small>
              </div>
              <span className="badge blue">{item.status}</span>
            </div>
          ))}
        </article>
      </section>

      {/* Khách đăng ký xem nhà mẫu từ trang công khai */}
      <section className="panel" style={{ marginTop: '16px' }}>
        <PanelTitle
          eyebrow="TƯ VẤN & LỄ TÂN"
          title={`Khách đăng ký xem nhà mẫu (${viewingRequests.filter(v => v.status === 'Pending').length} chờ liên hệ)`}
          action={onNavigate ? 'Quản lý tại Căn hộ & Cư dân' : undefined}
          onAction={onNavigate ? () => onNavigate('residents') : undefined}
        />
        {viewingRequests.length === 0 ? (
          <p className="empty">Chưa có khách hàng nào đăng ký xem nhà.</p>
        ) : (
          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(320px, 1fr))', gap: '10px' }}>
            {viewingRequests.slice(0, 6).map(vr => (
              <div key={vr.id} style={{ border: '1px solid #e2e8f0', borderRadius: '10px', padding: '12px 14px', display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: '10px', background: '#f8fafc' }}>
                <div>
                  <strong style={{ fontSize: '13px', color: '#0f172a' }}>{vr.fullName}</strong>{' '}
                  <span style={{ fontSize: '12px', color: '#2563eb', fontWeight: 700 }}>· {vr.phoneNumber}</span>
                  <div style={{ fontSize: '11.5px', color: '#475569', marginTop: '3px' }}>
                    {vr.buildingName} {vr.apartmentNumber ? `(${vr.apartmentNumber})` : ''} · Hẹn: {vr.preferredDate || 'Linh hoạt'}
                  </div>
                  {vr.note && <div style={{ fontSize: '11px', color: '#64748b', marginTop: '2px' }}>{vr.note}</div>}
                </div>
                <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'flex-end', gap: '6px' }}>
                  <span className={`badge ${vr.status === 'Completed' ? 'green' : vr.status === 'Confirmed' ? 'blue' : 'amber'}`}>
                    {vr.status === 'Pending' ? 'Chờ liên hệ' : vr.status === 'Confirmed' ? 'Đã hẹn lịch' : vr.status === 'Completed' ? 'Đã xem nhà' : 'Đã hủy'}
                  </span>
                  {vr.status === 'Pending' && (
                    <button
                      type="button"
                      onClick={async () => {
                        const res = await updateViewingRequestStatus(vr.id, 'Confirmed')
                        loadViewingRequests()
                        alert(res.message)
                      }}
                      style={{ padding: '4px 10px', borderRadius: '6px', border: 'none', background: '#2563eb', color: '#fff', fontSize: '11px', fontWeight: 600, cursor: 'pointer' }}
                    >
                      Xác nhận lịch
                    </button>
                  )}
                  {vr.status === 'Confirmed' && (
                    <button
                      type="button"
                      onClick={async () => {
                        const res = await updateViewingRequestStatus(vr.id, 'Completed')
                        loadViewingRequests()
                        alert(res.message)
                      }}
                      style={{ padding: '4px 10px', borderRadius: '6px', border: 'none', background: '#16a34a', color: '#fff', fontSize: '11px', fontWeight: 600, cursor: 'pointer' }}
                    >
                      Hoàn tất
                    </button>
                  )}
                  <div style={{ display: 'flex', gap: '4px' }}>
                    {vr.email && (
                      <a
                        href={`mailto:${vr.email}?subject=${encodeURIComponent(`[SmartBuilding] Xác nhận lịch tham quan ${vr.buildingName}`)}&body=${encodeURIComponent(`Xin chào ${vr.fullName},\n\nBan Quản Lý SmartBuilding xác nhận lịch tham quan căn hộ tại ${vr.buildingName} ${vr.apartmentNumber ? `(${vr.apartmentNumber})` : ''} vào ngày ${vr.preferredDate || 'theo lịch hẹn'}.\n\nHotline: 1900 8899.`)}`}
                        style={{ padding: '3px 8px', borderRadius: '6px', border: '1px solid #cbd5e1', background: '#fff', color: '#1e293b', fontSize: '10.5px', fontWeight: 600, textDecoration: 'none' }}
                        title={`Mở Gmail gửi tới ${vr.email}`}
                      >
                        Gửi Gmail
                      </a>
                    )}
                    {vr.phoneNumber && (
                      <a
                        href={`tel:${vr.phoneNumber}`}
                        style={{ padding: '3px 8px', borderRadius: '6px', border: '1px solid #cbd5e1', background: '#fff', color: '#1e293b', fontSize: '10.5px', fontWeight: 600, textDecoration: 'none' }}
                        title={`Gọi / Nhắn ${vr.phoneNumber}`}
                      >
                        Gọi SĐT
                      </a>
                    )}
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </section>
    </>
  )
}

function PanelTitle({ eyebrow, title, action, onAction }: { eyebrow: string; title: string; action?: string; onAction?: () => void }) {
  return (
    <div className="panel-title">
      <div>
        <span className="eyebrow">{eyebrow}</span>
        <h2>{title}</h2>
      </div>
      {action ? (
        <button className="link-button" onClick={onAction}>
          {action} <Icon name="arrow_forward" />
        </button>
      ) : (
        <button className="more"><Icon name="more_horiz" /></button>
      )}
    </div>
  )
}

function Node({ icon, title, note, rate }: { icon: string; title: string; note: string; rate: string }) {
  return (
    <div className="node">
      <span><Icon name={icon} /></span>
      <div><strong>{title}</strong><small>{note}</small></div>
      <b>{rate}</b>
    </div>
  )
}

