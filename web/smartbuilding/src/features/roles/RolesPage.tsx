import { useEffect, useState } from 'react'
import { Icon } from '../../components/Icon'
import {
  getStaffAccounts,
  getResidentAccounts,
  getAvailableResidentsForAccount,
  createResidentAccount,
  updateResidentAccount,
  toggleAccountStatus,
  createStaffAccount,
  updateStaffBuilding,
  getBuildings,
  getAuditTrails,
  getRbacMatrix,
  getRbacRoles,
  createRbacRole,
  getCustomPermissions,
  createCustomPermission,
  updateCustomPermission,
  deleteCustomPermission,
  toggleRbacPermission,
  type StaffAccountItem,
  type ResidentAccountItem,
  type AvailableResidentForAccountItem,
  type BuildingItem,
  type AuditTrailItem,
  type RbacRoleItem
} from '../../data/api'
import '../../styles/roles.css'

const normalizeSearchText = (value: string) => value
  .normalize('NFD')
  .replace(/[\u0300-\u036f]/g, '')
  .replace(/đ/g, 'd')
  .replace(/Đ/g, 'D')
  .toLowerCase()

interface Props {
  query?: string
  actorAccountId?: string
  onPermissionsChanged?: () => void
  triggerCreateModal?: boolean
  onResetTriggerCreate?: () => void
}

const DEFAULT_ROLES: RbacRoleItem[] = [
  { id: 'R1', roleCode: 'SuperAdmin', roleName: 'SuperAdmin', description: 'Quản trị viên cấp cao' },
  { id: 'R2', roleCode: 'BuildingManager', roleName: 'Trưởng BQL', description: 'Trưởng Ban Quản Lý' },
  { id: 'R3', roleCode: 'Accountant', roleName: 'Kế toán', description: 'Kế toán trưởng' },
  { id: 'R4', roleCode: 'Technician', roleName: 'Kỹ thuật MEP', description: 'Kỹ sư vận hành' },
  { id: 'R5', roleCode: 'SecurityChief', roleName: 'An ninh/Bãi xe', description: 'Đội trưởng An ninh' },
  { id: 'R6', roleCode: 'FrontDesk', roleName: 'Lễ tân', description: 'Lễ tân tòa nhà' },
  { id: 'R7', roleCode: 'SanitationLead', roleName: 'Vệ sinh', description: 'Giám sát vệ sinh' }
]

const MODULE_SHORT_LABELS: Record<string, string> = {
  dashboard: 'Dashboard',
  residents: 'Cư dân',
  invoices: 'Hóa đơn',
  mep: 'Điện nước',
  parking: 'Bãi xe',
  amenities: 'Tiện ích',
  complaints: 'Sự cố',
  pricing: 'Biểu phí',
  roles: 'RBAC & Audit'
}

const ACTION_SHORT_LABELS: Record<string, string> = {
  'action:create': '+ Tạo',
  'action:update': '✎ Sửa',
  'action:delete': '✕ Xóa',
  'action:approve': '✓ Duyệt'
}

// Initial default permission matrix (fallback if backend is offline)
const initialModules: Array<{ id: string; name: string; isAction?: boolean; roles: Record<string, boolean> }> = [
  { id: 'dashboard', name: 'Bảng điều khiển (Dashboard)', roles: { SuperAdmin: true, BuildingManager: true, Accountant: true, Technician: true, SecurityChief: true, FrontDesk: true, SanitationLead: true } },
  { id: 'residents', name: 'Căn hộ & Cư dân (Residents)', roles: { SuperAdmin: true, BuildingManager: true, Accountant: false, Technician: false, SecurityChief: true, FrontDesk: true, SanitationLead: false } },
  { id: 'invoices', name: 'Hóa đơn & Thu phí (Finance)', roles: { SuperAdmin: true, BuildingManager: true, Accountant: true, Technician: false, SecurityChief: false, FrontDesk: false, SanitationLead: false } },
  { id: 'mep', name: 'Kỹ thuật & Điện nước (MEP)', roles: { SuperAdmin: true, BuildingManager: true, Accountant: true, Technician: true, SecurityChief: false, FrontDesk: false, SanitationLead: false } },
  { id: 'parking', name: 'Xe & Bãi đỗ RFID (Parking)', roles: { SuperAdmin: true, BuildingManager: true, Accountant: false, Technician: false, SecurityChief: true, FrontDesk: false, SanitationLead: false } },
  { id: 'amenities', name: 'Tiện ích & Đặt lịch (Amenities)', roles: { SuperAdmin: true, BuildingManager: true, Accountant: false, Technician: false, SecurityChief: false, FrontDesk: true, SanitationLead: false } },
  { id: 'complaints', name: 'Phản ánh & Nghiệm thu (Complaints)', roles: { SuperAdmin: true, BuildingManager: true, Accountant: false, Technician: true, SecurityChief: true, FrontDesk: true, SanitationLead: true } },
  { id: 'pricing', name: 'Cấu hình biểu phí (Tariff)', roles: { SuperAdmin: true, BuildingManager: true, Accountant: true, Technician: false, SecurityChief: false, FrontDesk: false, SanitationLead: false } },
  { id: 'roles', name: 'Phân quyền & Kiểm toán (RBAC)', roles: { SuperAdmin: true, BuildingManager: false, Accountant: false, Technician: false, SecurityChief: false, FrontDesk: false, SanitationLead: false } },
  { id: 'action:create', name: 'Quyền Tạo mới dữ liệu (Create)', isAction: true, roles: { SuperAdmin: true, BuildingManager: true, Accountant: true, Technician: true, SecurityChief: true, FrontDesk: true, SanitationLead: false } },
  { id: 'action:update', name: 'Quyền Chỉnh sửa dữ liệu (Update)', isAction: true, roles: { SuperAdmin: true, BuildingManager: true, Accountant: true, Technician: true, SecurityChief: true, FrontDesk: true, SanitationLead: true } },
  { id: 'action:delete', name: 'Quyền Xóa dữ liệu nhạy cảm (Delete)', isAction: true, roles: { SuperAdmin: true, BuildingManager: true, Accountant: false, Technician: false, SecurityChief: false, FrontDesk: false, SanitationLead: false } },
  { id: 'action:approve', name: 'Quyền Phê duyệt / Chốt sổ (Approve)', isAction: true, roles: { SuperAdmin: true, BuildingManager: true, Accountant: true, Technician: false, SecurityChief: true, FrontDesk: false, SanitationLead: false } }
]

export function RolesPage({ query = '', actorAccountId, onPermissionsChanged, triggerCreateModal, onResetTriggerCreate }: Props) {
  const [activeTab, setActiveTab] = useState<'accounts' | 'matrix' | 'audit'>('accounts')
  const [accountSubTab, setAccountSubTab] = useState<'staff' | 'residents'>('staff')
  const [staffList, setStaffList] = useState<StaffAccountItem[]>([])
  const [residentList, setResidentList] = useState<ResidentAccountItem[]>([])
  const [residentAccountSearch, setResidentAccountSearch] = useState('')
  const [residentAccountStatusFilter, setResidentAccountStatusFilter] = useState<'all' | 'active' | 'locked'>('all')
  const [residentAccountApartmentFilter, setResidentAccountApartmentFilter] = useState<'all' | 'linked' | 'unlinked'>('all')
  const [buildingsList, setBuildingsList] = useState<BuildingItem[]>([])
  const [rolesList, setRolesList] = useState<RbacRoleItem[]>(DEFAULT_ROLES)
  const [auditList, setAuditList] = useState<AuditTrailItem[]>([])
  const [permMatrix, setPermMatrix] = useState(initialModules)
  const [loading, setLoading] = useState(true)
  const [feedback, setFeedback] = useState<string | null>(null)
  const [selectedAuditLog, setSelectedAuditLog] = useState<AuditTrailItem | null>(null)

  // Create Staff Modal state
  const [isCreateOpen, setIsCreateOpen] = useState(false)
  const [newUsername, setNewUsername] = useState('')
  const [newEmail, setNewEmail] = useState('')
  const [newPassword, setNewPassword] = useState('123456')
  const [newRoleCode, setNewRoleCode] = useState<string>('FrontDesk')
  const [creating, setCreating] = useState(false)

  // Create Role Modal state
  const [isCreateRoleOpen, setIsCreateRoleOpen] = useState(false)
  const [roleNameInput, setRoleNameInput] = useState('')
  const [roleDescInput, setRoleDescInput] = useState('')
  const [selectedStaffForRole, setSelectedStaffForRole] = useState<string[]>([])
  const [selectedInitialPerms, setSelectedInitialPerms] = useState<string[]>(['dashboard', 'action:create', 'action:update'])
  const [creatingRole, setCreatingRole] = useState(false)

  // Create Custom Permission / Action Modal state
  const [isCreatePermOpen, setIsCreatePermOpen] = useState(false)
  const [permNameInput, setPermNameInput] = useState('')
  const [permIsActionInput, setPermIsActionInput] = useState(true)
  const [creatingPerm, setCreatingPerm] = useState(false)

  // Edit Custom Permission Modal state
  const [editingPerm, setEditingPerm] = useState<{ id: string; name: string; isAction: boolean } | null>(null)
  const [editPermName, setEditPermName] = useState('')
  const [editPermIsAction, setEditPermIsAction] = useState(true)
  const [savingEditPerm, setSavingEditPerm] = useState(false)

  // Create Resident Account Modal state
  const [isCreateResidentAccOpen, setIsCreateResidentAccOpen] = useState(false)
  const [availableResidents, setAvailableResidents] = useState<AvailableResidentForAccountItem[]>([])
  const [selectedResidentId, setSelectedResidentId] = useState('')
  const [resAccUsername, setResAccUsername] = useState('')
  const [resAccEmail, setResAccEmail] = useState('')
  const [resAccPassword, setResAccPassword] = useState('123456')
  const [creatingResAcc, setCreatingResAcc] = useState(false)

  // Edit Resident Account Modal state
  const [editingResidentAcc, setEditingResidentAcc] = useState<ResidentAccountItem | null>(null)
  const [editResUsername, setEditResUsername] = useState('')
  const [editResFullName, setEditResFullName] = useState('')
  const [editResPhone, setEditResPhone] = useState('')
  const [editResEmail, setEditResEmail] = useState('')
  const [editResPassword, setEditResPassword] = useState('')
  const [savingResAcc, setSavingResAcc] = useState(false)

  useEffect(() => {
    if (triggerCreateModal) {
      setIsCreateOpen(true)
      onResetTriggerCreate?.()
    }
  }, [triggerCreateModal, onResetTriggerCreate])

  const loadData = async () => {
    setLoading(true)
    try {
      const [staffData, residentData, buildingsData, auditData, matrixData, rolesData, customPermsData] = await Promise.all([
        getStaffAccounts(),
        getResidentAccounts().catch(() => []),
        getBuildings().catch(() => []),
        getAuditTrails(),
        getRbacMatrix().catch(() => null),
        getRbacRoles().catch(() => null),
        getCustomPermissions().catch(() => [])
      ])
      setStaffList(staffData)
      setResidentList(residentData)
      setBuildingsList(buildingsData)
      setAuditList(auditData)
      if (rolesData && rolesData.length > 0) {
        setRolesList(rolesData)
      }
      if (matrixData) {
        const merged = initialModules.map(m => ({
          ...m,
          roles: {
            ...m.roles,
            ...(matrixData[m.id] || {})
          }
        }))
        for (const cp of customPermsData) {
          if (!merged.some(m => m.id === cp.id)) {
            merged.push({
              id: cp.id,
              name: cp.isAction ? `Quyền ${cp.name}` : cp.name,
              isAction: cp.isAction,
              roles: matrixData[cp.id] || { SuperAdmin: true }
            })
          }
        }
        setPermMatrix(merged)
      }
    } catch (err) {
      console.error('Error loading roles data:', err)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    loadData()
  }, [])

  const handleToggleStatus = async (accountId: string, currentActive: boolean) => {
    try {
      await toggleAccountStatus(accountId)
      setStaffList(prev => prev.map(s => s.id === accountId ? { ...s, isActive: !currentActive } : s))
      setResidentList(prev => prev.map(r => r.id === accountId ? { ...r, isActive: !currentActive } : r))
      setFeedback(`Đã ${!currentActive ? 'mở khóa' : 'khóa'} tài khoản thành công! Quyền hạn có hiệu lực ngay lập tức.`)
      setTimeout(() => setFeedback(null), 4000)
    } catch {
      alert('Không thể cập nhật trạng thái tài khoản.')
    }
  }

  const handleToggleMatrixPerm = async (moduleId: string, role: string) => {
    const targetMod = permMatrix.find(m => m.id === moduleId)
    const currentVal = targetMod ? Boolean((targetMod.roles as Record<string, boolean>)[role]) : false
    const nextVal = !currentVal

    setPermMatrix(prev =>
      prev.map(m => {
        if (m.id === moduleId) {
          return {
            ...m,
            roles: {
              ...m.roles,
              [role]: nextVal
            }
          }
        }
        return m
      })
    )

    try {
      await toggleRbacPermission(moduleId, role, nextVal, actorAccountId)
      onPermissionsChanged?.()
      const freshAudits = await getAuditTrails().catch(() => null)
      if (freshAudits) setAuditList(freshAudits)
      setFeedback(`Đã lưu quyền "${role}" cho phân hệ "${moduleId}" (${nextVal ? 'Cho phép' : 'Ẩn/Chặn'}). In-memory Cache Invalidation đã kích hoạt tức thì & ghi vào Audit Trail!`)
    } catch {
      setFeedback(`Đã cập nhật tạm thời quyền "${role}" cho phân hệ "${moduleId}".`)
    }
    setTimeout(() => setFeedback(null), 4500)
  }

  const handleCreateStaff = async (e: React.FormEvent) => {
    e.preventDefault()
    setCreating(true)
    try {
      const res = await createStaffAccount({
        username: newUsername,
        email: newEmail,
        password: newPassword,
        roleCode: newRoleCode,
        actorAccountId
      })
      setIsCreateOpen(false)
      setNewUsername('')
      setNewEmail('')
      setNewPassword('123456')
      setFeedback(res.message)
      await loadData()
      onPermissionsChanged?.()
      setTimeout(() => setFeedback(null), 4000)
    } catch (err: unknown) {
      alert(err instanceof Error ? err.message : 'Không thể tạo tài khoản')
    } finally {
      setCreating(false)
    }
  }

  const handleToggleStaffForRole = (accountId: string) => {
    setSelectedStaffForRole(prev =>
      prev.includes(accountId) ? prev.filter(id => id !== accountId) : [...prev, accountId]
    )
  }

  const handleToggleInitialPerm = (permId: string) => {
    setSelectedInitialPerms(prev =>
      prev.includes(permId) ? prev.filter(id => id !== permId) : [...prev, permId]
    )
  }

  const handleCreateRole = async (e: React.FormEvent) => {
    e.preventDefault()
    setCreatingRole(true)
    try {
      const res = await createRbacRole({
        roleName: roleNameInput,
        description: roleDescInput,
        assignedAccountIds: selectedStaffForRole,
        initialPermissions: selectedInitialPerms,
        actorAccountId
      })
      setIsCreateRoleOpen(false)
      setRoleNameInput('')
      setRoleDescInput('')
      setSelectedStaffForRole([])
      setSelectedInitialPerms(['dashboard', 'action:create', 'action:update'])
      setFeedback(res.message)
      await loadData()
      onPermissionsChanged?.()
      setTimeout(() => setFeedback(null), 4000)
    } catch (err: unknown) {
      alert(err instanceof Error ? err.message : 'Không thể tạo vai trò mới')
    } finally {
      setCreatingRole(false)
    }
  }

  const handleCreatePerm = async (e: React.FormEvent) => {
    e.preventDefault()
    setCreatingPerm(true)
    try {
      const res = await createCustomPermission({
        permName: permNameInput,
        isAction: permIsActionInput,
        actorAccountId
      })
      setIsCreatePermOpen(false)
      setPermNameInput('')
      setPermIsActionInput(true)
      setFeedback(res.message)
      await loadData()
      onPermissionsChanged?.()
      setTimeout(() => setFeedback(null), 4000)
    } catch (err: unknown) {
      alert(err instanceof Error ? err.message : 'Không thể thêm quyền mới')
    } finally {
      setCreatingPerm(false)
    }
  }

  const isCustomPermission = (id: string) => {
    const builtInActionIds = ['action:create', 'action:update', 'action:delete', 'action:approve']
    return id.startsWith('custom:') || (id.startsWith('action:') && !builtInActionIds.includes(id))
  }

  const handleDeleteCustomPerm = async (id: string, name: string) => {
    if (!window.confirm(`Bạn có chắc muốn xóa quyền "${name}" khỏi Ma trận phân quyền?`)) return
    try {
      const res = await deleteCustomPermission(id, actorAccountId)
      setFeedback(res.message)
      await loadData()
      onPermissionsChanged?.()
      setTimeout(() => setFeedback(null), 4000)
    } catch (err: unknown) {
      alert(err instanceof Error ? err.message : 'Không thể xóa quyền')
    }
  }

  const openEditPermModal = (id: string, name: string, isAction: boolean) => {
    setEditingPerm({ id, name, isAction })
    setEditPermName(isAction ? name.replace(/^Quyền\s+/i, '') : name)
    setEditPermIsAction(isAction)
  }

  const handleSaveEditPerm = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!editingPerm) return
    setSavingEditPerm(true)
    try {
      const res = await updateCustomPermission(editingPerm.id, {
        permName: editPermName,
        isAction: editPermIsAction,
        actorAccountId
      })
      setEditingPerm(null)
      setFeedback(res.message)
      await loadData()
      onPermissionsChanged?.()
      setTimeout(() => setFeedback(null), 4000)
    } catch (err: unknown) {
      alert(err instanceof Error ? err.message : 'Không thể cập nhật quyền')
    } finally {
      setSavingEditPerm(false)
    }
  }

  const openCreateResidentAccModal = async () => {
    setIsCreateResidentAccOpen(true)
    try {
      const avail = await getAvailableResidentsForAccount()
      setAvailableResidents(avail)
      if (avail.length > 0) {
        const first = avail[0]
        setSelectedResidentId(first.residentId)
        setResAccUsername(first.phoneNumber || first.email || '')
        setResAccEmail(first.email || '')
      } else {
        setSelectedResidentId('')
      }
    } catch {
      setAvailableResidents([])
    }
  }

  const handleCreateResidentAcc = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!selectedResidentId) return
    setCreatingResAcc(true)
    try {
      const res = await createResidentAccount({
        residentId: selectedResidentId,
        username: resAccUsername,
        email: resAccEmail,
        password: resAccPassword,
        actorAccountId
      })
      setIsCreateResidentAccOpen(false)
      setResAccUsername('')
      setResAccEmail('')
      setResAccPassword('123456')
      setFeedback(res.message)
      await loadData()
      setTimeout(() => setFeedback(null), 4000)
    } catch (err: unknown) {
      alert(err instanceof Error ? err.message : 'Không thể tạo tài khoản cư dân')
    } finally {
      setCreatingResAcc(false)
    }
  }

  const openEditResidentAccModal = (r: ResidentAccountItem) => {
    setEditingResidentAcc(r)
    setEditResUsername(r.username)
    setEditResFullName(r.fullName)
    setEditResPhone(r.phone)
    setEditResEmail(r.email)
    setEditResPassword('')
  }

  const handleSaveResidentAcc = async (e: React.FormEvent) => {
    e.preventDefault()
    if (!editingResidentAcc) return
    setSavingResAcc(true)
    try {
      const res = await updateResidentAccount(editingResidentAcc.id, {
        username: editResUsername,
        email: editResEmail,
        fullName: editResFullName,
        phone: editResPhone,
        newPassword: editResPassword.trim() ? editResPassword.trim() : undefined,
        actorAccountId
      })
      setEditingResidentAcc(null)
      setFeedback(res.message)
      await loadData()
      setTimeout(() => setFeedback(null), 4000)
    } catch (err: unknown) {
      alert(err instanceof Error ? err.message : 'Không thể cập nhật tài khoản cư dân')
    } finally {
      setSavingResAcc(false)
    }
  }

  const getRoleAllowedModuleLabels = (roleCode: string) => {
    if (roleCode === 'SuperAdmin') return ['Toàn quyền (9/9)']
    return permMatrix
      .filter(m => !m.isAction && Boolean((m.roles as Record<string, boolean>)[roleCode]))
      .map(m => MODULE_SHORT_LABELS[m.id] || m.id)
  }

  const filteredStaff = staffList.filter(s =>
    query
      ? s.username.toLowerCase().includes(query.toLowerCase()) ||
        s.email.toLowerCase().includes(query.toLowerCase()) ||
        s.roleName.toLowerCase().includes(query.toLowerCase())
      : true
  )

  const externalResidentSearch = normalizeSearchText(query || '').trim()
  const localResidentSearch = normalizeSearchText(residentAccountSearch).trim()
  const filteredResidents = residentList.filter(r => {
    const searchableValues = [r.id, r.residentId, r.username, r.fullName, r.email, r.phone, r.apartmentCode]
      .map(value => normalizeSearchText(value || ''))
    const matchesSearch = (!externalResidentSearch || searchableValues.some(value => value.includes(externalResidentSearch))) &&
      (!localResidentSearch || searchableValues.some(value => value.includes(localResidentSearch)))
    const matchesStatus = residentAccountStatusFilter === 'all' ||
      (residentAccountStatusFilter === 'active' ? r.isActive : !r.isActive)
    const unlinkedApartment = !r.apartmentCode || ['—', '-', ''].includes(r.apartmentCode.trim())
    const matchesApartment = residentAccountApartmentFilter === 'all' ||
      (residentAccountApartmentFilter === 'unlinked' ? unlinkedApartment : !unlinkedApartment)
    return matchesSearch && matchesStatus && matchesApartment
  })

  const filteredAudit = auditList.filter(a =>
    query
      ? a.username.toLowerCase().includes(query.toLowerCase()) ||
        a.tableName.toLowerCase().includes(query.toLowerCase()) ||
        a.actionType.toLowerCase().includes(query.toLowerCase())
      : true
  )

  return (
    <div className="roles-container">
      {feedback && (
        <div style={{ background: '#dcfce7', border: '1px solid #86efac', padding: '10px 16px', borderRadius: '8px', color: '#166534', fontSize: '14px', fontWeight: 600 }}>
          {feedback}
        </div>
      )}

      {/* KPI Cards */}
      <section className="stats-row">
        <article className="stat-card">
          <div className="stat-icon-wrapper" style={{ background: '#eff6ff', color: '#2563eb' }}>
            <Icon name="groups" />
          </div>
          <div>
            <div className="stat-value">{staffList.length}</div>
            <div className="stat-label">Tài khoản nhân sự BQL</div>
          </div>
        </article>
        <article className="stat-card">
          <div className="stat-icon-wrapper" style={{ background: '#f0fdf4', color: '#16a34a' }}>
            <Icon name="verified_user" />
          </div>
          <div>
            <div className="stat-value">{rolesList.length}</div>
            <div className="stat-label">Vai trò vận hành (RBAC)</div>
          </div>
        </article>
        <article className="stat-card">
          <div className="stat-icon-wrapper" style={{ background: '#fef3c7', color: '#d97706' }}>
            <Icon name="history" />
          </div>
          <div>
            <div className="stat-value">{auditList.length}</div>
            <div className="stat-label">Bản ghi vết Audit Trail</div>
          </div>
        </article>
        <article className="stat-card">
          <div className="stat-icon-wrapper" style={{ background: '#f8fafc', color: '#64748b' }}>
            <Icon name="tune" />
          </div>
          <div>
            <div className="stat-value">9 / 9</div>
            <div className="stat-label">Phân hệ động kích hoạt</div>
          </div>
        </article>
      </section>

      {/* Tab bar */}
      <div className="roles-tabs">
        <button
          className={`role-tab-btn ${activeTab === 'accounts' ? 'active' : ''}`}
          onClick={() => setActiveTab('accounts')}
        >
          <Icon name="groups" /> Nhân sự & Tài khoản ({staffList.length})
        </button>
        <button
          className={`role-tab-btn ${activeTab === 'matrix' ? 'active' : ''}`}
          onClick={() => setActiveTab('matrix')}
        >
          <Icon name="shield_person" /> Ma trận Phân quyền Động (Dynamic RBAC)
        </button>
        <button
          className={`role-tab-btn ${activeTab === 'audit' ? 'active' : ''}`}
          onClick={() => setActiveTab('audit')}
        >
          <Icon name="history" /> Nhật ký Kiểm toán Hệ thống (Audit Trail)
        </button>
      </div>

      {loading ? (
        <div style={{ textAlign: 'center', padding: '40px', color: '#64748b' }}>Đang tải cấu hình phân quyền...</div>
      ) : activeTab === 'accounts' ? (
        <div className="panel-card">
          <div style={{ padding: '14px 18px', borderBottom: '1px solid #f1f5f9', display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '12px' }}>
            <div>
              <h3 style={{ margin: 0, fontSize: '15px', color: '#0f172a' }}>
                {accountSubTab === 'staff' ? 'Danh sách tài khoản BQL & Nhân viên vận hành' : 'Danh sách tài khoản Cư dân (Mobile App)'}
              </h3>
              <span style={{ fontSize: '12px', color: '#64748b' }}>
                {accountSubTab === 'staff'
                  ? 'Mã băm mật khẩu Bcrypt · Token JWT · Nhấn trực tiếp vào + Tạo / ✎ Sửa / ✕ Xóa / ✓ Duyệt để bật/tắt quyền theo vai trò'
                  : 'Tài khoản đăng nhập Mobile App của cư dân · BQL có thể khóa hoặc mở khóa quyền truy cập'}
              </span>
            </div>
            <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
              <div style={{ display: 'inline-flex', background: '#f1f5f9', padding: '3px', borderRadius: '8px', gap: '4px' }}>
                <button
                  type="button"
                  onClick={() => setAccountSubTab('staff')}
                  style={{
                    padding: '6px 12px',
                    borderRadius: '6px',
                    border: 'none',
                    background: accountSubTab === 'staff' ? '#ffffff' : 'transparent',
                    color: accountSubTab === 'staff' ? '#1d4ed8' : '#475569',
                    fontSize: '12px',
                    fontWeight: 700,
                    cursor: 'pointer',
                    boxShadow: accountSubTab === 'staff' ? '0 1px 2px rgba(15,23,42,0.08)' : 'none'
                  }}
                >
                  Nhân sự BQL ({staffList.length})
                </button>
                <button
                  type="button"
                  onClick={() => setAccountSubTab('residents')}
                  style={{
                    padding: '6px 12px',
                    borderRadius: '6px',
                    border: 'none',
                    background: accountSubTab === 'residents' ? '#ffffff' : 'transparent',
                    color: accountSubTab === 'residents' ? '#1d4ed8' : '#475569',
                    fontSize: '12px',
                    fontWeight: 700,
                    cursor: 'pointer',
                    boxShadow: accountSubTab === 'residents' ? '0 1px 2px rgba(15,23,42,0.08)' : 'none'
                  }}
                >
                  Cư dân Mobile ({residentList.length})
                </button>
              </div>
              {accountSubTab === 'staff' ? (
                <button
                  onClick={() => setIsCreateOpen(true)}
                  style={{
                    padding: '7px 14px',
                    borderRadius: '8px',
                    border: 'none',
                    background: '#2563eb',
                    color: '#fff',
                    fontSize: '12px',
                    fontWeight: 600,
                    cursor: 'pointer',
                    display: 'flex',
                    alignItems: 'center',
                    gap: '6px'
                  }}
                >
                  <Icon name="person_add" /> Thêm nhân viên BQL
                </button>
              ) : (
                <button
                  onClick={openCreateResidentAccModal}
                  style={{
                    padding: '7px 14px',
                    borderRadius: '8px',
                    border: 'none',
                    background: '#2563eb',
                    color: '#fff',
                    fontSize: '12px',
                    fontWeight: 600,
                    cursor: 'pointer',
                    display: 'flex',
                    alignItems: 'center',
                    gap: '6px'
                  }}
                >
                  <Icon name="person_add" /> Thêm tài khoản cư dân
                </button>
              )}
            </div>
          </div>

          {accountSubTab === 'residents' && (
            <div style={{ display: 'flex', gap: '10px', flexWrap: 'wrap', padding: '12px 18px', background: '#fbfdff', borderBottom: '1px solid #e2e8f0' }}>
              <input
                type="search"
                value={residentAccountSearch}
                onChange={e => setResidentAccountSearch(e.target.value)}
                placeholder="Tìm theo tên, tên đăng nhập, SĐT, email, căn hộ..."
                aria-label="Tìm tài khoản cư dân"
                style={{ flex: '1 1 280px', minWidth: '220px', padding: '8px 10px', border: '1px solid #cbd5e1', borderRadius: '8px', fontSize: '12px' }}
              />
              <select value={residentAccountStatusFilter} onChange={e => setResidentAccountStatusFilter(e.target.value as typeof residentAccountStatusFilter)} aria-label="Lọc trạng thái tài khoản" style={{ padding: '8px 10px', border: '1px solid #cbd5e1', borderRadius: '8px', fontSize: '12px' }}>
                <option value="all">Tất cả trạng thái</option>
                <option value="active">Đang hoạt động</option>
                <option value="locked">Đã khóa</option>
              </select>
              <select value={residentAccountApartmentFilter} onChange={e => setResidentAccountApartmentFilter(e.target.value as typeof residentAccountApartmentFilter)} aria-label="Lọc theo căn hộ" style={{ padding: '8px 10px', border: '1px solid #cbd5e1', borderRadius: '8px', fontSize: '12px' }}>
                <option value="all">Tất cả căn hộ</option>
                <option value="linked">Đã gắn căn hộ</option>
                <option value="unlinked">Chưa gắn căn hộ</option>
              </select>
              <span style={{ alignSelf: 'center', color: '#64748b', fontSize: '12px' }}>{filteredResidents.length}/{residentList.length} tài khoản</span>
            </div>
          )}

          {accountSubTab === 'staff' ? (
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '13px' }}>
            <thead>
              <tr style={{ background: '#f8fafc', borderBottom: '1px solid #e2e8f0', textAlign: 'left', color: '#475569' }}>
                <th style={{ padding: '10px 14px' }}>Mã TK</th>
                <th style={{ padding: '10px 14px' }}>Tên đăng nhập</th>
                <th style={{ padding: '10px 14px' }}>Email làm việc</th>
                <th style={{ padding: '10px 14px' }}>Vai trò RBAC</th>
                <th style={{ padding: '10px 14px' }}>Tòa phụ trách</th>
                <th style={{ padding: '10px 14px' }}>Quyền truy cập hiện tại</th>
                <th style={{ padding: '10px 14px' }}>Trạng thái</th>
                <th style={{ padding: '10px 14px', textAlign: 'right' }}>Thao tác</th>
              </tr>
            </thead>
            <tbody>
              {filteredStaff.map(s => {
                const allowedLabels = getRoleAllowedModuleLabels(s.roleCode)
                const actionModules = permMatrix.filter(m => m.isAction)
                const isSuperAdmin = s.roleCode === 'SuperAdmin'
                return (
                <tr key={s.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                  <td style={{ padding: '10px 14px', fontWeight: 600, color: '#1e293b' }}>{s.id}</td>
                  <td style={{ padding: '10px 14px', fontWeight: 600, color: '#2563eb' }}>{s.username}</td>
                  <td style={{ padding: '10px 14px', color: '#475569' }}>{s.email}</td>
                  <td style={{ padding: '10px 14px' }}>
                    <span className={`badge-role ${s.roleCode.toLowerCase()}`}>
                      {s.roleName}
                    </span>
                  </td>
                  <td style={{ padding: '10px 14px' }}>
                    {isSuperAdmin ? (
                      <span style={{ fontSize: '12px', fontWeight: 700, color: '#0f172a' }}>Toàn bộ 8 tòa</span>
                    ) : (
                      <select
                        value={s.managedBuildingId || 'All'}
                        onChange={async (e) => {
                          const val = e.target.value === 'All' ? null : e.target.value
                          try {
                            await updateStaffBuilding(s.id, val)
                            setStaffList(prev => prev.map(x => x.id === s.id ? { ...x, managedBuildingId: val } : x))
                            setFeedback(`Đã phân công tòa nhà phụ trách cho "${s.username}"!`)
                            setTimeout(() => setFeedback(null), 3500)
                          } catch {
                            alert('Không thể cập nhật tòa nhà phụ trách')
                          }
                        }}
                        style={{ padding: '4px 8px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '12px', background: '#fff' }}
                      >
                        <option value="All">Tất cả tòa nhà</option>
                        {buildingsList.map(b => (
                          <option key={b.id} value={b.id}>{b.name}</option>
                        ))}
                      </select>
                    )}
                  </td>
                  <td style={{ padding: '10px 14px', maxWidth: '310px' }}>
                    <div style={{ display: 'flex', flexWrap: 'wrap', gap: '4px', marginBottom: '4px' }}>
                      {allowedLabels.length === 0 ? (
                        <span className="perm-pill none">Chưa cấp phân hệ</span>
                      ) : (
                        allowedLabels.map(lbl => (
                          <span key={lbl} className={`perm-pill ${isSuperAdmin ? 'all' : ''}`}>
                            {lbl}
                          </span>
                        ))
                      )}
                    </div>
                    {actionModules.length > 0 && (
                      <div style={{ display: 'flex', flexWrap: 'wrap', gap: '4px' }}>
                        {actionModules.map(actMod => {
                          const enabled = isSuperAdmin || Boolean((actMod.roles as Record<string, boolean>)[s.roleCode])
                          const label = ACTION_SHORT_LABELS[actMod.id] || actMod.name.replace(/^Quyền\s+/i, '')
                          return (
                            <button
                              key={actMod.id}
                              type="button"
                              disabled={isSuperAdmin}
                              onClick={() => handleToggleMatrixPerm(actMod.id, s.roleCode)}
                              title={
                                isSuperAdmin
                                  ? 'SuperAdmin luôn có toàn quyền'
                                  : `Nhấn để ${enabled ? 'tắt' : 'bật'} quyền "${label}" cho vai trò ${s.roleName}`
                              }
                              style={{
                                padding: '2px 7px',
                                borderRadius: '5px',
                                background: enabled ? '#f0fdf4' : '#f8fafc',
                                color: enabled ? '#15803d' : '#94a3b8',
                                border: `1px solid ${enabled ? '#bbf7d0' : '#e2e8f0'}`,
                                fontSize: '10px',
                                fontWeight: 700,
                                cursor: isSuperAdmin ? 'default' : 'pointer',
                                opacity: enabled ? 1 : 0.75
                              }}
                            >
                              {label}
                            </button>
                          )
                        })}
                      </div>
                    )}
                  </td>
                  <td style={{ padding: '10px 14px' }}>
                    <span style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '4px',
                      padding: '2px 8px',
                      borderRadius: '12px',
                      fontSize: '12px',
                      fontWeight: 600,
                      background: s.isActive ? '#dcfce7' : '#fee2e2',
                      color: s.isActive ? '#15803d' : '#991b1b'
                    }}>
                      {s.isActive ? '● Đang hoạt động' : '✕ Đã khóa'}
                    </span>
                  </td>
                  <td style={{ padding: '10px 14px', textAlign: 'right' }}>
                    <button
                      onClick={() => handleToggleStatus(s.id, s.isActive)}
                      style={{
                        padding: '4px 10px',
                        borderRadius: '6px',
                        fontSize: '12px',
                        fontWeight: 600,
                        cursor: 'pointer',
                        border: '1px solid #cbd5e1',
                        background: s.isActive ? '#fff1f2' : '#f0fdf4',
                        color: s.isActive ? '#e11d48' : '#16a34a'
                      }}
                    >
                      {s.isActive ? 'Khóa tài khoản' : 'Mở khóa'}
                    </button>
                  </td>
                </tr>
                )
              })}
            </tbody>
          </table>
          ) : (
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '13px' }}>
            <thead>
              <tr style={{ background: '#f8fafc', borderBottom: '1px solid #e2e8f0', textAlign: 'left', color: '#475569' }}>
                <th style={{ padding: '10px 14px' }}>Mã TK</th>
                <th style={{ padding: '10px 14px' }}>Tên đăng nhập</th>
                <th style={{ padding: '10px 14px' }}>Họ tên cư dân</th>
                <th style={{ padding: '10px 14px' }}>Căn hộ</th>
                <th style={{ padding: '10px 14px' }}>SĐT / Email</th>
                <th style={{ padding: '10px 14px' }}>Vai trò</th>
                <th style={{ padding: '10px 14px' }}>Trạng thái</th>
                <th style={{ padding: '10px 14px', textAlign: 'right' }}>Thao tác</th>
              </tr>
            </thead>
            <tbody>
              {filteredResidents.length === 0 ? (
                <tr>
                  <td colSpan={8} style={{ padding: '28px', textAlign: 'center', color: '#64748b' }}>
                    Chưa có tài khoản cư dân nào phù hợp.
                  </td>
                </tr>
              ) : filteredResidents.map(r => (
                <tr key={r.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                  <td style={{ padding: '10px 14px', fontWeight: 600, color: '#1e293b' }}>{r.id}</td>
                  <td style={{ padding: '10px 14px', fontWeight: 600, color: '#2563eb' }}>{r.username}</td>
                  <td style={{ padding: '10px 14px', fontWeight: 600, color: '#0f172a' }}>{r.fullName}</td>
                  <td style={{ padding: '10px 14px' }}>
                    <span style={{ padding: '2px 8px', borderRadius: '6px', background: '#eff6ff', color: '#1d4ed8', fontWeight: 700, fontSize: '12px' }}>
                      {r.apartmentCode}
                    </span>
                  </td>
                  <td style={{ padding: '10px 14px', color: '#475569' }}>
                    <div>{r.phone || '—'}</div>
                    <div style={{ fontSize: '11px', color: '#94a3b8' }}>{r.email || '—'}</div>
                  </td>
                  <td style={{ padding: '10px 14px' }}>
                    <span className="perm-pill">{r.residentType}</span>
                  </td>
                  <td style={{ padding: '10px 14px' }}>
                    <span style={{
                      display: 'inline-flex',
                      alignItems: 'center',
                      gap: '4px',
                      padding: '2px 8px',
                      borderRadius: '12px',
                      fontSize: '12px',
                      fontWeight: 600,
                      background: r.isActive ? '#dcfce7' : '#fee2e2',
                      color: r.isActive ? '#15803d' : '#991b1b'
                    }}>
                      {r.isActive ? '● Đang hoạt động' : '✕ Đã khóa'}
                    </span>
                  </td>
                  <td style={{ padding: '10px 14px', textAlign: 'right', whiteSpace: 'nowrap' }}>
                    <div style={{ display: 'inline-flex', gap: '6px' }}>
                      <button
                        onClick={() => openEditResidentAccModal(r)}
                        style={{
                          padding: '4px 10px',
                          borderRadius: '6px',
                          fontSize: '12px',
                          fontWeight: 600,
                          cursor: 'pointer',
                          border: '1px solid #cbd5e1',
                          background: '#f8fafc',
                          color: '#1e293b'
                        }}
                      >
                        Chỉnh sửa
                      </button>
                      <button
                        onClick={() => handleToggleStatus(r.id, r.isActive)}
                        style={{
                          padding: '4px 10px',
                          borderRadius: '6px',
                          fontSize: '12px',
                          fontWeight: 600,
                          cursor: 'pointer',
                          border: '1px solid #cbd5e1',
                          background: r.isActive ? '#fff1f2' : '#f0fdf4',
                          color: r.isActive ? '#e11d48' : '#16a34a'
                        }}
                      >
                        {r.isActive ? 'Khóa tài khoản' : 'Mở khóa'}
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          )}
        </div>
      ) : activeTab === 'matrix' ? (
        <div className="panel-card" style={{ overflowX: 'auto' }}>
          <div style={{ padding: '14px 18px', borderBottom: '1px solid #f1f5f9', background: '#f8fafc', display: 'flex', justifyContent: 'space-between', alignItems: 'center', gap: '12px' }}>
            <div>
              <h3 style={{ margin: 0, fontSize: '15px', color: '#0f172a' }}>Ma trận Phân quyền 2 chiều (Role-Permission Matrix Grid)</h3>
              <p style={{ margin: '4px 0 0', fontSize: '12px', color: '#64748b' }}>
                SuperAdmin có thể bật/tắt trực tiếp quyền truy cập từng phân hệ & quyền thao tác (Thêm, Sửa, Xóa, Duyệt) hoặc thêm vai trò mới.
              </p>
            </div>
            <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
              <button
                onClick={() => setIsCreatePermOpen(true)}
                style={{
                  padding: '7px 14px',
                  borderRadius: '8px',
                  border: '1px solid #d97706',
                  background: '#fffbeb',
                  color: '#b45309',
                  fontSize: '12px',
                  fontWeight: 600,
                  cursor: 'pointer',
                  display: 'flex',
                  alignItems: 'center',
                  gap: '6px',
                  whiteSpace: 'nowrap'
                }}
              >
                <Icon name="tune" /> Thêm quyền thao tác
              </button>
              <button
                onClick={() => setIsCreateRoleOpen(true)}
                style={{
                  padding: '7px 14px',
                  borderRadius: '8px',
                  border: 'none',
                  background: '#2563eb',
                  color: '#fff',
                  fontSize: '12px',
                  fontWeight: 600,
                  cursor: 'pointer',
                  display: 'flex',
                  alignItems: 'center',
                  gap: '6px',
                  whiteSpace: 'nowrap'
                }}
              >
                <Icon name="add_circle" /> Thêm vai trò mới
              </button>
            </div>
          </div>
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '13px' }}>
            <thead>
              <tr style={{ background: '#f1f5f9', borderBottom: '1px solid #cbd5e1', textAlign: 'center', color: '#334155' }}>
                <th style={{ padding: '12px 16px', textAlign: 'left', minWidth: '220px' }}>Phân hệ / Quyền thao tác</th>
                {rolesList.map(r => (
                  <th key={r.roleCode} style={{ padding: '12px 10px', minWidth: '90px' }} title={r.description}>
                    {r.roleName}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {permMatrix.map((m, idx) => (
                <tr
                  key={m.id}
                  style={{
                    borderBottom: idx === 8 ? '2px solid #cbd5e1' : '1px solid #f1f5f9',
                    textAlign: 'center',
                    background: m.isAction ? '#fafaf9' : '#ffffff'
                  }}
                >
                  <td style={{ padding: '12px 16px', textAlign: 'left', fontWeight: 600, color: m.isAction ? '#b45309' : '#1e293b' }}>
                    <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: '8px' }}>
                      <span>{m.name}</span>
                      {isCustomPermission(m.id) && (
                        <div style={{ display: 'inline-flex', gap: '4px', flexShrink: 0 }}>
                          <button
                            type="button"
                            onClick={() => openEditPermModal(m.id, m.name, Boolean(m.isAction))}
                            title={`Sửa quyền "${m.name}"`}
                            style={{
                              padding: '2px 7px',
                              borderRadius: '6px',
                              border: '1px solid #cbd5e1',
                              background: '#f8fafc',
                              color: '#1e293b',
                              fontSize: '11px',
                              fontWeight: 700,
                              cursor: 'pointer',
                              whiteSpace: 'nowrap'
                            }}
                          >
                            Sửa
                          </button>
                          <button
                            type="button"
                            onClick={() => handleDeleteCustomPerm(m.id, m.name)}
                            title={`Xóa quyền "${m.name}"`}
                            style={{
                              padding: '2px 7px',
                              borderRadius: '6px',
                              border: '1px solid #fecaca',
                              background: '#fff1f2',
                              color: '#dc2626',
                              fontSize: '11px',
                              fontWeight: 700,
                              cursor: 'pointer',
                              whiteSpace: 'nowrap'
                            }}
                          >
                            Xóa
                          </button>
                        </div>
                      )}
                    </div>
                  </td>
                  {rolesList.map(r => {
                    const checked = Boolean((m.roles as Record<string, boolean>)[r.roleCode])
                    return (
                      <td key={r.roleCode} style={{ padding: '10px' }}>
                        <label className="switch">
                          <input
                            type="checkbox"
                            checked={checked}
                            disabled={r.roleCode === 'SuperAdmin'}
                            onChange={() => handleToggleMatrixPerm(m.id, r.roleCode)}
                          />
                          <span className="slider" />
                        </label>
                      </td>
                    )
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <div className="panel-card">
          <div style={{ padding: '14px 18px', borderBottom: '1px solid #f1f5f9' }}>
            <h3 style={{ margin: 0, fontSize: '15px', color: '#0f172a' }}>Nhật ký Vết Kiểm toán Hệ thống (Audit Trail Viewer)</h3>
            <p style={{ margin: '4px 0 0', fontSize: '12px', color: '#64748b' }}>
              Tự động ghi vết toàn bộ hành vi tác động dữ liệu nhạy cảm (biểu giá, duyệt phạt nợ, sửa cư dân) kèm địa chỉ IP và giá trị JSON trước/sau khi sửa.
            </p>
          </div>
          <table style={{ width: '100%', borderCollapse: 'collapse', fontSize: '12px' }}>
            <thead>
              <tr style={{ background: '#f8fafc', borderBottom: '1px solid #e2e8f0', textAlign: 'left', color: '#475569' }}>
                <th style={{ padding: '10px 14px' }}>Thời gian</th>
                <th style={{ padding: '10px 14px' }}>Tài khoản</th>
                <th style={{ padding: '10px 14px' }}>Hành vi</th>
                <th style={{ padding: '10px 14px' }}>Bảng tác động</th>
                <th style={{ padding: '10px 14px' }}>Mã bản ghi</th>
                <th style={{ padding: '10px 14px' }}>Địa chỉ IP</th>
                <th style={{ padding: '10px 14px' }}>Chi tiết thay đổi</th>
              </tr>
            </thead>
            <tbody>
              {filteredAudit.map(a => (
                <tr key={a.id} style={{ borderBottom: '1px solid #f1f5f9' }}>
                  <td style={{ padding: '10px 14px', whiteSpace: 'nowrap' }}>
                    {new Date(a.timestamp).toLocaleString('vi-VN')}
                  </td>
                  <td style={{ padding: '10px 14px', fontWeight: 600, color: '#2563eb' }}>
                    {a.username}
                  </td>
                  <td style={{ padding: '10px 14px' }}>
                    <span style={{
                      padding: '2px 6px',
                      borderRadius: '4px',
                      fontWeight: 700,
                      fontSize: '11px',
                      background: a.actionType === 'DELETE' ? '#fee2e2' : a.actionType === 'UPDATE' ? '#fef3c7' : '#dcfce7',
                      color: a.actionType === 'DELETE' ? '#dc2626' : a.actionType === 'UPDATE' ? '#b45309' : '#15803d'
                    }}>
                      {a.actionType}
                    </span>
                  </td>
                  <td style={{ padding: '10px 14px', fontWeight: 600, color: '#475569' }}>
                    {a.tableName}
                  </td>
                  <td style={{ padding: '10px 14px', fontFamily: 'monospace' }}>
                    {a.recordId}
                  </td>
                  <td style={{ padding: '10px 14px', color: '#64748b' }}>
                    {a.ipAddress}
                  </td>
                  <td style={{ padding: '10px 14px' }}>
                    <button
                      onClick={() => setSelectedAuditLog(a)}
                      style={{
                        padding: '3px 8px',
                        borderRadius: '4px',
                        border: '1px solid #cbd5e1',
                        background: '#f8fafc',
                        cursor: 'pointer',
                        fontSize: '11px',
                        fontWeight: 600
                      }}
                    >
                      Xem JSON Old/New
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {/* Modal Tạo tài khoản nhân sự BQL */}
      {isCreateOpen && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.5)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 100 }}>
          <div style={{ background: '#fff', borderRadius: '12px', padding: '24px', width: '440px', maxWidth: '90%', boxShadow: '0 10px 25px rgba(0,0,0,0.2)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <h3 style={{ margin: 0, fontSize: '17px', color: '#0f172a' }}>Tạo tài khoản nhân viên BQL mới</h3>
              <button onClick={() => setIsCreateOpen(false)} style={{ border: 'none', background: 'transparent', cursor: 'pointer' }}>
                <Icon name="close" />
              </button>
            </div>
            <form onSubmit={handleCreateStaff}>
              <div style={{ marginBottom: '12px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '4px', color: '#334155' }}>Tên đăng nhập:</label>
                <input
                  type="text"
                  required
                  placeholder="Ví dụ: ketoan.minh"
                  value={newUsername}
                  onChange={e => setNewUsername(e.target.value)}
                  style={{ width: '100%', padding: '8px 12px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div style={{ marginBottom: '12px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '4px', color: '#334155' }}>Email công việc:</label>
                <input
                  type="email"
                  required
                  placeholder="Ví dụ: minh.ketoan@smartbuilding.vn"
                  value={newEmail}
                  onChange={e => setNewEmail(e.target.value)}
                  style={{ width: '100%', padding: '8px 12px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div style={{ marginBottom: '12px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '4px', color: '#334155' }}>Mật khẩu khởi tạo:</label>
                <input
                  type="password"
                  required
                  value={newPassword}
                  onChange={e => setNewPassword(e.target.value)}
                  style={{ width: '100%', padding: '8px 12px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div style={{ marginBottom: '18px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '4px', color: '#334155' }}>Vai trò phân quyền (RBAC):</label>
                <select
                  value={newRoleCode}
                  onChange={e => setNewRoleCode(e.target.value)}
                  style={{ width: '100%', padding: '8px 12px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box', background: '#fff' }}
                >
                  {rolesList
                    .filter(r => r.roleCode !== 'SuperAdmin')
                    .map(r => (
                      <option key={r.roleCode} value={r.roleCode}>
                        {r.roleName} ({r.roleCode})
                      </option>
                    ))}
                </select>
              </div>
              <div style={{ display: 'flex', gap: '10px', justifyContent: 'flex-end' }}>
                <button
                  type="button"
                  onClick={() => setIsCreateOpen(false)}
                  style={{ padding: '8px 16px', borderRadius: '6px', border: '1px solid #cbd5e1', background: '#f8fafc', cursor: 'pointer', fontSize: '13px' }}
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  disabled={creating}
                  style={{ padding: '8px 16px', borderRadius: '6px', border: 'none', background: '#2563eb', color: '#fff', fontWeight: 600, cursor: 'pointer', fontSize: '13px' }}
                >
                  {creating ? 'Đang lưu...' : 'Tạo tài khoản'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Thêm vai trò mới */}
      {isCreateRoleOpen && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.5)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 100 }}>
          <div style={{ background: '#fff', borderRadius: '12px', padding: '24px', width: '440px', maxWidth: '90%', boxShadow: '0 10px 25px rgba(0,0,0,0.2)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <h3 style={{ margin: 0, fontSize: '17px', color: '#0f172a' }}>Thêm Vai trò / Nhóm quyền mới</h3>
              <button onClick={() => setIsCreateRoleOpen(false)} style={{ border: 'none', background: 'transparent', cursor: 'pointer' }}>
                <Icon name="close" />
              </button>
            </div>
            <form onSubmit={handleCreateRole}>
              <div style={{ marginBottom: '12px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '4px', color: '#334155' }}>Tên vai trò / quyền:</label>
                <input
                  type="text"
                  required
                  placeholder="Ví dụ: Thu tiền hoặc Nhân viên Thu ngân"
                  value={roleNameInput}
                  onChange={e => setRoleNameInput(e.target.value)}
                  style={{ width: '100%', padding: '8px 12px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div style={{ marginBottom: '12px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '4px', color: '#334155' }}>Mô tả nhiệm vụ:</label>
                <input
                  type="text"
                  placeholder="Ví dụ: Hỗ trợ thu tiền mặt và đối soát hóa đơn"
                  value={roleDescInput}
                  onChange={e => setRoleDescInput(e.target.value)}
                  style={{ width: '100%', padding: '8px 12px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div style={{ marginBottom: '12px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '6px', color: '#334155' }}>
                  Quyền thao tác & Phân hệ được phép:
                </label>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: '6px', padding: '8px 10px', border: '1px solid #e2e8f0', borderRadius: '8px', background: '#fffbeb', marginBottom: '8px' }}>
                  {permMatrix.filter(m => m.isAction).map(act => (
                    <label key={act.id} style={{ display: 'flex', alignItems: 'center', gap: '5px', fontSize: '12px', fontWeight: 600, color: '#92400e', cursor: 'pointer' }}>
                      <input
                        type="checkbox"
                        checked={selectedInitialPerms.includes(act.id)}
                        onChange={() => handleToggleInitialPerm(act.id)}
                      />
                      {ACTION_SHORT_LABELS[act.id] || act.name}
                    </label>
                  ))}
                </div>
                <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '5px', padding: '8px 10px', border: '1px solid #e2e8f0', borderRadius: '8px', background: '#f8fafc' }}>
                  {permMatrix.filter(m => !m.isAction).map(mod => (
                    <label key={mod.id} style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '12px', color: '#1e293b', cursor: 'pointer' }}>
                      <input
                        type="checkbox"
                        checked={selectedInitialPerms.includes(mod.id)}
                        onChange={() => handleToggleInitialPerm(mod.id)}
                      />
                      {MODULE_SHORT_LABELS[mod.id] || mod.name}
                    </label>
                  ))}
                </div>
              </div>
              <div style={{ marginBottom: '18px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '6px', color: '#334155' }}>
                  Áp dụng / Bấm chọn cho nhân viên (tùy chọn):
                </label>
                <div style={{ maxHeight: '150px', overflowY: 'auto', border: '1px solid #e2e8f0', borderRadius: '8px', padding: '8px 10px', background: '#f8fafc', display: 'flex', flexDirection: 'column', gap: '6px' }}>
                  {staffList.filter(s => s.roleCode !== 'SuperAdmin').map(s => (
                    <label key={s.id} style={{ display: 'flex', alignItems: 'center', gap: '8px', fontSize: '13px', color: '#1e293b', cursor: 'pointer' }}>
                      <input
                        type="checkbox"
                        checked={selectedStaffForRole.includes(s.id)}
                        onChange={() => handleToggleStaffForRole(s.id)}
                      />
                      <span style={{ fontWeight: 600, color: '#2563eb' }}>{s.username}</span>
                      <span style={{ fontSize: '11px', color: '#64748b' }}>({s.roleName})</span>
                    </label>
                  ))}
                </div>
              </div>
              <div style={{ display: 'flex', gap: '10px', justifyContent: 'flex-end' }}>
                <button
                  type="button"
                  onClick={() => setIsCreateRoleOpen(false)}
                  style={{ padding: '8px 16px', borderRadius: '6px', border: '1px solid #cbd5e1', background: '#f8fafc', cursor: 'pointer', fontSize: '13px' }}
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  disabled={creatingRole}
                  style={{ padding: '8px 16px', borderRadius: '6px', border: 'none', background: '#2563eb', color: '#fff', fontWeight: 600, cursor: 'pointer', fontSize: '13px' }}
                >
                  {creatingRole ? 'Đang tạo...' : 'Thêm vào Ma trận'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Thêm quyền thao tác mới */}
      {isCreatePermOpen && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.5)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 100 }}>
          <div style={{ background: '#fff', borderRadius: '12px', padding: '24px', width: '420px', maxWidth: '90%', boxShadow: '0 10px 25px rgba(0,0,0,0.2)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <h3 style={{ margin: 0, fontSize: '17px', color: '#0f172a' }}>Thêm Quyền thao tác mới</h3>
              <button onClick={() => setIsCreatePermOpen(false)} style={{ border: 'none', background: 'transparent', cursor: 'pointer' }}>
                <Icon name="close" />
              </button>
            </div>
            <form onSubmit={handleCreatePerm}>
              <div style={{ marginBottom: '12px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '4px', color: '#334155' }}>Tên quyền thao tác:</label>
                <input
                  type="text"
                  required
                  placeholder="Ví dụ: Xuất báo cáo Excel hoặc Miễn giảm phạt nợ"
                  value={permNameInput}
                  onChange={e => setPermNameInput(e.target.value)}
                  style={{ width: '100%', padding: '8px 12px', borderRadius: '6px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div style={{ marginBottom: '18px' }}>
                <label style={{ display: 'block', fontSize: '13px', fontWeight: 600, marginBottom: '6px', color: '#334155' }}>Nhóm hiển thị trên Ma trận:</label>
                <div style={{ display: 'flex', gap: '16px', fontSize: '13px' }}>
                  <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer' }}>
                    <input type="radio" checked={permIsActionInput} onChange={() => setPermIsActionInput(true)} />
                    Quyền thao tác nghiệp vụ
                  </label>
                  <label style={{ display: 'flex', alignItems: 'center', gap: '6px', cursor: 'pointer' }}>
                    <input type="radio" checked={!permIsActionInput} onChange={() => setPermIsActionInput(false)} />
                    Quyền truy cập phân hệ
                  </label>
                </div>
              </div>
              <div style={{ display: 'flex', gap: '10px', justifyContent: 'flex-end' }}>
                <button
                  type="button"
                  onClick={() => setIsCreatePermOpen(false)}
                  style={{ padding: '8px 16px', borderRadius: '6px', border: '1px solid #cbd5e1', background: '#f8fafc', cursor: 'pointer', fontSize: '13px' }}
                >
                  Hủy
                </button>
                <button
                  type="submit"
                  disabled={creatingPerm}
                  style={{ padding: '8px 16px', borderRadius: '6px', border: 'none', background: '#d97706', color: '#fff', fontWeight: 600, cursor: 'pointer', fontSize: '13px' }}
                >
                  {creatingPerm ? 'Đang thêm...' : 'Thêm vào Ma trận'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Sửa quyền tùy chỉnh */}
      {editingPerm && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(15,23,42,0.45)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 110 }}>
          <div style={{ background: '#fff', borderRadius: '14px', padding: '24px', width: '440px', maxWidth: '92%', boxShadow: '0 20px 40px rgba(0,0,0,0.2)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <h3 style={{ margin: 0, fontSize: '17px', color: '#0f172a' }}>Chỉnh sửa Quyền tùy chỉnh</h3>
              <button onClick={() => setEditingPerm(null)} style={{ border: 'none', background: 'transparent', cursor: 'pointer' }}>
                <Icon name="close" />
              </button>
            </div>
            <form onSubmit={handleSaveEditPerm} style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Tên quyền / phân hệ</label>
                <input
                  required
                  value={editPermName}
                  onChange={e => setEditPermName(e.target.value)}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '6px' }}>Loại quyền</label>
                <div style={{ display: 'flex', gap: '8px' }}>
                  <button
                    type="button"
                    onClick={() => setEditPermIsAction(true)}
                    style={{
                      flex: 1,
                      padding: '8px',
                      borderRadius: '8px',
                      border: `1px solid ${editPermIsAction ? '#d97706' : '#cbd5e1'}`,
                      background: editPermIsAction ? '#fef3c7' : '#fff',
                      color: editPermIsAction ? '#b45309' : '#475569',
                      fontSize: '12px',
                      fontWeight: 600,
                      cursor: 'pointer'
                    }}
                  >
                    Quyền thao tác
                  </button>
                  <button
                    type="button"
                    onClick={() => setEditPermIsAction(false)}
                    style={{
                      flex: 1,
                      padding: '8px',
                      borderRadius: '8px',
                      border: `1px solid ${!editPermIsAction ? '#2563eb' : '#cbd5e1'}`,
                      background: !editPermIsAction ? '#eff6ff' : '#fff',
                      color: !editPermIsAction ? '#1d4ed8' : '#475569',
                      fontSize: '12px',
                      fontWeight: 600,
                      cursor: 'pointer'
                    }}
                  >
                    Phân hệ mới
                  </button>
                </div>
              </div>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '8px', marginTop: '8px' }}>
                <button type="button" onClick={() => setEditingPerm(null)} style={{ padding: '8px 14px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', fontSize: '13px', cursor: 'pointer' }}>
                  Hủy
                </button>
                <button type="submit" disabled={savingEditPerm} style={{ padding: '8px 18px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontSize: '13px', fontWeight: 600, cursor: 'pointer' }}>
                  {savingEditPerm ? 'Đang lưu...' : 'Lưu thay đổi'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Thêm tài khoản cư dân Mobile */}
      {isCreateResidentAccOpen && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(15,23,42,0.45)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 110 }}>
          <div style={{ background: '#fff', borderRadius: '14px', padding: '24px', width: '480px', maxWidth: '92%', boxShadow: '0 20px 40px rgba(0,0,0,0.2)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <h3 style={{ margin: 0, fontSize: '17px', color: '#0f172a' }}>Cấp tài khoản Mobile cho Cư dân</h3>
              <button onClick={() => setIsCreateResidentAccOpen(false)} style={{ border: 'none', background: 'transparent', cursor: 'pointer' }}>
                <Icon name="close" />
              </button>
            </div>
            <form onSubmit={handleCreateResidentAcc} style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Chọn cư dân (chưa có tài khoản)</label>
                <select
                  required
                  value={selectedResidentId}
                  onChange={e => {
                    const id = e.target.value
                    setSelectedResidentId(id)
                    const found = availableResidents.find(x => x.residentId === id)
                    if (found) {
                      setResAccUsername(found.phoneNumber || found.email || '')
                      setResAccEmail(found.email || '')
                    }
                  }}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box', background: '#fff' }}
                >
                  {availableResidents.length === 0 ? (
                    <option value="">Tất cả cư dân hiện tại đều đã có tài khoản</option>
                  ) : (
                    availableResidents.map(ar => (
                      <option key={ar.residentId} value={ar.residentId}>
                        {ar.apartmentNumber} - {ar.fullName} ({ar.phoneNumber || 'Chưa có SĐT'})
                      </option>
                    ))
                  )}
                </select>
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Tên đăng nhập (SĐT hoặc Username)</label>
                <input
                  required
                  value={resAccUsername}
                  onChange={e => setResAccUsername(e.target.value)}
                  placeholder="Ví dụ: 0901234567"
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Email</label>
                <input
                  type="email"
                  value={resAccEmail}
                  onChange={e => setResAccEmail(e.target.value)}
                  placeholder="cudan@gmail.com"
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Mật khẩu khởi tạo</label>
                <input
                  required
                  type="text"
                  value={resAccPassword}
                  onChange={e => setResAccPassword(e.target.value)}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '8px', marginTop: '8px' }}>
                <button type="button" onClick={() => setIsCreateResidentAccOpen(false)} style={{ padding: '8px 14px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', fontSize: '13px', cursor: 'pointer' }}>
                  Hủy
                </button>
                <button type="submit" disabled={creatingResAcc || !selectedResidentId} style={{ padding: '8px 18px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontSize: '13px', fontWeight: 600, cursor: 'pointer', opacity: creatingResAcc || !selectedResidentId ? 0.6 : 1 }}>
                  {creatingResAcc ? 'Đang tạo...' : 'Tạo tài khoản'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal Chỉnh sửa tài khoản & thông tin cư dân */}
      {editingResidentAcc && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(15,23,42,0.45)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 110 }}>
          <div style={{ background: '#fff', borderRadius: '14px', padding: '24px', width: '480px', maxWidth: '92%', boxShadow: '0 20px 40px rgba(0,0,0,0.2)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <h3 style={{ margin: 0, fontSize: '17px', color: '#0f172a' }}>Chỉnh sửa Cư dân ({editingResidentAcc.apartmentCode})</h3>
              <button onClick={() => setEditingResidentAcc(null)} style={{ border: 'none', background: 'transparent', cursor: 'pointer' }}>
                <Icon name="close" />
              </button>
            </div>
            <form onSubmit={handleSaveResidentAcc} style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Họ và tên cư dân</label>
                <input
                  required
                  value={editResFullName}
                  onChange={e => setEditResFullName(e.target.value)}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '10px' }}>
                <div>
                  <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Tên đăng nhập</label>
                  <input
                    required
                    value={editResUsername}
                    onChange={e => setEditResUsername(e.target.value)}
                    style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                  />
                </div>
                <div>
                  <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Số điện thoại</label>
                  <input
                    value={editResPhone}
                    onChange={e => setEditResPhone(e.target.value)}
                    style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                  />
                </div>
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Email</label>
                <input
                  type="email"
                  value={editResEmail}
                  onChange={e => setEditResEmail(e.target.value)}
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 600, color: '#475569', marginBottom: '4px' }}>Đặt lại mật khẩu mới (để trống nếu giữ nguyên)</label>
                <input
                  type="text"
                  value={editResPassword}
                  onChange={e => setEditResPassword(e.target.value)}
                  placeholder="Nhập mật khẩu mới nếu muốn đổi..."
                  style={{ width: '100%', padding: '9px 12px', borderRadius: '8px', border: '1px solid #cbd5e1', fontSize: '13px', boxSizing: 'border-box' }}
                />
              </div>
              <div style={{ display: 'flex', justifyContent: 'flex-end', gap: '8px', marginTop: '8px' }}>
                <button type="button" onClick={() => setEditingResidentAcc(null)} style={{ padding: '8px 14px', borderRadius: '8px', border: '1px solid #cbd5e1', background: '#fff', fontSize: '13px', cursor: 'pointer' }}>
                  Hủy
                </button>
                <button type="submit" disabled={savingResAcc} style={{ padding: '8px 18px', borderRadius: '8px', border: 'none', background: '#2563eb', color: '#fff', fontSize: '13px', fontWeight: 600, cursor: 'pointer' }}>
                  {savingResAcc ? 'Đang lưu...' : 'Lưu thay đổi'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      {/* Modal xem OldValues / NewValues */}
      {selectedAuditLog && (
        <div style={{ position: 'fixed', inset: 0, background: 'rgba(0,0,0,0.5)', display: 'flex', alignItems: 'center', justifyContent: 'center', zIndex: 100 }}>
          <div style={{ background: '#fff', borderRadius: '12px', padding: '24px', width: '600px', maxWidth: '90%', boxShadow: '0 10px 25px rgba(0,0,0,0.2)' }}>
            <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '16px' }}>
              <h3 style={{ margin: 0, fontSize: '16px', color: '#0f172a' }}>
                Chi tiết Audit Log #{selectedAuditLog.id} ({selectedAuditLog.actionType} on {selectedAuditLog.tableName})
              </h3>
              <button onClick={() => setSelectedAuditLog(null)} style={{ border: 'none', background: 'transparent', cursor: 'pointer' }}>
                <Icon name="close" />
              </button>
            </div>
            <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: '16px', marginBottom: '16px' }}>
              <div>
                <h4 style={{ fontSize: '13px', margin: '0 0 6px', color: '#dc2626' }}>Giá trị trước sửa (OldValues):</h4>
                <div className="code-preview" style={{ maxHeight: '200px' }}>
                  {selectedAuditLog.oldValues || '(Không có / NULL)'}
                </div>
              </div>
              <div>
                <h4 style={{ fontSize: '13px', margin: '0 0 6px', color: '#16a34a' }}>Giá trị sau sửa (NewValues):</h4>
                <div className="code-preview" style={{ maxHeight: '200px' }}>
                  {selectedAuditLog.newValues || '(Không có / NULL)'}
                </div>
              </div>
            </div>
            <div style={{ textAlign: 'right' }}>
              <button
                onClick={() => setSelectedAuditLog(null)}
                style={{ padding: '8px 18px', borderRadius: '6px', border: 'none', background: '#2563eb', color: '#fff', cursor: 'pointer', fontSize: '13px', fontWeight: 600 }}
              >
                Đóng
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  )
}
