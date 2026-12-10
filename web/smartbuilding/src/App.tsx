import { useState, useEffect } from 'react'
import { Sidebar } from './components/Sidebar'
import { Topbar } from './components/Topbar'
import { navigation } from './data/navigation'
import { Dashboard } from './features/dashboard/Dashboard'
import { ResidentsPage } from './features/residents/ResidentsPage'
import { ParkingPage } from './features/parking/ParkingPage'
import { InvoicesPage } from './features/invoices/InvoicesPage'
import { PricingPage } from './features/pricing/PricingPage'
import { MepPage } from './features/mep/MepPage'
import { ComplaintsPage } from './features/complaints/ComplaintsPage'
import { AmenitiesPage } from './features/amenities/AmenitiesPage'
import { RolesPage } from './features/roles/RolesPage'
import { LoginPage } from './features/auth/LoginPage'
import { PublicHomePage } from './features/public/PublicHomePage'
import { getBuildings, getRolePermissions, getCustomPermissions, type BuildingItem, type CustomPermItem } from './data/api'

const defaultBuildings: BuildingItem[] = [
  { id: 'B1', name: 'Tòa Ruby Suites', buildingCode: 'RUBY-01', totalFloors: 25, totalBasements: 2, address: '01 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức', totalApartments: 14 },
  { id: 'B2', name: 'Tòa Aqua Premier', buildingCode: 'AQUA-02', totalFloors: 30, totalBasements: 3, address: '02 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức', totalApartments: 15 },
  { id: 'B3', name: 'Tòa Emerald Park', buildingCode: 'EMERALD-03', totalFloors: 28, totalBasements: 2, address: '03 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức', totalApartments: 12 },
  { id: 'B4', name: 'Tòa Diamond Crown', buildingCode: 'DIAMOND-04', totalFloors: 35, totalBasements: 3, address: '04 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức', totalApartments: 15 },
  { id: 'B5', name: 'Tòa Sapphire Sky', buildingCode: 'SAPPHIRE-05', totalFloors: 22, totalBasements: 2, address: '05 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức', totalApartments: 12 },
  { id: 'B6', name: 'Tòa Topaz Residence', buildingCode: 'TOPAZ-06', totalFloors: 20, totalBasements: 1, address: '06 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức', totalApartments: 9 },
  { id: 'B7', name: 'Tòa Opal Garden', buildingCode: 'OPAL-07', totalFloors: 26, totalBasements: 2, address: '07 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức', totalApartments: 12 },
  { id: 'B8', name: 'Tòa Pearl Plaza', buildingCode: 'PEARL-08', totalFloors: 32, totalBasements: 3, address: '08 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức', totalApartments: 15 }
]

type UserState = {
  accountId: string
  username: string
  fullName: string
  role: string
  managedBuildingId?: string | null
  managedBuildingName?: string | null
}

export default function App() {
  const [currentUser, setCurrentUser] = useState<UserState | null>(() => {
    try {
      const saved = localStorage.getItem('smartbuilding_user')
      return saved ? JSON.parse(saved) : null
    } catch {
      return null
    }
  })

  const [active, setActive] = useState('dashboard')
  const [query, setQuery] = useState('')
  const [navOpen, setNavOpen] = useState(false)
  const [createResidentTrigger, setCreateResidentTrigger] = useState(false)
  const [createParkingTrigger, setCreateParkingTrigger] = useState(false)
  const [createRoleTrigger, setCreateRoleTrigger] = useState(false)
  const [buildings, setBuildings] = useState<BuildingItem[]>(defaultBuildings)
  const [selectedBuildingId, setSelectedBuildingId] = useState<string>('All')
  const [showLogin, setShowLogin] = useState(false)
  const [allowedModules, setAllowedModules] = useState<string[]>(navigation.map((n) => n.id))
  const [customModules, setCustomModules] = useState<CustomPermItem[]>([])

  const refreshPermissions = async (roleCode?: string) => {
    const role = roleCode || currentUser?.role
    if (!role) return
    try {
      const [res, customData] = await Promise.all([
        getRolePermissions(role),
        getCustomPermissions().catch(() => [])
      ])
      setCustomModules(customData)
      if (res.allowedModules && res.allowedModules.length > 0) {
        setAllowedModules(res.allowedModules)
        return
      }
    } catch {
      // fallback default role map if backend offline
    }
    const fallbackMap: Record<string, string[]> = {
      SuperAdmin: navigation.map((n) => n.id),
      BuildingManager: ['dashboard', 'residents', 'invoices', 'mep', 'parking', 'amenities', 'complaints', 'pricing'],
      Accountant: ['dashboard', 'invoices', 'mep', 'pricing'],
      Technician: ['dashboard', 'mep', 'complaints'],
      SecurityChief: ['dashboard', 'residents', 'parking', 'complaints'],
      FrontDesk: ['dashboard', 'residents', 'amenities', 'complaints']
    }
    setAllowedModules(fallbackMap[role] || ['dashboard'])
  }

  const isBuildingLocked = Boolean(
    currentUser && currentUser.role !== 'SuperAdmin' && currentUser.managedBuildingId
  )

  useEffect(() => {
    if (currentUser?.role) {
      refreshPermissions(currentUser.role)
    }
    if (currentUser && currentUser.role !== 'SuperAdmin' && currentUser.managedBuildingId) {
      setSelectedBuildingId(currentUser.managedBuildingId)
    } else if (currentUser?.role === 'SuperAdmin') {
      setSelectedBuildingId('All')
    }
  }, [currentUser?.accountId, currentUser?.role, currentUser?.managedBuildingId])

  useEffect(() => {
    getBuildings()
      .then(data => {
        if (data && data.length > 0) {
          setBuildings(data)
        }
      })
      .catch(() => {
        // use default fallback
      })
  }, [])

  const handleLogout = () => {
    localStorage.removeItem('smartbuilding_user')
    setCurrentUser(null)
    setShowLogin(false)
  }

  if (!currentUser) {
    if (showLogin) {
      return <LoginPage onLoginSuccess={setCurrentUser} onBackToPublic={() => setShowLogin(false)} />
    }
    return <PublicHomePage onOpenAdminLogin={() => setShowLogin(true)} />
  }

  const selectedBuilding = selectedBuildingId === 'All' ? null : (buildings.find(b => b.id === selectedBuildingId) || buildings[0])
  const customModuleMatch = customModules.find((cm) => cm.id === active)
  const module =
    navigation.find((item) => item.id === active) ??
    (customModuleMatch ? { id: customModuleMatch.id, label: customModuleMatch.name, icon: 'tune', group: 'Quản trị' as const } : navigation[0])

  const selectModule = (id: string) => {
    setActive(id)
    setNavOpen(false)
  }

  const handleGlobalCreate = () => {
    if (active === 'residents') {
      setCreateResidentTrigger(true)
    } else if (active === 'parking') {
      setCreateParkingTrigger(true)
    } else if (active === 'roles') {
      setCreateRoleTrigger(true)
    } else if (active === 'invoices') {
      alert('Vui lòng sử dụng tính năng "Tính HĐ Tháng Mới" trên thanh công cụ.')
    } else if (active === 'amenities') {
      setActive('amenities')
    } else {
      setActive('residents')
      setCreateResidentTrigger(true)
    }
  }

  return (
    <div className="app-shell">
      <Sidebar
        active={active}
        onSelect={selectModule}
        open={navOpen}
        onClose={() => setNavOpen(false)}
        buildings={buildings}
        selectedBuildingId={selectedBuildingId}
        onSelectBuilding={setSelectedBuildingId}
        isBuildingLocked={isBuildingLocked}
        allowedModules={allowedModules}
        customModules={customModules}
      />
      <div className="page">
        <Topbar
          query={query}
          onQuery={setQuery}
          onMenu={() => setNavOpen(true)}
          buildings={buildings}
          selectedBuildingId={selectedBuildingId}
          onSelectBuilding={setSelectedBuildingId}
          isBuildingLocked={isBuildingLocked}
          currentUser={currentUser}
          onLogout={handleLogout}
        />
        <main>
          <section className="page-heading">
            <div>
              <span className="eyebrow">VẬN HÀNH TRUNG TÂM</span>
              <h1>{module.label}</h1>
              <p>
                {active === 'dashboard'
                  ? `Tổng quan trạng thái vận hành ${selectedBuilding ? selectedBuilding.name : `toàn bộ ${buildings.length} tòa nhà`}.`
                  : active === 'invoices'
                  ? `Quản lý doanh thu, lập hóa đơn, đối soát sao kê và xử lý nợ quá hạn tại ${selectedBuilding?.name || `toàn bộ ${buildings.length} tòa nhà`}.`
                  : active === 'pricing'
                  ? `Cấu hình định mức 04 dịch vụ vận hành cốt lõi, quy tắc ân hạn và chế tài tự động cho ${selectedBuilding?.name || `toàn bộ ${buildings.length} tòa nhà`}.`
                  : active === 'amenities'
                  ? `Quản lý tiện ích công cộng, khung giờ hoạt động và phê duyệt lịch đặt chỗ tại ${selectedBuilding?.name || `toàn bộ ${buildings.length} tòa nhà`}.`
                  : active === 'roles'
                  ? `Quản lý tài khoản nhân sự BQL, ma trận phân quyền động Dynamic RBAC và tra cứu vết kiểm toán Audit Trail.`
                  : `Quản lý ${module.label.toLowerCase()} tại ${selectedBuilding?.name || `toàn bộ ${buildings.length} tòa nhà`}.`}
              </p>
            </div>
            <div className="heading-actions">
              <button className="secondary-button">Tháng 09, 2026</button>
              {(currentUser.role === 'SuperAdmin' || allowedModules.includes('action:create')) && (
                <button className="primary-button" onClick={handleGlobalCreate}>
                  Tạo mới
                </button>
              )}
            </div>
          </section>

          {!allowedModules.includes(active) ? (
            <div style={{ background: '#fff', border: '1px solid #fecaca', borderRadius: '12px', padding: '40px', textAlign: 'center', maxWidth: '520px', margin: '40px auto' }}>
              <h2 style={{ color: '#dc2626', marginTop: 0 }}>403 — Không có quyền truy cập</h2>
              <p style={{ color: '#475569', fontSize: '14px' }}>
                Vai trò hiện tại (<strong>{currentUser.role}</strong>) chưa được cấp quyền truy cập phân hệ <strong>{module.label}</strong>.
                Vui lòng liên hệ SuperAdmin để bật quyền trong Ma trận Phân quyền Động.
              </p>
              <button
                className="primary-button"
                onClick={() => setActive(allowedModules[0] || 'dashboard')}
              >
                Quay về trang được phép
              </button>
            </div>
          ) : active === 'dashboard' ? (
            <Dashboard query={query} buildingId={selectedBuildingId} onNavigate={setActive} />
          ) : active === 'residents' ? (
            <ResidentsPage
              query={query}
              triggerCreateModal={createResidentTrigger}
              onResetTriggerCreate={() => setCreateResidentTrigger(false)}
              buildingId={selectedBuildingId}
              onSelectBuilding={setSelectedBuildingId}
            />
          ) : active === 'parking' ? (
            <ParkingPage
              query={query}
              triggerCreateModal={createParkingTrigger}
              onResetTriggerCreate={() => setCreateParkingTrigger(false)}
              buildingId={selectedBuildingId}
            />
          ) : active === 'invoices' ? (
            <InvoicesPage query={query} buildingId={selectedBuildingId} />
          ) : active === 'pricing' ? (
            <PricingPage query={query} buildingName={selectedBuilding?.name} />
          ) : active === 'mep' ? (
            <MepPage query={query} buildingId={selectedBuildingId} />
          ) : active === 'complaints' ? (
            <ComplaintsPage query={query} buildingId={selectedBuildingId} />
          ) : active === 'amenities' ? (
            <AmenitiesPage query={query} buildingId={selectedBuildingId} />
          ) : active === 'roles' ? (
            <RolesPage
              query={query}
              actorAccountId={currentUser.accountId}
              onPermissionsChanged={() => refreshPermissions(currentUser.role)}
              triggerCreateModal={createRoleTrigger}
              onResetTriggerCreate={() => setCreateRoleTrigger(false)}
            />
          ) : customModuleMatch ? (
            <div style={{ background: '#fff', border: '1px solid #e2e8f0', borderRadius: '12px', padding: '28px', maxWidth: '720px' }}>
              <h2 style={{ marginTop: 0, color: '#0f172a', fontSize: '18px' }}>{customModuleMatch.name}</h2>
              <p style={{ color: '#475569', fontSize: '14px', lineHeight: 1.6 }}>
                Phân hệ mở rộng được tạo động từ <strong>Ma trận Phân quyền RBAC</strong> (Mã quyền: <code>{customModuleMatch.id}</code>).
                Vai trò <strong>{currentUser.role}</strong> hiện đã được cấp phép truy cập phân hệ này.
              </p>
              <div style={{ marginTop: '16px', padding: '14px', background: '#f8fafc', borderRadius: '8px', border: '1px solid #e2e8f0', fontSize: '13px', color: '#334155' }}>
                <strong>Trạng thái quyền thao tác của bạn:</strong>{' '}
                {allowedModules.filter(m => m.startsWith('action:')).join(', ') || 'Chỉ xem'}
              </div>
            </div>
          ) : (
            <Dashboard query={query} buildingId={selectedBuildingId} />
          )}
        </main>
      </div>
    </div>
  )
}
