import { useEffect, useState } from 'react'
import { Icon } from '../../components/Icon'
import {
  getBuildings,
  getResidents,
  getAllAmenities,
  createViewingRequest,
  type BuildingItem,
  type Resident,
  type AmenityItem
} from '../../data/api'

interface Props {
  onOpenAdminLogin: () => void
}

export function PublicHomePage({ onOpenAdminLogin }: Props) {
  const [buildings, setBuildings] = useState<BuildingItem[]>([])
  const [availableApts, setAvailableApts] = useState<Resident[]>([])
  const [amenities, setAmenities] = useState<AmenityItem[]>([])
  const [selectedTower, setSelectedTower] = useState<string>('All')

  // Viewing request form state
  const [fullName, setFullName] = useState('')
  const [phoneNumber, setPhoneNumber] = useState('')
  const [email, setEmail] = useState('')
  const [buildingId, setBuildingId] = useState('B1')
  const [apartmentNumber, setApartmentNumber] = useState('')
  const [preferredDate, setPreferredDate] = useState('')
  const [note, setNote] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [submitSuccess, setSubmitSuccess] = useState<string | null>(null)
  const [submitError, setSubmitError] = useState<string | null>(null)

  useEffect(() => {
    Promise.all([
      getBuildings().catch(() => []),
      getResidents({ status: 'Available', buildingId: 'All' }).catch(() => []),
      getAllAmenities().catch(() => [])
    ]).then(([bData, aData, amData]) => {
      setBuildings(bData)
      setAvailableApts(aData)
      setAmenities(amData)
    })
  }, [])

  const scrollToForm = (bId?: string, aptNum?: string) => {
    if (bId && bId !== 'All') setBuildingId(bId)
    if (aptNum) setApartmentNumber(aptNum)
    document.getElementById('register-viewing')?.scrollIntoView({ behavior: 'smooth' })
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setSubmitting(true)
    setSubmitSuccess(null)
    setSubmitError(null)
    try {
      const res = await createViewingRequest({
        fullName,
        phoneNumber,
        email,
        buildingId,
        apartmentNumber,
        preferredDate,
        note
      })
      setSubmitSuccess(res.message)
      setFullName('')
      setPhoneNumber('')
      setEmail('')
      setApartmentNumber('')
      setPreferredDate('')
      setNote('')
    } catch (err: unknown) {
      setSubmitError(err instanceof Error ? err.message : 'Không thể gửi đăng ký xem nhà')
    } finally {
      setSubmitting(false)
    }
  }

  const filteredApts = availableApts
    .filter((a) => {
      if (selectedTower === 'All') return true
      const b = buildings.find((x) => x.id === selectedTower)
      const prefix = b?.buildingCode.split('-')[0] || ''
      return prefix ? a.apartmentNumber.startsWith(prefix.slice(0, 2)) || a.apartmentId.startsWith(selectedTower) : true
    })
    .slice(0, 9)

  return (
    <div style={{ minHeight: '100vh', background: '#f8fafc', color: '#0f172a', fontFamily: 'system-ui, -apple-system, sans-serif' }}>
      {/* Top Navbar */}
      <header style={{
        position: 'sticky',
        top: 0,
        zIndex: 50,
        background: 'rgba(255,255,255,0.95)',
        backdropFilter: 'blur(10px)',
        borderBottom: '1px solid #e2e8f0'
      }}>
        <div style={{ maxWidth: '1200px', margin: '0 auto', padding: '12px 24px', display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: '16px' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <div style={{ width: '38px', height: '38px', borderRadius: '10px', background: '#2563eb', color: '#fff', display: 'grid', placeItems: 'center' }}>
              <Icon name="apartment" />
            </div>
            <div>
              <strong style={{ display: 'block', fontSize: '16px', color: '#0f172a' }}>SmartBuilding Residence</strong>
              <small style={{ fontSize: '11px', color: '#64748b' }}>KHU ĐÔ THỊ XANH & CĂN HỘ THÔNG MINH</small>
            </div>
          </div>

          <nav style={{ display: 'flex', alignItems: 'center', gap: '20px', fontSize: '13px', fontWeight: 600, color: '#334155' }}>
            <a href="#towers" style={{ color: 'inherit', textDecoration: 'none' }}>8 Tòa tháp</a>
            <a href="#apartments" style={{ color: 'inherit', textDecoration: 'none' }}>Quỹ căn trống</a>
            <a href="#amenities" style={{ color: 'inherit', textDecoration: 'none' }}>Tiện ích 5★</a>
            <a href="#register-viewing" style={{ color: 'inherit', textDecoration: 'none' }}>Đăng ký xem nhà</a>
            <button
              type="button"
              onClick={onOpenAdminLogin}
              style={{
                padding: '8px 14px',
                borderRadius: '8px',
                border: '1px solid #cbd5e1',
                background: '#0f172a',
                color: '#fff',
                fontSize: '12px',
                fontWeight: 700,
                cursor: 'pointer',
                display: 'inline-flex',
                alignItems: 'center',
                gap: '6px'
              }}
            >
              <Icon name="admin_panel_settings" /> Cổng Ban Quản Lý
            </button>
          </nav>
        </div>
      </header>

      {/* Hero Section */}
      <section style={{
        position: 'relative',
        minHeight: '480px',
        display: 'flex',
        alignItems: 'center',
        background: `linear-gradient(115deg, rgba(15,23,42,0.84) 0%, rgba(30,58,138,0.68) 60%, rgba(15,23,42,0.55) 100%), url('/images/login-bg.jpg') center / cover no-repeat`,
        color: '#ffffff',
        padding: '64px 24px'
      }}>
        <div style={{ maxWidth: '1200px', margin: '0 auto', width: '100%', display: 'grid', gridTemplateColumns: '1.2fr 0.8fr', gap: '40px', alignItems: 'center' }}>
          <div>
            <span style={{ display: 'inline-block', padding: '5px 12px', borderRadius: '999px', background: 'rgba(56, 189, 248, 0.2)', border: '1px solid rgba(56, 189, 248, 0.4)', color: '#7dd3fc', fontSize: '12px', fontWeight: 700, marginBottom: '16px' }}>
              ĐẠI ĐÔ THỊ THÔNG MINH • TP. THỦ ĐỨC
            </span>
            <h1 style={{ fontSize: '42px', lineHeight: 1.15, margin: '0 0 16px', fontWeight: 800 }}>
              Không gian sống chuẩn Resort giữa lòng thành phố
            </h1>
            <p style={{ fontSize: '16px', lineHeight: 1.6, color: '#e2e8f0', margin: '0 0 28px', maxWidth: '600px' }}>
              Hệ sinh thái 8 tòa tháp cao cấp (Ruby, Aqua, Emerald, Diamond, Sapphire, Topaz, Opal, Pearl) tích hợp quản lý cư dân số, thẻ xe RFID thông minh, hồ bơi vô cực và công viên nội khu.
            </p>
            <div style={{ display: 'flex', gap: '12px', flexWrap: 'wrap' }}>
              <button
                type="button"
                onClick={() => scrollToForm()}
                style={{
                  padding: '13px 24px',
                  borderRadius: '10px',
                  border: 'none',
                  background: '#2563eb',
                  color: '#fff',
                  fontSize: '15px',
                  fontWeight: 700,
                  cursor: 'pointer',
                  boxShadow: '0 10px 25px rgba(37,99,235,0.4)'
                }}
              >
                Đăng ký tham quan nhà mẫu ngay
              </button>
              <a
                href="#apartments"
                style={{
                  padding: '13px 22px',
                  borderRadius: '10px',
                  border: '1px solid rgba(255,255,255,0.35)',
                  background: 'rgba(255,255,255,0.1)',
                  color: '#fff',
                  fontSize: '15px',
                  fontWeight: 600,
                  textDecoration: 'none'
                }}
              >
                Xem quỹ căn đang mở
              </a>
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '14px' }}>
            {[
              { val: `${buildings.length || 8} Tòa tháp`, lbl: 'Phân khu căn hộ cao cấp' },
              { val: `${availableApts.length}+ Căn`, lbl: 'Sẵn sàng bàn giao / thuê' },
              { val: `${amenities.length || 8} Tiện ích`, lbl: 'Hồ bơi, BBQ, Gym, Tennis' },
              { val: '24/7', lbl: 'An ninh RFID & App Cư dân' }
            ].map((s) => (
              <div key={s.lbl} style={{ background: 'rgba(15,23,42,0.65)', backdropFilter: 'blur(10px)', border: '1px solid rgba(255,255,255,0.16)', borderRadius: '14px', padding: '18px' }}>
                <div style={{ fontSize: '24px', fontWeight: 800, color: '#38bdf8' }}>{s.val}</div>
                <div style={{ fontSize: '12px', color: '#cbd5e1', marginTop: '4px' }}>{s.lbl}</div>
              </div>
            ))}
          </div>
        </div>
      </section>

      {/* 8 Towers Showcase */}
      <section id="towers" style={{ maxWidth: '1200px', margin: '0 auto', padding: '56px 24px 28px' }}>
        <div style={{ marginBottom: '24px' }}>
          <span style={{ fontSize: '12px', fontWeight: 700, color: '#2563eb', textTransform: 'uppercase' }}>PHÂN KHU DỰ ÁN</span>
          <h2 style={{ fontSize: '28px', margin: '6px 0 8px' }}>8 Tòa tháp SmartBuilding</h2>
          <p style={{ color: '#64748b', margin: 0 }}>Chọn tòa tháp để lọc quỹ căn hộ đang trống hoặc đặt lịch tham quan trực tiếp.</p>
        </div>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: '16px' }}>
          {buildings.map((b) => (
            <div key={b.id} style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '14px', padding: '18px', display: 'flex', flexDirection: 'column', gap: '8px', boxShadow: '0 2px 8px rgba(15,23,42,0.04)' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <span style={{ padding: '3px 8px', borderRadius: '6px', background: '#eff6ff', color: '#1d4ed8', fontSize: '11px', fontWeight: 700 }}>{b.buildingCode}</span>
                <span style={{ fontSize: '12px', color: '#64748b' }}>{b.totalFloors} tầng • {b.totalBasements} hầm</span>
              </div>
              <h3 style={{ margin: '4px 0 0', fontSize: '17px', color: '#0f172a' }}>{b.name}</h3>
              <p style={{ margin: 0, fontSize: '12px', color: '#64748b', flex: 1 }}>{b.address}</p>
              <button
                type="button"
                onClick={() => scrollToForm(b.id)}
                style={{ marginTop: '8px', padding: '8px 12px', borderRadius: '8px', border: '1px solid #bfdbfe', background: '#eff6ff', color: '#1d4ed8', fontSize: '12px', fontWeight: 700, cursor: 'pointer' }}
              >
                Đăng ký xem tòa này
              </button>
            </div>
          ))}
        </div>
      </section>

      {/* Available Apartments */}
      <section id="apartments" style={{ maxWidth: '1200px', margin: '0 auto', padding: '28px 24px' }}>
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'flex-end', flexWrap: 'wrap', gap: '12px', marginBottom: '20px' }}>
          <div>
            <span style={{ fontSize: '12px', fontWeight: 700, color: '#2563eb', textTransform: 'uppercase' }}>QUỸ CĂN ĐANG MỞ</span>
            <h2 style={{ fontSize: '28px', margin: '6px 0 0' }}>Căn hộ sẵn sàng tham quan ({availableApts.length})</h2>
          </div>
          <select
            value={selectedTower}
            onChange={(e) => setSelectedTower(e.target.value)}
            style={{ padding: '8px 14px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', fontSize: '13px', fontWeight: 600 }}
          >
            <option value="All">Tất cả 8 tòa nhà</option>
            {buildings.map((b) => (
              <option key={b.id} value={b.id}>{b.name}</option>
            ))}
          </select>
        </div>

        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: '14px' }}>
          {filteredApts.map((a) => (
            <div key={a.apartmentId} style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '12px', padding: '16px', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
              <div>
                <strong style={{ fontSize: '16px', color: '#1e293b' }}>{a.apartmentNumber}</strong>
                <div style={{ fontSize: '12px', color: '#16a34a', fontWeight: 600, marginTop: '3px' }}>● Sẵn sàng bàn giao / thuê</div>
              </div>
              <button
                type="button"
                onClick={() => scrollToForm(a.apartmentId.split('-')[0], a.apartmentNumber)}
                style={{ padding: '7px 12px', borderRadius: '8px', border: 'none', background: '#0f172a', color: '#fff', fontSize: '12px', fontWeight: 600, cursor: 'pointer' }}
              >
                Đặt lịch xem
              </button>
            </div>
          ))}
        </div>
      </section>

      {/* Amenities */}
      <section id="amenities" style={{ maxWidth: '1200px', margin: '0 auto', padding: '28px 24px' }}>
        <div style={{ marginBottom: '20px' }}>
          <span style={{ fontSize: '12px', fontWeight: 700, color: '#2563eb', textTransform: 'uppercase' }}>TIỆN ÍCH ĐẶC QUYỀN</span>
          <h2 style={{ fontSize: '28px', margin: '6px 0 0' }}>Hệ sinh thái tiện ích nội khu</h2>
        </div>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(260px, 1fr))', gap: '16px' }}>
          {amenities.map((am) => (
            <div key={am.id} style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '14px', overflow: 'hidden' }}>
              <img
                src={am.imageUrl || 'http://localhost:5169/storage/amenities/pool.jpg'}
                alt={am.name}
                style={{ width: '100%', height: '160px', objectFit: 'cover' }}
              />
              <div style={{ padding: '14px' }}>
                <strong style={{ fontSize: '15px', color: '#0f172a' }}>{am.name}</strong>
                <div style={{ fontSize: '12px', color: '#64748b', marginTop: '4px' }}>
                  Giờ mở cửa: {am.openTime?.slice(0, 5)} - {am.closeTime?.slice(0, 5)} • Sức chứa: {am.maxCapacity} người
                </div>
              </div>
            </div>
          ))}
        </div>
      </section>

      {/* Viewing Request Form */}
      <section id="register-viewing" style={{ background: '#0f172a', color: '#fff', padding: '56px 24px', marginTop: '36px' }}>
        <div style={{ maxWidth: '900px', margin: '0 auto', display: 'grid', gridTemplateColumns: '1fr 1.2fr', gap: '36px', alignItems: 'center' }}>
          <div>
            <span style={{ fontSize: '12px', fontWeight: 700, color: '#38bdf8', textTransform: 'uppercase' }}>TƯ VẤN & THAM QUAN</span>
            <h2 style={{ fontSize: '30px', margin: '8px 0 12px' }}>Đăng ký xem nhà mẫu SmartBuilding</h2>
            <p style={{ color: '#cbd5e1', fontSize: '14px', lineHeight: 1.6 }}>
              Để lại thông tin liên hệ và tòa nhà bạn quan tâm. Bộ phận Lễ tân & Ban Quản Lý sẽ sắp xếp chuyên viên dẫn bạn tham quan thực tế căn hộ và hệ thống tiện ích.
            </p>
            <div style={{ marginTop: '20px', fontSize: '13px', color: '#94a3b8', display: 'flex', flexDirection: 'column', gap: '8px' }}>
              <div>📍 Khu phức hợp SmartBuilding, Mai Chí Thọ, TP. Thủ Đức</div>
              <div>📞 Hotline BQL: 1900 8899 (08:00 - 20:00 hàng ngày)</div>
            </div>
          </div>

          <form onSubmit={handleSubmit} style={{ background: '#ffffff', color: '#0f172a', borderRadius: '16px', padding: '26px', display: 'flex', flexDirection: 'column', gap: '12px' }}>
            {submitSuccess && (
              <div style={{ padding: '10px 12px', borderRadius: '8px', background: '#dcfce7', color: '#15803d', fontSize: '13px', fontWeight: 600 }}>
                {submitSuccess}
              </div>
            )}
            {submitError && (
              <div style={{ padding: '10px 12px', borderRadius: '8px', background: '#fee2e2', color: '#b91c1c', fontSize: '13px', fontWeight: 600 }}>
                {submitError}
              </div>
            )}
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Họ và tên *</label>
              <input required value={fullName} onChange={(e) => setFullName(e.target.value)} placeholder="Nguyễn Minh Tuấn" style={{ width: '100%', padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', boxSizing: 'border-box' }} />
            </div>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Số điện thoại *</label>
                <input required value={phoneNumber} onChange={(e) => setPhoneNumber(e.target.value)} placeholder="0901234567" style={{ width: '100%', padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', boxSizing: 'border-box' }} />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Email</label>
                <input type="email" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="khachhang@gmail.com" style={{ width: '100%', padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', boxSizing: 'border-box' }} />
              </div>
            </div>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Tòa nhà quan tâm</label>
                <select value={buildingId} onChange={(e) => setBuildingId(e.target.value)} style={{ width: '100%', padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', boxSizing: 'border-box', background: '#fff' }}>
                  {buildings.map((b) => (
                    <option key={b.id} value={b.id}>{b.name}</option>
                  ))}
                </select>
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Ngày dự kiến xem</label>
                <input type="date" value={preferredDate} onChange={(e) => setPreferredDate(e.target.value)} style={{ width: '100%', padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', boxSizing: 'border-box' }} />
              </div>
            </div>
            <div>
              <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Mã căn / Nhu cầu ghi chú</label>
              <input value={apartmentNumber ? `Xem căn ${apartmentNumber}${note ? ' - ' + note : ''}` : note} onChange={(e) => { setApartmentNumber(''); setNote(e.target.value) }} placeholder="Ví dụ: Căn 2PN tầng trung, xem vào cuối tuần..." style={{ width: '100%', padding: '10px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', boxSizing: 'border-box' }} />
            </div>
            <button
              type="submit"
              disabled={submitting}
              style={{ marginTop: '6px', padding: '12px', borderRadius: '10px', border: 'none', background: '#2563eb', color: '#fff', fontSize: '14px', fontWeight: 700, cursor: 'pointer' }}
            >
              {submitting ? 'Đang gửi đăng ký...' : 'Gửi đăng ký tham quan'}
            </button>
          </form>
        </div>
      </section>
    </div>
  )
}
