DROP DATABASE IF EXISTS smartbuildingdb;

CREATE DATABASE smartbuildingdb
CHARACTER SET utf8mb4
COLLATE utf8mb4_unicode_ci;

USE smartbuildingdb;

-- 1. PHÂN HỆ CẤU TRÚC TÒA NHÀ

CREATE TABLE Buildings (
    Id VARCHAR(36) PRIMARY KEY,
    BuildingCode VARCHAR(20) NOT NULL UNIQUE,
    Name VARCHAR(100) NOT NULL,
    TotalFloors INT NOT NULL CHECK (TotalFloors > 0),
    TotalBasements INT NOT NULL DEFAULT 0 CHECK (TotalBasements >= 0),
    Address VARCHAR(255) NOT NULL,
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
) ENGINE=InnoDB;

CREATE TABLE Floors (
    Id VARCHAR(36) PRIMARY KEY,
    BuildingId VARCHAR(36) NOT NULL,
    FloorNumber INT NOT NULL,
    TotalApartments INT NOT NULL DEFAULT 0 CHECK (TotalApartments >= 0),
    Description VARCHAR(200) NULL,
    CONSTRAINT FK_Floors_Buildings FOREIGN KEY (BuildingId) REFERENCES Buildings(Id) ON DELETE CASCADE,
    CONSTRAINT UQ_Building_FloorNumber UNIQUE (BuildingId, FloorNumber)
) ENGINE=InnoDB;

CREATE TABLE Apartments (
    Id VARCHAR(36) PRIMARY KEY,
    FloorId VARCHAR(36) NOT NULL,
    ApartmentNumber VARCHAR(20) NOT NULL,
    Area DECIMAL(8, 2) NOT NULL CHECK (Area > 0),
    RoomsCount INT NOT NULL CHECK (RoomsCount >= 0),
    BathroomsCount INT NOT NULL CHECK (BathroomsCount >= 0),
    Status ENUM('Available', 'Occupied', 'UnderMaintenance', 'Reserved') NOT NULL DEFAULT 'Available',
    Version INT UNSIGNED NOT NULL DEFAULT 1,
    CONSTRAINT FK_Apartments_Floors FOREIGN KEY (FloorId) REFERENCES Floors(Id) ON DELETE RESTRICT,
    CONSTRAINT UQ_Floor_ApartmentNumber UNIQUE (FloorId, ApartmentNumber)
) ENGINE=InnoDB;

-- 2. PHÂN HỆ CƯ DÂN & PHƯƠNG TIỆN

CREATE TABLE Residents (
    Id CHAR(36) PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    IdentityCardNumber VARCHAR(20) NOT NULL UNIQUE,
    PhoneNumber VARCHAR(15) NOT NULL UNIQUE,
    Email VARCHAR(100) NULL,
    DateOfBirth DATE NOT NULL,
    Gender ENUM('Nam', 'Nữ', 'Khác') NOT NULL,
    AvatarUrl VARCHAR(500) NULL,
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
) ENGINE=InnoDB;

CREATE TABLE ApartmentHistories (
    Id VARCHAR(36) PRIMARY KEY,
    ApartmentId VARCHAR(36) NOT NULL,
    ResidentId VARCHAR(36) NOT NULL,
    ContractType ENUM('Owner', 'Tenant') NOT NULL,
    StartDate DATE NOT NULL,
    EndDate DATE NULL,
    ContractFileUrl VARCHAR(500) NULL,
    IsCurrent TINYINT(1) NOT NULL DEFAULT 1,
    CONSTRAINT FK_ApartmentHistories_Apartments FOREIGN KEY (ApartmentId) REFERENCES Apartments(Id) ON DELETE CASCADE,
    CONSTRAINT FK_ApartmentHistories_Residents FOREIGN KEY (ResidentId) REFERENCES Residents(Id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE ResidentDocuments (
    Id VARCHAR(36) PRIMARY KEY,
    ResidentId VARCHAR(36) NOT NULL,
    DocumentType ENUM('CCCD_Front', 'CCCD_Back', 'TamTru', 'TamVang', 'GiayKetHon') NOT NULL,
    DocumentNumber VARCHAR(50) NULL,
    IssuedDate DATE NULL,
    IssuedPlace VARCHAR(100) NULL,
    AttachmentUrl VARCHAR(500) NOT NULL,
    VerificationStatus ENUM('Pending', 'Approved', 'Rejected') NOT NULL DEFAULT 'Pending',
    UploadedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_ResidentDocuments_Residents FOREIGN KEY (ResidentId) REFERENCES Residents(Id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE Vehicles (
    Id VARCHAR(50) PRIMARY KEY,
    ResidentId VARCHAR(36) NOT NULL,
    ApartmentId VARCHAR(36) NOT NULL,
    VehicleType ENUM('Motorbike', 'Car', 'ElectricBicycle') NOT NULL,
    LicensePlate VARCHAR(20) NOT NULL UNIQUE,
    RfidCardCode VARCHAR(50) NOT NULL UNIQUE,
    Brand VARCHAR(50) NULL,
    RegistrationPaperUrl VARCHAR(500) NULL,
    VehicleImageUrl VARCHAR(500) NULL,
    IsActive TINYINT(1) NOT NULL DEFAULT 1,
    RegisteredAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_Vehicles_Residents FOREIGN KEY (ResidentId) REFERENCES Residents(Id) ON DELETE RESTRICT,
    CONSTRAINT FK_Vehicles_Apartments FOREIGN KEY (ApartmentId) REFERENCES Apartments(Id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE ParkingSlots (
    Id VARCHAR(36) PRIMARY KEY,
    BuildingId VARCHAR(36) NOT NULL,
    VehicleId VARCHAR(50) NULL UNIQUE,
    SlotCode VARCHAR(30) NOT NULL UNIQUE,
    BasementLevel VARCHAR(10) NOT NULL,
    SlotType ENUM('Car', 'Motorbike') NOT NULL,
    IsOccupied TINYINT(1) NOT NULL DEFAULT 0,
    CONSTRAINT FK_ParkingSlots_Buildings FOREIGN KEY (BuildingId) REFERENCES Buildings(Id) ON DELETE CASCADE,
    CONSTRAINT FK_ParkingSlots_Vehicles FOREIGN KEY (VehicleId) REFERENCES Vehicles(Id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- 3. PHÂN HỆ DỊCH VỤ, TIỆN ÍCH & ĐIỆN NƯỚC

CREATE TABLE ServiceTariffs (
    Id VARCHAR(36) PRIMARY KEY,
    ServiceType ENUM('Electricity', 'Water', 'BuildingManagement', 'ParkingFee') NOT NULL,
    TierName VARCHAR(50) NOT NULL,
    FromUnit DECIMAL(10, 2) NOT NULL CHECK (FromUnit >= 0),
    ToUnit DECIMAL(10, 2) NULL,
    UnitPrice DECIMAL(18, 2) NOT NULL CHECK (UnitPrice >= 0),
    VatRate DECIMAL(5, 2) NOT NULL DEFAULT 0.00 CHECK (VatRate >= 0),
    EffectiveDate DATE NOT NULL,
    CONSTRAINT CHK_Tariff_Units CHECK (ToUnit IS NULL OR ToUnit > FromUnit)
) ENGINE=InnoDB;

CREATE TABLE UtilityMeters (
    Id VARCHAR(36) PRIMARY KEY,
    ApartmentId VARCHAR(36) NOT NULL,
    MeterType ENUM('Electricity', 'Water') NOT NULL,
    MeterSerialNumber VARCHAR(50) NOT NULL UNIQUE,
    InstallationDate DATE NOT NULL,
    IsActive TINYINT(1) NOT NULL DEFAULT 1,
    CONSTRAINT FK_UtilityMeters_Apartments FOREIGN KEY (ApartmentId) REFERENCES Apartments(Id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE UtilityUsages (
    Id VARCHAR(36) PRIMARY KEY,
    MeterId VARCHAR(36) NOT NULL,
    BillingMonth INT NOT NULL CHECK (BillingMonth BETWEEN 1 AND 12),
    BillingYear INT NOT NULL CHECK (BillingYear >= 2000),
    PreviousReading DECIMAL(12, 2) NOT NULL CHECK (PreviousReading >= 0),
    CurrentReading DECIMAL(12, 2) NOT NULL,
    Consumption DECIMAL(12, 2) GENERATED ALWAYS AS (CurrentReading - PreviousReading) STORED,
    CalculatedAmount DECIMAL(18, 2) NOT NULL DEFAULT 0.00 CHECK (CalculatedAmount >= 0),
    ProofImageUrl VARCHAR(500) NULL,
    RecordedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_UtilityUsages_UtilityMeters FOREIGN KEY (MeterId) REFERENCES UtilityMeters(Id) ON DELETE RESTRICT,
    CONSTRAINT UQ_Meter_BillingCycle UNIQUE (MeterId, BillingMonth, BillingYear),
    CONSTRAINT CHK_Reading_Values CHECK (CurrentReading >= PreviousReading)
) ENGINE=InnoDB;

CREATE TABLE Amenities (
    Id VARCHAR(36) PRIMARY KEY,
    Name VARCHAR(100) NOT NULL,
    ImageUrl VARCHAR(500) NULL,
    MaxCapacity INT NOT NULL CHECK (MaxCapacity > 0),
    OpenTime TIME NOT NULL,
    CloseTime TIME NOT NULL,
    SlotDurationMinutes INT NOT NULL DEFAULT 60,
    IsActive TINYINT(1) NOT NULL DEFAULT 1
) ENGINE=InnoDB;

CREATE TABLE AmenityBookings (
    Id VARCHAR(36) PRIMARY KEY,
    AmenityId VARCHAR(36) NOT NULL,
    ResidentId VARCHAR(36) NOT NULL,
    ApartmentId VARCHAR(36) NOT NULL,
    StartTime DATETIME(6) NOT NULL,
    EndTime DATETIME(6) NOT NULL,
    NumberOfGuests INT NOT NULL DEFAULT 1 CHECK (NumberOfGuests > 0),
    Status ENUM('Confirmed', 'Cancelled', 'Completed') NOT NULL DEFAULT 'Confirmed',
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_AmenityBookings_Amenities FOREIGN KEY (AmenityId) REFERENCES Amenities(Id) ON DELETE RESTRICT,
    CONSTRAINT FK_AmenityBookings_Residents FOREIGN KEY (ResidentId) REFERENCES Residents(Id) ON DELETE RESTRICT,
    CONSTRAINT FK_AmenityBookings_Apartments FOREIGN KEY (ApartmentId) REFERENCES Apartments(Id) ON DELETE RESTRICT,
    CONSTRAINT CHK_Booking_Time CHECK (EndTime > StartTime)
) ENGINE=InnoDB;

-- 4. PHÂN HỆ HÓA ĐƠN, THANH TOÁN & PHẠT NỢ

CREATE TABLE MonthlyInvoices (
    Id VARCHAR(36) PRIMARY KEY,
    ApartmentId VARCHAR(36) NOT NULL,
    InvoiceCode VARCHAR(30) NOT NULL UNIQUE,
    BillingMonth INT NOT NULL CHECK (BillingMonth BETWEEN 1 AND 12),
    BillingYear INT NOT NULL CHECK (BillingYear >= 2000),
    TotalAmount DECIMAL(18, 2) NOT NULL DEFAULT 0.00 CHECK (TotalAmount >= 0),
    PaidAmount DECIMAL(18, 2) NOT NULL DEFAULT 0.00 CHECK (PaidAmount >= 0),
    DueDate DATE NOT NULL,
    GracePeriodUntil DATE NULL,
    Status ENUM('Unpaid', 'PartiallyPaid', 'Paid', 'Overdue') NOT NULL DEFAULT 'Unpaid',
    ReminderSent TINYINT(1) NOT NULL DEFAULT 0,
    ReminderDate DATETIME(6) NULL,
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_MonthlyInvoices_Apartments FOREIGN KEY (ApartmentId) REFERENCES Apartments(Id) ON DELETE RESTRICT,
    CONSTRAINT UQ_Apartment_InvoiceCycle UNIQUE (ApartmentId, BillingMonth, BillingYear)
) ENGINE=InnoDB;

CREATE TABLE InvoiceDetails (
    Id VARCHAR(36) PRIMARY KEY,
    InvoiceId VARCHAR(36) NOT NULL,
    ItemType ENUM('ManagementFee', 'Electricity', 'Water', 'ParkingFee', 'PenaltyFee') NOT NULL,
    Description VARCHAR(255) NOT NULL,
    Quantity DECIMAL(10, 2) NOT NULL CHECK (Quantity >= 0),
    UnitPrice DECIMAL(18, 2) NOT NULL CHECK (UnitPrice >= 0),
    LineTotal DECIMAL(18, 2) NOT NULL CHECK (LineTotal >= 0),
    CONSTRAINT FK_InvoiceDetails_MonthlyInvoices FOREIGN KEY (InvoiceId) REFERENCES MonthlyInvoices(Id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE Payments (
    Id VARCHAR(36) PRIMARY KEY,
    InvoiceId VARCHAR(36) NOT NULL,
    TransactionCode VARCHAR(100) NOT NULL UNIQUE,
    PaymentMethod ENUM('VNPay', 'BankTransfer', 'Cash', 'MoMo') NOT NULL,
    Amount DECIMAL(18, 2) NOT NULL CHECK (Amount > 0),
    ProofReceiptUrl VARCHAR(500) NULL,
    PaymentDate DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    Status ENUM('Success', 'Failed', 'Pending') NOT NULL DEFAULT 'Success',
    PayerNote VARCHAR(255) NULL,
    CONSTRAINT FK_Payments_MonthlyInvoices FOREIGN KEY (InvoiceId) REFERENCES MonthlyInvoices(Id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE LatePaymentPenalties (
    Id VARCHAR(36) PRIMARY KEY,
    InvoiceId VARCHAR(36) NOT NULL,
    OverdueDays INT NOT NULL CHECK (OverdueDays > 0),
    InterestRate DECIMAL(5, 2) NOT NULL CHECK (InterestRate >= 0),
    PenaltyAmount DECIMAL(18, 2) NOT NULL CHECK (PenaltyAmount >= 0),
    Reason VARCHAR(255) NOT NULL,
    IsResolved TINYINT(1) NOT NULL DEFAULT 0,
    CalculatedDate DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_LatePaymentPenalties_MonthlyInvoices FOREIGN KEY (InvoiceId) REFERENCES MonthlyInvoices(Id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- 5. PHÂN HỆ VẬN HÀNH & PHÂN QUYỀN

CREATE TABLE ComplaintRequests (
    Id VARCHAR(36) PRIMARY KEY,
    ResidentId VARCHAR(36) NOT NULL,
    ApartmentId VARCHAR(36) NOT NULL,
    Category ENUM('Sanitation', 'Noise', 'Security', 'FacilityDamage') NOT NULL,
    Title VARCHAR(150) NOT NULL,
    Content TEXT NOT NULL,
    AttachedImageUrl VARCHAR(500) NULL,
    ResolvedImageUrl VARCHAR(500) NULL,
    Status ENUM('Pending', 'Assigned', 'Processing', 'Resolved', 'Closed') NOT NULL DEFAULT 'Pending',
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    ResolvedAt DATETIME(6) NULL,
    CONSTRAINT FK_ComplaintRequests_Residents FOREIGN KEY (ResidentId) REFERENCES Residents(Id) ON DELETE RESTRICT,
    CONSTRAINT FK_ComplaintRequests_Apartments FOREIGN KEY (ApartmentId) REFERENCES Apartments(Id) ON DELETE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE Accounts (
    Id VARCHAR(36) PRIMARY KEY,
    ResidentId VARCHAR(36) NULL UNIQUE,
    Username VARCHAR(50) NOT NULL UNIQUE,
    PasswordHash VARCHAR(500) NOT NULL,
    Email VARCHAR(100) NOT NULL UNIQUE,
    IsActive TINYINT(1) NOT NULL DEFAULT 1,
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_Accounts_Residents FOREIGN KEY (ResidentId) REFERENCES Residents(Id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE PasswordResetOtps (
    Id VARCHAR(36) NOT NULL PRIMARY KEY,
    AccountId VARCHAR(36) NOT NULL,
    CodeHash VARCHAR(100) NOT NULL,
    ExpiresAt DATETIME(6) NOT NULL,
    Attempts INT NOT NULL DEFAULT 0,
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    UsedAt DATETIME(6) NULL,
    INDEX IX_PasswordResetOtps_Account_Created (AccountId, CreatedAt),
    CONSTRAINT FK_PasswordResetOtps_Accounts FOREIGN KEY (AccountId)
        REFERENCES Accounts(Id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE Roles (
    Id VARCHAR(36) PRIMARY KEY DEFAULT (UUID()),
    RoleCode VARCHAR(50) NOT NULL UNIQUE,
    RoleName VARCHAR(100) NOT NULL,
    Description VARCHAR(255) NULL
) ENGINE=InnoDB;

CREATE TABLE UserRoles (
    AccountId VARCHAR(36) NOT NULL,
    RoleId CHAR(36) NOT NULL,
    AssignedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    PRIMARY KEY (AccountId, RoleId),
    CONSTRAINT FK_UserRoles_Accounts FOREIGN KEY (AccountId) REFERENCES Accounts(Id) ON DELETE CASCADE,
    CONSTRAINT FK_UserRoles_Roles FOREIGN KEY (RoleId) REFERENCES Roles(Id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE AuditTrails (
    Id VARCHAR(36) PRIMARY KEY DEFAULT (UUID()),
    AccountId VARCHAR(36) NULL,
    ActionType ENUM('INSERT', 'UPDATE', 'DELETE', 'LOGIN') NOT NULL,
    TableName VARCHAR(100) NOT NULL,
    RecordId VARCHAR(100) NOT NULL,
    OldValues JSON NULL,
    NewValues JSON NULL,
    IpAddress VARCHAR(45) NULL,
    Timestamp DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_AuditTrails_Accounts FOREIGN KEY (AccountId) REFERENCES Accounts(Id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- 6. PHÂN HỆ TIỆN ÍCH MỞ RỘNG, THẺ TỪ & LỊCH SỬ VẬN HÀNH (CHUẨN HÓA 3NF)

CREATE TABLE AmenityTimeSlots (
    Id VARCHAR(36) PRIMARY KEY,
    AmenityId VARCHAR(36) NOT NULL,
    SlotName VARCHAR(50) NOT NULL,
    StartTime TIME NOT NULL,
    EndTime TIME NOT NULL,
    MaxCapacity INT NOT NULL DEFAULT 20 CHECK (MaxCapacity > 0),
    IsActive TINYINT(1) NOT NULL DEFAULT 1,
    CONSTRAINT FK_AmenityTimeSlots_Amenities FOREIGN KEY (AmenityId) REFERENCES Amenities(Id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE VehicleCards (
    Id VARCHAR(36) PRIMARY KEY,
    CardNumber VARCHAR(50) NOT NULL UNIQUE,
    VehicleId VARCHAR(36) NOT NULL UNIQUE,
    CardType ENUM('Monthly', 'Guest', 'VIP') NOT NULL DEFAULT 'Monthly',
    IssueDate DATE NOT NULL,
    ExpiryDate DATE NOT NULL,
    Status ENUM('Active', 'Locked', 'Lost', 'Expired') NOT NULL DEFAULT 'Active',
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_VehicleCards_Vehicles FOREIGN KEY (VehicleId) REFERENCES Vehicles(Id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE TemporaryAbsences (
    Id VARCHAR(36) PRIMARY KEY,
    ResidentId CHAR(36) NOT NULL,
    ApartmentId VARCHAR(36) NOT NULL,
    StartDate DATE NOT NULL,
    EndDate DATE NOT NULL,
    Reason VARCHAR(255) NOT NULL,
    ContactPhone VARCHAR(15) NULL,
    Status ENUM('Pending', 'Approved', 'Rejected', 'Expired') NOT NULL DEFAULT 'Pending',
    ApprovedBy VARCHAR(36) NULL,
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_TemporaryAbsences_Residents FOREIGN KEY (ResidentId) REFERENCES Residents(Id) ON DELETE CASCADE,
    CONSTRAINT FK_TemporaryAbsences_Apartments FOREIGN KEY (ApartmentId) REFERENCES Apartments(Id) ON DELETE CASCADE,
    CONSTRAINT FK_TemporaryAbsences_ApprovedBy FOREIGN KEY (ApprovedBy) REFERENCES Accounts(Id) ON DELETE SET NULL,
    CONSTRAINT CHK_Absence_Dates CHECK (EndDate >= StartDate)
) ENGINE=InnoDB;

CREATE TABLE ComplaintAttachments (
    Id VARCHAR(36) PRIMARY KEY,
    ComplaintId VARCHAR(36) NOT NULL,
    FileUrl VARCHAR(500) NOT NULL,
    FileType ENUM('Image', 'Video', 'Document') NOT NULL DEFAULT 'Image',
    UploadedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_ComplaintAttachments_ComplaintRequests FOREIGN KEY (ComplaintId) REFERENCES ComplaintRequests(Id) ON DELETE CASCADE
) ENGINE=InnoDB;

CREATE TABLE ComplaintLogs (
    Id VARCHAR(36) PRIMARY KEY,
    ComplaintId VARCHAR(36) NOT NULL,
    StaffAccountId VARCHAR(36) NULL,
    PreviousStatus ENUM('Pending', 'Assigned', 'Processing', 'Resolved', 'Closed') NULL,
    NewStatus ENUM('Pending', 'Assigned', 'Processing', 'Resolved', 'Closed') NOT NULL,
    Note TEXT NULL,
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CONSTRAINT FK_ComplaintLogs_ComplaintRequests FOREIGN KEY (ComplaintId) REFERENCES ComplaintRequests(Id) ON DELETE CASCADE,
    CONSTRAINT FK_ComplaintLogs_Accounts FOREIGN KEY (StaffAccountId) REFERENCES Accounts(Id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE Notifications (
    Id VARCHAR(36) PRIMARY KEY,
    BuildingId VARCHAR(36) NULL,
    Title VARCHAR(150) NOT NULL,
    Summary VARCHAR(300) NULL,
    Content TEXT NOT NULL,
    Category ENUM('General', 'Maintenance', 'FeeNotice', 'Emergency', 'Event') NOT NULL DEFAULT 'General',
    Priority ENUM('Normal', 'High', 'Urgent') NOT NULL DEFAULT 'Normal',
    PublishDate DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    CreatedBy VARCHAR(36) NULL,
    CONSTRAINT FK_Notifications_Buildings FOREIGN KEY (BuildingId) REFERENCES Buildings(Id) ON DELETE SET NULL,
    CONSTRAINT FK_Notifications_Accounts FOREIGN KEY (CreatedBy) REFERENCES Accounts(Id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- INDEX TỐI ƯU TRUY VẤN
CREATE INDEX IX_Apartments_FloorId ON Apartments(FloorId);
CREATE INDEX IX_Apartments_Status ON Apartments(Status);
CREATE INDEX IX_Vehicles_ResidentId ON Vehicles(ResidentId);
CREATE INDEX IX_Vehicles_ApartmentId ON Vehicles(ApartmentId);
CREATE INDEX IX_UtilityUsages_BillingCycle ON UtilityUsages(BillingYear, BillingMonth);
CREATE INDEX IX_MonthlyInvoices_Status ON MonthlyInvoices(Status);
CREATE INDEX IX_MonthlyInvoices_DueDate ON MonthlyInvoices(DueDate, GracePeriodUntil);
CREATE INDEX IX_ComplaintRequests_Status ON ComplaintRequests(Status);
CREATE INDEX IX_VehicleCards_CardNumber ON VehicleCards(CardNumber);
CREATE INDEX IX_TemporaryAbsences_ResidentId ON TemporaryAbsences(ResidentId);
CREATE INDEX IX_TemporaryAbsences_Dates ON TemporaryAbsences(StartDate, EndDate);
CREATE INDEX IX_ComplaintAttachments_ComplaintId ON ComplaintAttachments(ComplaintId);
CREATE INDEX IX_ComplaintLogs_ComplaintId ON ComplaintLogs(ComplaintId);
CREATE INDEX IX_Notifications_BuildingId ON Notifications(BuildingId);
CREATE INDEX IX_Notifications_PublishDate ON Notifications(PublishDate);


-- SEED DATA MẪU HOÀN CHỈNH

-- 1. BUILDINGS
INSERT INTO Buildings (Id, BuildingCode, Name, TotalFloors, TotalBasements, Address) VALUES
    ('B1', 'RUBY-01', N'Tòa Ruby Suites', 25, 2, N'01 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức'),
    ('B2', 'AQUA-02', N'Tòa Aqua Premier', 30, 3, N'02 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức'),
    ('B3', 'EMERALD-03', N'Tòa Emerald Park', 28, 2, N'03 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức'),
    ('B4', 'DIAMOND-04', N'Tòa Diamond Crown', 35, 3, N'04 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức'),
    ('B5', 'SAPPHIRE-05', N'Tòa Sapphire Sky', 22, 2, N'05 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức'),
    ('B6', 'TOPAZ-06', N'Tòa Topaz Residence', 20, 1, N'06 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức'),
    ('B7', 'OPAL-07', N'Tòa Opal Garden', 26, 2, N'07 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức'),
    ('B8', 'PEARL-08', N'Tòa Pearl Plaza', 32, 3, N'08 Mai Chí Thọ, Phường An Phú, TP. Thủ Đức');

-- 2. FLOORS
INSERT INTO Floors (Id, BuildingId, FloorNumber, TotalApartments, Description) VALUES
    ('B1-F01', 'B1', 1, 3, N'Tòa Ruby - Tầng 1 (Khu căn hộ sân vườn)'),
    ('B1-F02', 'B1', 2, 3, N'Tòa Ruby - Tầng 2 (Khu căn hộ tiêu chuẩn)'),
    ('B1-F03', 'B1', 3, 2, N'Tòa Ruby - Tầng 3 (Khu căn hộ tiêu chuẩn)'),
    ('B1-F04', 'B1', 4, 3, N'Tòa Ruby - Tầng 4 (Khu căn hộ cao cấp)'),
    ('B1-F05', 'B1', 5, 3, N'Tòa Ruby - Tầng 5 (Khu căn hộ cao cấp)'),
    ('B2-F01', 'B2', 1, 3, N'Tòa Aqua - Tầng 1 (Khu căn hộ hướng hồ)'),
    ('B2-F02', 'B2', 2, 3, N'Tòa Aqua - Tầng 2 (Khu căn hộ hướng sông)'),
    ('B2-F03', 'B2', 3, 3, N'Tòa Aqua - Tầng 3 (Khu căn hộ view sông)'),
    ('B2-F04', 'B2', 4, 3, N'Tòa Aqua - Tầng 4 (Khu căn hộ tiêu chuẩn)'),
    ('B2-F05', 'B2', 5, 3, N'Tòa Aqua - Tầng 5 (Khu Penthouse Aqua)'),
    ('B3-F01', 'B3', 1, 3, N'Tòa Emerald - Tầng 1 (Khu sân vườn công viên)'),
    ('B3-F02', 'B3', 2, 3, N'Tòa Emerald - Tầng 2 (Khu căn hộ view công viên)'),
    ('B3-F03', 'B3', 3, 3, N'Tòa Emerald - Tầng 3 (Khu căn hộ cao cấp)'),
    ('B3-F04', 'B3', 4, 3, N'Tòa Emerald - Tầng 4 (Khu Penthouse Emerald)'),
    ('B4-F01', 'B4', 1, 3, N'Tòa Diamond - Tầng 1 (Khu ban công lớn)'),
    ('B4-F02', 'B4', 2, 3, N'Tòa Diamond - Tầng 2 (Khu căn hộ view quảng trường)'),
    ('B4-F03', 'B4', 3, 3, N'Tòa Diamond - Tầng 3 (Khu căn hộ tiêu chuẩn)'),
    ('B4-F04', 'B4', 4, 3, N'Tòa Diamond - Tầng 4 (Khu căn hộ cao cấp)'),
    ('B4-F05', 'B4', 5, 3, N'Tòa Diamond - Tầng 5 (Khu Diamond Crown Suite)'),
    ('B5-F01', 'B5', 1, 3, N'Tòa Sapphire - Tầng 1 (Khu tiêu chuẩn)'),
    ('B5-F02', 'B5', 2, 3, N'Tòa Sapphire - Tầng 2 (Khu căn hộ Sky View)'),
    ('B5-F03', 'B5', 3, 3, N'Tòa Sapphire - Tầng 3 (Khu căn hộ tiện ích)'),
    ('B5-F04', 'B5', 4, 3, N'Tòa Sapphire - Tầng 4 (Khu Sapphire Premier)'),
    ('B6-F01', 'B6', 1, 3, N'Tòa Topaz - Tầng 1 (Khu căn hộ sân vườn)'),
    ('B6-F02', 'B6', 2, 3, N'Tòa Topaz - Tầng 2 (Khu căn hộ tiêu chuẩn)'),
    ('B6-F03', 'B6', 3, 3, N'Tòa Topaz - Tầng 3 (Khu Topaz Residence)'),
    ('B7-F01', 'B7', 1, 3, N'Tòa Opal - Tầng 1 (Khu Opal Garden tiêu chuẩn)'),
    ('B7-F02', 'B7', 2, 3, N'Tòa Opal - Tầng 2 (Khu căn hộ view vườn hoa)'),
    ('B7-F03', 'B7', 3, 3, N'Tòa Opal - Tầng 3 (Khu căn hộ tiện nghi)'),
    ('B7-F04', 'B7', 4, 3, N'Tòa Opal - Tầng 4 (Khu Opal Panorama)'),
    ('B8-F01', 'B8', 1, 3, N'Tòa Pearl - Tầng 1 (Khu căn hộ thương mại)'),
    ('B8-F02', 'B8', 2, 3, N'Tòa Pearl - Tầng 2 (Khu Pearl Plaza Suite)'),
    ('B8-F03', 'B8', 3, 3, N'Tòa Pearl - Tầng 3 (Khu căn hộ cao cấp)'),
    ('B8-F04', 'B8', 4, 3, N'Tòa Pearl - Tầng 4 (Khu căn hộ tiêu chuẩn)'),
    ('B8-F05', 'B8', 5, 3, N'Tòa Pearl - Tầng 5 (Khu Penthouse Pearl)');

-- 3. APARTMENTS
INSERT INTO Apartments (Id, FloorId, ApartmentNumber, Area, RoomsCount, BathroomsCount, Status, Version) VALUES
    -- Tòa B1 (Ruby Suites - 14 căn)
    ('B1-F01-01', 'B1-F01', 'RB-0101', 95.00,  3, 2, 'Occupied', 1),
    ('B1-F01-02', 'B1-F01', 'RB-0102', 85.00,  2, 2, 'Occupied', 1),
    ('B1-F01-03', 'B1-F01', 'RB-0103', 75.00,  2, 1, 'Available', 1),
    ('B1-F02-01', 'B1-F02', 'RB-0201', 78.50,  2, 2, 'Occupied', 1),
    ('B1-F02-02', 'B1-F02', 'RB-0202', 85.00,  3, 2, 'Occupied', 1),
    ('B1-F02-03', 'B1-F02', 'RB-0203', 68.00,  2, 1, 'Occupied', 1),
    ('B1-F03-01', 'B1-F03', 'RB-0301', 92.00,  3, 2, 'Occupied', 1),
    ('B1-F03-02', 'B1-F03', 'RB-0302', 105.00, 3, 2, 'Occupied', 1),
    ('B1-F04-01', 'B1-F04', 'RB-0401', 80.00,  2, 2, 'Occupied', 1),
    ('B1-F04-02', 'B1-F04', 'RB-0402', 88.00,  3, 2, 'Occupied', 1),
    ('B1-F04-03', 'B1-F04', 'RB-0403', 95.00,  3, 2, 'Available', 1),
    ('B1-F05-01', 'B1-F05', 'RB-0501', 75.00,  2, 1, 'Occupied', 1),
    ('B1-F05-02', 'B1-F05', 'RB-0502', 82.00,  2, 2, 'Occupied', 1),
    ('B1-F05-03', 'B1-F05', 'RB-0503', 90.00,  3, 2, 'Occupied', 1),

    -- Tòa B2 (Aqua Premier - 15 căn)
    ('B2-F01-01', 'B2-F01', 'AQ-0101', 92.00,  3, 2, 'Occupied', 1),
    ('B2-F01-02', 'B2-F01', 'AQ-0102', 85.00,  2, 2, 'Occupied', 1),
    ('B2-F01-03', 'B2-F01', 'AQ-0103', 75.00,  2, 1, 'Available', 1),
    ('B2-F02-01', 'B2-F02', 'AQ-0201', 88.00,  3, 2, 'Occupied', 1),
    ('B2-F02-02', 'B2-F02', 'AQ-0202', 78.00,  2, 2, 'Occupied', 1),
    ('B2-F02-03', 'B2-F02', 'AQ-0203', 72.00,  2, 1, 'Occupied', 1),
    ('B2-F03-01', 'B2-F03', 'AQ-0301', 95.00,  3, 2, 'Occupied', 1),
    ('B2-F03-02', 'B2-F03', 'AQ-0302', 105.00, 3, 2, 'Occupied', 1),
    ('B2-F03-03', 'B2-F03', 'AQ-0303', 80.00,  2, 1, 'Available', 1),
    ('B2-F04-01', 'B2-F04', 'AQ-0401', 82.00,  2, 2, 'Occupied', 1),
    ('B2-F04-02', 'B2-F04', 'AQ-0402', 90.00,  3, 2, 'Occupied', 1),
    ('B2-F04-03', 'B2-F04', 'AQ-0403', 74.00,  2, 1, 'Occupied', 1),
    ('B2-F05-01', 'B2-F05', 'AQ-0501', 115.00, 4, 3, 'Occupied', 1),
    ('B2-F05-02', 'B2-F05', 'AQ-0502', 120.00, 4, 3, 'Occupied', 1),
    ('B2-F05-03', 'B2-F05', 'AQ-0503', 98.00,  3, 2, 'Occupied', 1),

    -- Tòa B3 (Emerald Park - 12 căn)
    ('B3-F01-01', 'B3-F01', 'EM-0101', 88.00,  2, 2, 'Occupied', 1),
    ('B3-F01-02', 'B3-F01', 'EM-0102', 72.00,  2, 1, 'Occupied', 1),
    ('B3-F01-03', 'B3-F01', 'EM-0103', 70.00,  2, 1, 'Available', 1),
    ('B3-F02-01', 'B3-F02', 'EM-0201', 88.00,  3, 2, 'Occupied', 1),
    ('B3-F02-02', 'B3-F02', 'EM-0202', 80.00,  2, 2, 'Occupied', 1),
    ('B3-F02-03', 'B3-F02', 'EM-0203', 75.00,  2, 1, 'Occupied', 1),
    ('B3-F03-01', 'B3-F03', 'EM-0301', 92.00,  3, 2, 'Occupied', 1),
    ('B3-F03-02', 'B3-F03', 'EM-0302', 85.00,  2, 2, 'Occupied', 1),
    ('B3-F03-03', 'B3-F03', 'EM-0303', 78.00,  2, 1, 'Available', 1),
    ('B3-F04-01', 'B3-F04', 'EM-0401', 105.00, 3, 2, 'Occupied', 1),
    ('B3-F04-02', 'B3-F04', 'EM-0402', 112.00, 4, 3, 'Occupied', 1),
    ('B3-F04-03', 'B3-F04', 'EM-0403', 90.00,  3, 2, 'Occupied', 1),

    -- Tòa B4 (Diamond Crown - 15 căn)
    ('B4-F01-01', 'B4-F01', 'DM-0101', 95.00,  3, 2, 'Occupied', 1),
    ('B4-F01-02', 'B4-F01', 'DM-0102', 85.00,  2, 2, 'Occupied', 1),
    ('B4-F01-03', 'B4-F01', 'DM-0103', 75.00,  2, 1, 'Available', 1),
    ('B4-F02-01', 'B4-F02', 'DM-0201', 90.00,  3, 2, 'Occupied', 1),
    ('B4-F02-02', 'B4-F02', 'DM-0202', 82.00,  2, 2, 'Occupied', 1),
    ('B4-F02-03', 'B4-F02', 'DM-0203', 72.00,  2, 1, 'Occupied', 1),
    ('B4-F03-01', 'B4-F03', 'DM-0301', 98.00,  3, 2, 'Occupied', 1),
    ('B4-F03-02', 'B4-F03', 'DM-0302', 110.00, 4, 3, 'Occupied', 1),
    ('B4-F03-03', 'B4-F03', 'DM-0303', 85.00,  2, 2, 'Available', 1),
    ('B4-F04-01', 'B4-F04', 'DM-0401', 88.00,  3, 2, 'Occupied', 1),
    ('B4-F04-02', 'B4-F04', 'DM-0402', 92.00,  3, 2, 'Occupied', 1),
    ('B4-F04-03', 'B4-F04', 'DM-0403', 76.00,  2, 1, 'Occupied', 1),
    ('B4-F05-01', 'B4-F05', 'DM-0501', 130.00, 4, 3, 'Occupied', 1),
    ('B4-F05-02', 'B4-F05', 'DM-0502', 145.00, 5, 4, 'Occupied', 1),
    ('B4-F05-03', 'B4-F05', 'DM-0503', 105.00, 3, 2, 'Occupied', 1),

    -- Tòa B5 (Sapphire Sky - 12 căn)
    ('B5-F01-01', 'B5-F01', 'SP-0101', 90.00,  3, 2, 'Occupied', 1),
    ('B5-F01-02', 'B5-F01', 'SP-0102', 80.00,  2, 2, 'Occupied', 1),
    ('B5-F01-03', 'B5-F01', 'SP-0103', 72.00,  2, 1, 'Available', 1),
    ('B5-F02-01', 'B5-F02', 'SP-0201', 86.00,  3, 2, 'Occupied', 1),
    ('B5-F02-02', 'B5-F02', 'SP-0202', 78.00,  2, 2, 'Occupied', 1),
    ('B5-F02-03', 'B5-F02', 'SP-0203', 70.00,  2, 1, 'Occupied', 1),
    ('B5-F03-01', 'B5-F03', 'SP-0301', 94.00,  3, 2, 'Occupied', 1),
    ('B5-F03-02', 'B5-F03', 'SP-0302', 102.00, 3, 2, 'Occupied', 1),
    ('B5-F03-03', 'B5-F03', 'SP-0303', 82.00,  2, 1, 'Available', 1),
    ('B5-F04-01', 'B5-F04', 'SP-0401', 115.00, 4, 3, 'Occupied', 1),
    ('B5-F04-02', 'B5-F04', 'SP-0402', 120.00, 4, 3, 'Occupied', 1),
    ('B5-F04-03', 'B5-F04', 'SP-0403', 95.00,  3, 2, 'Occupied', 1),

    -- Tòa B6 (Topaz Residence - 9 căn)
    ('B6-F01-01', 'B6-F01', 'TP-0101', 85.00,  2, 2, 'Occupied', 1),
    ('B6-F01-02', 'B6-F01', 'TP-0102', 75.00,  2, 1, 'Occupied', 1),
    ('B6-F01-03', 'B6-F01', 'TP-0103', 68.00,  2, 1, 'Available', 1),
    ('B6-F02-01', 'B6-F02', 'TP-0201', 88.00,  3, 2, 'Occupied', 1),
    ('B6-F02-02', 'B6-F02', 'TP-0202', 78.00,  2, 2, 'Occupied', 1),
    ('B6-F02-03', 'B6-F02', 'TP-0203', 72.00,  2, 1, 'Occupied', 1),
    ('B6-F03-01', 'B6-F03', 'TP-0301', 95.00,  3, 2, 'Occupied', 1),
    ('B6-F03-02', 'B6-F03', 'TP-0302', 105.00, 3, 2, 'Occupied', 1),
    ('B6-F03-03', 'B6-F03', 'TP-0303', 80.00,  2, 1, 'Available', 1),

    -- Tòa B7 (Opal Garden - 12 căn)
    ('B7-F01-01', 'B7-F01', 'OP-0101', 90.00,  3, 2, 'Occupied', 1),
    ('B7-F01-02', 'B7-F01', 'OP-0102', 82.00,  2, 2, 'Occupied', 1),
    ('B7-F01-03', 'B7-F01', 'OP-0103', 74.00,  2, 1, 'Available', 1),
    ('B7-F02-01', 'B7-F02', 'OP-0201', 88.00,  3, 2, 'Occupied', 1),
    ('B7-F02-02', 'B7-F02', 'OP-0202', 80.00,  2, 2, 'Occupied', 1),
    ('B7-F02-03', 'B7-F02', 'OP-0203', 72.00,  2, 1, 'Occupied', 1),
    ('B7-F03-01', 'B7-F03', 'OP-0301', 92.00,  3, 2, 'Occupied', 1),
    ('B7-F03-02', 'B7-F03', 'OP-0302', 100.00, 3, 2, 'Occupied', 1),
    ('B7-F03-03', 'B7-F03', 'OP-0303', 85.00,  2, 2, 'Available', 1),
    ('B7-F04-01', 'B7-F04', 'OP-0401', 110.00, 4, 3, 'Occupied', 1),
    ('B7-F04-02', 'B7-F04', 'OP-0402', 115.00, 4, 3, 'Occupied', 1),
    ('B7-F04-03', 'B7-F04', 'OP-0403', 95.00,  3, 2, 'Occupied', 1),

    -- Tòa B8 (Pearl Plaza - 15 căn)
    ('B8-F01-01', 'B8-F01', 'PL-0101', 95.00,  3, 2, 'Occupied', 1),
    ('B8-F01-02', 'B8-F01', 'PL-0102', 85.00,  2, 2, 'Occupied', 1),
    ('B8-F01-03', 'B8-F01', 'PL-0103', 75.00,  2, 1, 'Available', 1),
    ('B8-F02-01', 'B8-F02', 'PL-0201', 90.00,  3, 2, 'Occupied', 1),
    ('B8-F02-02', 'B8-F02', 'PL-0202', 80.00,  2, 2, 'Occupied', 1),
    ('B8-F02-03', 'B8-F02', 'PL-0203', 72.00,  2, 1, 'Occupied', 1),
    ('B8-F03-01', 'B8-F03', 'PL-0301', 98.00,  3, 2, 'Occupied', 1),
    ('B8-F03-02', 'B8-F03', 'PL-0302', 108.00, 4, 3, 'Occupied', 1),
    ('B8-F03-03', 'B8-F03', 'PL-0303', 82.00,  2, 1, 'Available', 1),
    ('B8-F04-01', 'B8-F04', 'PL-0401', 88.00,  3, 2, 'Occupied', 1),
    ('B8-F04-02', 'B8-F04', 'PL-0402', 92.00,  3, 2, 'Occupied', 1),
    ('B8-F04-03', 'B8-F04', 'PL-0403', 76.00,  2, 1, 'Occupied', 1),
    ('B8-F05-01', 'B8-F05', 'PL-0501', 125.00, 4, 3, 'Occupied', 1),
    ('B8-F05-02', 'B8-F05', 'PL-0502', 135.00, 5, 4, 'Occupied', 1),
    ('B8-F05-03', 'B8-F05', 'PL-0503', 100.00, 3, 2, 'Occupied', 1);

-- 4. RESIDENTS
INSERT INTO Residents (Id, FullName, IdentityCardNumber, PhoneNumber, Email, DateOfBirth, Gender, AvatarUrl) VALUES
    ('Res1',  N'Nguyễn Văn An',    '079095001234', '0901234567', 'an.nguyen@gmail.com',    '1985-05-12', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res2',  N'Trần Thị Bình',    '079198002345', '0912345678', 'binh.tran@gmail.com',    '1990-08-20', 'Nữ',  'http://localhost:5169/storage/avatars/res2.jpg'),
    ('Res3',  N'Lê Hoàng Cường',   '079088003456', '0923456789', 'cuong.le@outlook.com',   '1988-11-03', 'Nam', 'http://localhost:5169/storage/avatars/res3.jpg'),
    ('Res4',  N'Phạm Minh Dũng',   '079092004567', '0934567890', 'dung.pham@yahoo.com',    '1992-02-14', 'Nam', 'http://localhost:5169/storage/avatars/res4.jpg'),
    ('Res5',  N'Hoàng Thu Trang',  '079196005678', '0945678901', 'trang.hoang@gmail.com',  '1996-07-28', 'Nữ',  'http://localhost:5169/storage/avatars/res5.jpg'),
    ('Res6',  N'Đỗ Quốc Bảo',      '079099006789', '0956789012', 'bao.do@fpt.edu.vn',     '1999-10-15', 'Nam', 'http://localhost:5169/storage/avatars/res6.jpg'),
    ('Res7',  N'Vũ Quốc Khánh',    '079080004455', '0966889900', 'khanh.vu@techcorp.vn',   '1982-12-05', 'Nam', 'http://localhost:5169/storage/avatars/res7.jpg'),
    ('Res8',  N'Bùi Thị Mai',      '079194006677', '0922334455', 'mai.bui@gmail.com',      '1994-04-18', 'Nữ',  'http://localhost:5169/storage/avatars/res8.jpg'),
    ('Res9',  N'Trịnh Bá Phong',   '079091001122', '0981122334', 'phong.trinh@gmail.com',  '1987-03-22', 'Nam', 'http://localhost:5169/storage/avatars/res9.jpg'),
    ('Res10', N'Đinh Ngọc Ánh',    '079193002233', '0972233445', 'anh.dinh@gmail.com',     '1993-09-10', 'Nữ',  'http://localhost:5169/storage/avatars/res10.jpg'),
    ('Res11', N'Lý Minh Khang',    '079089003344', '0963344556', 'khang.ly@gmail.com',     '1995-12-01', 'Nam', 'http://localhost:5169/storage/avatars/res11.jpg'),
    ('Res12', N'Tạ Phương Thảo',   '079197004455', '0954455667', 'thao.ta@gmail.com',      '1991-06-18', 'Nữ',  'http://localhost:5169/storage/avatars/res12.jpg'),
    ('Res13', N'Hà Văn Nam',       '079090005566', '0945566778', 'nam.ha@gmail.com',       '1989-01-25', 'Nam', 'http://localhost:5169/storage/avatars/res13.jpg'),
    ('Res14', N'Võ Mỹ Linh',       '079192006677', '0936677889', 'linh.vo@gmail.com',      '1997-08-14', 'Nữ',  'http://localhost:5169/storage/avatars/res14.jpg'),
    ('Res15', N'Lương Tuấn Kiệt',  '079086007788', '0927788990', 'kiet.luong@gmail.com',   '1986-04-30', 'Nam', 'http://localhost:5169/storage/avatars/res15.jpg'),
    ('Res16', N'Dương Thu Hà',     '079195008899', '0918899001', 'ha.duong@gmail.com',     '1998-11-11', 'Nữ',  'http://localhost:5169/storage/avatars/res16.jpg');

-- 5. APARTMENT HISTORIES
INSERT INTO ApartmentHistories (Id, ApartmentId, ResidentId, ContractType, StartDate, EndDate, ContractFileUrl, IsCurrent) VALUES
    ('AH1',  'B1-F01-01', 'Res1',  'Tenant', '2024-01-01', '2027-01-01', 'http://localhost:5169/storage/contracts/c1.pdf',  1),
    ('AH2',  'B1-F01-02', 'Res2',  'Owner',  '2023-05-15', NULL,         'http://localhost:5169/storage/contracts/c2.pdf',  1),
    ('AH3',  'B1-F02-01', 'Res3',  'Owner',  '2023-08-01', NULL,         'http://localhost:5169/storage/contracts/c3.pdf',  1),
    ('AH4',  'B1-F02-02', 'Res4',  'Owner',  '2024-02-10', NULL,         'http://localhost:5169/storage/contracts/c4.pdf',  1),
    ('AH5',  'B1-F02-03', 'Res5',  'Tenant', '2024-06-01', '2026-06-01', 'http://localhost:5169/storage/contracts/c5.pdf',  1),
    ('AH6',  'B1-F03-01', 'Res6',  'Tenant', '2025-01-15', '2027-01-15', 'http://localhost:5169/storage/contracts/c6.pdf',  1),
    ('AH7',  'B1-F03-02', 'Res7',  'Owner',  '2022-11-20', NULL,         'http://localhost:5169/storage/contracts/c7.pdf',  1),
    ('AH8',  'B1-F04-01', 'Res8',  'Owner',  '2024-09-01', NULL,         'http://localhost:5169/storage/contracts/c8.pdf',  1),
    ('AH9',  'B1-F04-02', 'Res9',  'Tenant', '2024-03-01', '2026-03-01', 'http://localhost:5169/storage/contracts/c9.pdf',  1),
    ('AH10', 'B1-F05-01', 'Res10', 'Owner',  '2023-10-01', NULL,         'http://localhost:5169/storage/contracts/c10.pdf', 1),
    ('AH11', 'B1-F05-02', 'Res11', 'Tenant', '2024-05-10', '2026-05-10', 'http://localhost:5169/storage/contracts/c11.pdf', 1),
    ('AH12', 'B1-F05-03', 'Res12', 'Owner',  '2023-12-20', NULL,         'http://localhost:5169/storage/contracts/c12.pdf', 1),
    ('AH13', 'B3-F01-01', 'Res13', 'Owner',  '2024-04-01', NULL,         'http://localhost:5169/storage/contracts/c13.pdf', 1),
    ('AH14', 'B3-F01-02', 'Res14', 'Tenant', '2025-02-01', '2027-02-01', 'http://localhost:5169/storage/contracts/c14.pdf', 1),
    ('AH15', 'B1-F02-01', 'Res15', 'Tenant', '2021-01-01', '2023-01-01', 'http://localhost:5169/storage/contracts/c15.pdf', 0),
    ('AH16', 'B1-F02-02', 'Res16', 'Tenant', '2022-01-01', '2023-12-31', 'http://localhost:5169/storage/contracts/c16.pdf', 0);

-- 6. RESIDENT DOCUMENTS
INSERT INTO ResidentDocuments (Id, ResidentId, DocumentType, DocumentNumber, IssuedDate, IssuedPlace, AttachmentUrl, VerificationStatus) VALUES
    ('Doc1',  'Res1',  'CCCD_Front', '079095001234', '2021-06-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc2',  'Res1',  'CCCD_Back',  '079095001234', '2021-06-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc3',  'Res2',  'GiayKetHon', 'GKH-882910',   '2023-04-12', N'UBND Phường An Phú', 'http://localhost:5169/storage/docs/gkh_02.jpg',    'Approved'),
    ('Doc4',  'Res3',  'TamTru',     'TT-2024-08A',  '2024-01-01', N'Công an Phường An Phú', 'http://localhost:5169/storage/docs/tamtru_03.jpg', 'Approved'),
    ('Doc5',  'Res4',  'CCCD_Front', '079092004567', '2022-01-15', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_04_f.jpg', 'Approved'),
    ('Doc6',  'Res5',  'TamTru',     'CT07-9921',    '2024-06-05', N'Công an Phường An Phú', 'http://localhost:5169/storage/docs/ct07_05.jpg',   'Approved'),
    ('Doc7',  'Res6',  'TamVang',    'TV-150992',    '2023-09-01', N'Công an Xã Tân Lập', 'http://localhost:5169/storage/docs/tamvang_06.jpg', 'Approved'),
    ('Doc8',  'Res7',  'GiayKetHon', 'GKH-2023-VN99','2023-03-01', N'UBND Phường Thảo Điền', 'http://localhost:5169/storage/docs/gkh_07.jpg',  'Approved'),
    ('Doc9',  'Res8',  'CCCD_Front', '079194006677', '2021-08-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_08_f.jpg', 'Approved'),
    ('Doc10', 'Res9',  'TamTru',     'TT-2024-11B',  '2024-03-15', N'Công an Phường An Phú', 'http://localhost:5169/storage/docs/tamtru_09.jpg', 'Approved'),
    ('Doc11', 'Res10', 'CCCD_Front', '079193002233', '2022-05-12', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_10_f.jpg', 'Approved'),
    ('Doc12', 'Res11', 'TamTru',     'TT-2024-12C',  '2024-05-20', N'Công an Phường An Phú', 'http://localhost:5169/storage/docs/tamtru_11.jpg', 'Approved'),
    ('Doc13', 'Res12', 'GiayKetHon', 'GKH-2023-88',  '2023-11-15', N'UBND Phường An Phú', 'http://localhost:5169/storage/docs/gkh_12.jpg',    'Approved'),
    ('Doc14', 'Res13', 'CCCD_Front', '079090005566', '2020-10-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_13_f.jpg', 'Approved'),
    ('Doc15', 'Res14', 'TamTru',     'TT-2025-02A',  '2025-02-10', N'Công an Phường An Phú', 'http://localhost:5169/storage/docs/tamtru_14.jpg', 'Pending'),
    ('Doc16', 'Res15', 'TamVang',    'TV-2021-01',   '2021-02-01', N'Công an Tỉnh Đồng Nai', 'http://localhost:5169/storage/docs/tamvang_15.jpg', 'Approved');

-- 7. VEHICLES
INSERT INTO Vehicles (Id, ResidentId, ApartmentId, VehicleType, LicensePlate, RfidCardCode, Brand, RegistrationPaperUrl, VehicleImageUrl, IsActive) VALUES
    ('XM-079095001234-59E112345', 'Res1',  'B1-F01-01', 'Motorbike',       '59E1-123.45', 'RFID-MB-001',  'Honda SH 150i',     'http://localhost:5169/storage/cavet/xm01.jpg', 'http://localhost:5169/storage/vehicles/xm01.jpg', 1),
    ('OT-079095001234-51H88866',  'Res1',  'B1-F01-01', 'Car',             '51H-888.66',  'RFID-CAR-002', 'Mercedes-Benz C200', 'http://localhost:5169/storage/cavet/ot01.jpg', 'http://localhost:5169/storage/vehicles/ot01.jpg', 1),
    ('XM-079198002345-59F298765', 'Res2',  'B1-F01-02', 'Motorbike',       '59F2-987.65', 'RFID-MB-003',  'Yamaha Grande',     'http://localhost:5169/storage/cavet/xm02.jpg', 'http://localhost:5169/storage/vehicles/xm02.jpg', 1),
    ('OT-079088003456-51K12399',  'Res3',  'B1-F02-01', 'Car',             '51K-123.99',  'RFID-CAR-004', 'Mazda CX-5',        'http://localhost:5169/storage/cavet/ot02.jpg', 'http://localhost:5169/storage/vehicles/ot02.jpg', 1),
    ('OT-079092004567-51G77788',  'Res4',  'B1-F02-02', 'Car',             '51G-777.88',  'RFID-CAR-005', 'VinFast VF8',       'http://localhost:5169/storage/cavet/ot03.jpg', 'http://localhost:5169/storage/vehicles/ot03.jpg', 1),
    ('XM-079196005678-59S355544', 'Res5',  'B1-F02-03', 'Motorbike',       '59S3-555.44', 'RFID-MB-006',  'Honda Vision',       'http://localhost:5169/storage/cavet/xm03.jpg', 'http://localhost:5169/storage/vehicles/xm03.jpg', 1),
    ('XM-079099006789-59N144433', 'Res6',  'B1-F03-01', 'Motorbike',       '59N1-444.33', 'RFID-MB-007',  'Honda AirBlade',     'http://localhost:5169/storage/cavet/xm04.jpg', 'http://localhost:5169/storage/vehicles/xm04.jpg', 1),
    ('OT-079080004455-51A99911',  'Res7',  'B1-F03-02', 'Car',             '51A-999.11',  'RFID-CAR-008', 'BMW 320i',           'http://localhost:5169/storage/cavet/ot04.jpg', 'http://localhost:5169/storage/vehicles/ot04.jpg', 1),
    ('XM-079194006677-59X166677', 'Res8',  'B1-F04-01', 'Motorbike',       '59X1-666.77', 'RFID-MB-009',  'Honda Lead',         'http://localhost:5169/storage/cavet/xm05.jpg', 'http://localhost:5169/storage/vehicles/xm05.jpg', 1),
    ('XEL-079091001122-59MD11122','Res9',  'B1-F04-02', 'ElectricBicycle', '59MD-111.22', 'RFID-EB-010',  'VinFast Klara',      'http://localhost:5169/storage/cavet/xel01.jpg','http://localhost:5169/storage/vehicles/xel01.jpg',1),
    ('OT-079193002233-51K55566',  'Res10', 'B1-F05-01', 'Car',             '51K-555.66',  'RFID-CAR-011', 'Toyota Camry',       'http://localhost:5169/storage/cavet/ot05.jpg', 'http://localhost:5169/storage/vehicles/ot05.jpg', 1),
    ('XM-079089003344-59P233388', 'Res11', 'B1-F05-02', 'Motorbike',       '59P2-333.88', 'RFID-MB-012',  'Yamaha Exciter',     'http://localhost:5169/storage/cavet/xm06.jpg', 'http://localhost:5169/storage/vehicles/xm06.jpg', 1),
    ('OT-079197004455-51L22233',  'Res12', 'B1-F05-03', 'Car',             '51L-222.33',  'RFID-CAR-013', 'Hyundai Tucson',     'http://localhost:5169/storage/cavet/ot06.jpg', 'http://localhost:5169/storage/vehicles/ot06.jpg', 1),
    ('XM-079090005566-59B188899', 'Res13', 'B3-F01-01', 'Motorbike',       '59B1-888.99', 'RFID-MB-014',  'Honda Vario',        'http://localhost:5169/storage/cavet/xm07.jpg', 'http://localhost:5169/storage/vehicles/xm07.jpg', 1),
    ('XM-079192006677-59D277711', 'Res14', 'B3-F01-02', 'Motorbike',       '59D2-777.11', 'RFID-MB-015',  'Yamaha Janus',       'http://localhost:5169/storage/cavet/xm08.jpg', 'http://localhost:5169/storage/vehicles/xm08.jpg', 1),
    ('XEL-079092004567-59MD99900','Res4',  'B1-F02-02', 'ElectricBicycle', '59MD-999.00', 'RFID-EB-016',  'Yadea G5',           'http://localhost:5169/storage/cavet/xel02.jpg','http://localhost:5169/storage/vehicles/xel02.jpg',1);

-- 8. PARKING SLOTS (Đã có BuildingId, chuẩn tòa hầm và khớp 100% Vehicles.Id)
INSERT INTO ParkingSlots (Id, BuildingId, VehicleId, SlotCode, BasementLevel, SlotType, IsOccupied) VALUES
    -- TẦNG HẦM TÒA B1 (Ruby Suites)
    ('Lot1',  'B1', 'XM-079095001234-59E112345',  'B1-B1-MOTO-01', 'B1', 'Motorbike', 1),
    ('Lot2',  'B1', 'OT-079095001234-51H88866',   'B1-B1-CAR-01',  'B1', 'Car',       1),
    ('Lot3',  'B1', 'XM-079198002345-59F298765',  'B1-B1-MOTO-02', 'B1', 'Motorbike', 1),
    ('Lot4',  'B1', 'OT-079088003456-51K12399',   'B1-B2-CAR-01',  'B2', 'Car',       1),
    ('Lot5',  'B1', 'OT-079092004567-51G77788',   'B1-B2-CAR-02',  'B2', 'Car',       1),
    ('Lot6',  'B1', 'XM-079196005678-59S355544',  'B1-B1-MOTO-03', 'B1', 'Motorbike', 1),
    ('Lot7',  'B1', 'XM-079099006789-59N144433',  'B1-B1-MOTO-04', 'B1', 'Motorbike', 1),
    ('Lot8',  'B1', 'OT-079080004455-51A99911',   'B1-B1-CAR-02',  'B1', 'Car',       1),
    ('Lot9',  'B1', 'XM-079194006677-59X166677',  'B1-B1-MOTO-05', 'B1', 'Motorbike', 1),
    ('Lot10', 'B1', 'OT-079193002233-51K55566',   'B1-B2-CAR-03',  'B2', 'Car',       1),
    ('Lot11', 'B1', 'XM-079089003344-59P233388',  'B1-B1-MOTO-06', 'B1', 'Motorbike', 1),
    ('Lot12', 'B1', 'OT-079197004455-51L22233',   'B1-B1-CAR-03',  'B1', 'Car',       1),
    ('Lot13', 'B1', NULL,                         'B1-B1-MOTO-07', 'B1', 'Motorbike', 0),
    ('Lot14', 'B1', NULL,                         'B1-B2-CAR-04',  'B2', 'Car',       0),

    -- TẦNG HẦM TÒA B3 (Emerald Park)
    ('Lot15', 'B3', 'XM-079090005566-59B188899',  'B3-B1-MOTO-01', 'B1', 'Motorbike', 1),
    ('Lot16', 'B3', 'XM-079192006677-59D277711',  'B3-B1-MOTO-02', 'B1', 'Motorbike', 1),
    ('Lot17', 'B3', NULL,                         'B3-B1-CAR-01',  'B1', 'Car',       0);

-- 9. SERVICE TARIFFS
INSERT INTO ServiceTariffs (Id, ServiceType, TierName, FromUnit, ToUnit, UnitPrice, VatRate, EffectiveDate) VALUES
    ('ST1', 'Electricity',        N'Điện bậc 1 (0-50 kWh)',       0.00,  50.00, 1806.00,    8.00,  '2026-01-01'),
    ('ST2', 'Electricity',        N'Điện bậc 2 (51-100 kWh)',     50.01, 100.00, 1866.00,   8.00,  '2026-01-01'),
    ('ST3', 'Electricity',        N'Điện bậc 3 (101-200 kWh)',    100.01,200.00, 2167.00,   8.00,  '2026-01-01'),
    ('ST4', 'Water',              N'Nước sinh hoạt Bậc 1',        0.00,  10.00,  8500.00,   5.00,  '2026-01-01'),
    ('ST5', 'Water',              N'Nước sinh hoạt Bậc 2',        10.01, 20.00,  11500.00,  5.00,  '2026-01-01'),
    ('ST6', 'BuildingManagement', N'Phí quản lý Căn hộ (m2/tháng)', 0.00, NULL,   18000.00,  10.00, '2026-01-01'),
    ('ST7', 'ParkingFee',         N'Phí gửi Xe máy / tháng',      0.00,  NULL,   120000.00, 10.00, '2026-01-01'),
    ('ST8', 'ParkingFee',         N'Phí gửi Ô tô / tháng',        0.00,  NULL,   1500000.00,10.00, '2026-01-01'),
    ('ST9', 'ParkingFee',         N'Phí gửi Xe đạp điện / tháng', 0.00,  NULL,   80000.00,  10.00, '2026-01-01');

-- 10. UTILITY METERS
INSERT INTO UtilityMeters (Id, ApartmentId, MeterType, MeterSerialNumber, InstallationDate, IsActive) VALUES
    ('Mtr1',  'B1-F01-01', 'Electricity', 'EM-RB0101-01', '2023-12-01', 1),
    ('Mtr2',  'B1-F01-01', 'Water',       'WM-RB0101-01', '2023-12-01', 1),
    ('Mtr3',  'B1-F01-02', 'Electricity', 'EM-RB0102-01', '2023-04-10', 1),
    ('Mtr4',  'B1-F01-02', 'Water',       'WM-RB0102-01', '2023-04-10', 1),
    ('Mtr5',  'B1-F02-01', 'Electricity', 'EM-RB0201-01', '2023-07-15', 1),
    ('Mtr6',  'B1-F02-01', 'Water',       'WM-RB0201-01', '2023-07-15', 1),
    ('Mtr7',  'B1-F02-02', 'Electricity', 'EM-RB0202-01', '2024-01-20', 1),
    ('Mtr8',  'B1-F02-02', 'Water',       'WM-RB0202-01', '2024-01-20', 1),
    ('Mtr9',  'B1-F02-03', 'Electricity', 'EM-RB0203-01', '2024-02-15', 1),
    ('Mtr10', 'B1-F02-03', 'Water',       'WM-RB0203-01', '2024-02-15', 1),
    ('Mtr11', 'B1-F03-01', 'Electricity', 'EM-RB0301-01', '2024-03-01', 1),
    ('Mtr12', 'B1-F03-01', 'Water',       'WM-RB0301-01', '2024-03-01', 1),
    ('Mtr13', 'B1-F03-02', 'Electricity', 'EM-RB0302-01', '2024-03-01', 1),
    ('Mtr14', 'B1-F03-02', 'Water',       'WM-RB0302-01', '2024-03-01', 1),
    ('Mtr15', 'B1-F04-01', 'Electricity', 'EM-RB0401-01', '2024-04-10', 1),
    ('Mtr16', 'B1-F04-01', 'Water',       'WM-RB0401-01', '2024-04-10', 1);

-- 11. UTILITY USAGES
INSERT INTO UtilityUsages (Id, MeterId, BillingMonth, BillingYear, PreviousReading, CurrentReading, CalculatedAmount, ProofImageUrl) VALUES
    ('UU1',  'Mtr1',  8, 2026, 420.00,  690.00,  585000.00,  'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('UU2',  'Mtr2',  8, 2026, 35.00,   52.00,   185000.00,  'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('UU3',  'Mtr3',  8, 2026, 310.00,  530.00,  468000.00,  'http://localhost:5169/storage/meters/m3_0826.jpg'),
    ('UU4',  'Mtr4',  8, 2026, 28.00,   44.00,   164000.00,  'http://localhost:5169/storage/meters/m4_0826.jpg'),
    ('UU5',  'Mtr5',  8, 2026, 310.00,  520.00,  488000.00,  'http://localhost:5169/storage/meters/m5_0826.jpg'),
    ('UU6',  'Mtr6',  8, 2026, 62.00,   78.00,   233000.00,  'http://localhost:5169/storage/meters/m6_0826.jpg'),
    ('UU7',  'Mtr7',  8, 2026, 920.00,  1380.00, 1255340.00, 'http://localhost:5169/storage/meters/m7_0826.jpg'),
    ('UU8',  'Mtr8',  8, 2026, 110.00,  142.00,  501000.00,  'http://localhost:5169/storage/meters/m8_0826.jpg'),
    ('UU9',  'Mtr9',  8, 2026, 200.00,  350.00,  350000.00,  'http://localhost:5169/storage/meters/m9_0826.jpg'),
    ('UU10', 'Mtr10', 8, 2026, 30.00,   45.00,   180000.00,  'http://localhost:5169/storage/meters/m10_0826.jpg'),
    ('UU11', 'Mtr11', 8, 2026, 500.00,  780.00,  690000.00,  'http://localhost:5169/storage/meters/m11_0826.jpg'),
    ('UU12', 'Mtr12', 8, 2026, 75.00,   98.00,   290000.00,  'http://localhost:5169/storage/meters/m12_0826.jpg'),
    ('UU13', 'Mtr13', 8, 2026, 400.00,  620.00,  510000.00,  'http://localhost:5169/storage/meters/m13_0826.jpg'),
    ('UU14', 'Mtr14', 8, 2026, 50.00,   72.00,   270000.00,  'http://localhost:5169/storage/meters/m14_0826.jpg'),
    ('UU15', 'Mtr15', 8, 2026, 350.00,  580.00,  520000.00,  'http://localhost:5169/storage/meters/m15_0826.jpg'),
    ('UU16', 'Mtr16', 8, 2026, 40.00,   62.00,   220000.00,  'http://localhost:5169/storage/meters/m16_0826.jpg');

-- 12. AMENITIES
INSERT INTO Amenities (Id, Name, ImageUrl, MaxCapacity, OpenTime, CloseTime, SlotDurationMinutes, IsActive) VALUES
    ('Amn1', N'Khu Vườn Nướng BBQ Tầng Thượng', 'http://localhost:5169/storage/amenities/bbq.jpg',    20, '16:00:00', '22:00:00', 120, 1),
    ('Amn2', N'Sân Tennis Tiêu Chuẩn Quốc Tế',  'http://localhost:5169/storage/amenities/tennis.jpg', 4,  '06:00:00', '22:00:00', 60,  1),
    ('Amn3', N'Hồ Bơi Vô Cực Khối Aqua',         'http://localhost:5169/storage/amenities/pool.jpg',   50, '05:30:00', '21:00:00', 120, 1),
    ('Amn4', N'Phòng Tập Gym & Cardio',          'http://localhost:5169/storage/amenities/gym.jpg',    30, '05:00:00', '22:30:00', 90,  1),
    ('Amn5', N'Phòng Sinh Hoạt Cộng Đồng',       'http://localhost:5169/storage/amenities/hall.jpg',   60, '08:00:00', '21:00:00', 180, 1),
    ('Amn6', N'Phòng Tập Yoga & Thiền Định',     'http://localhost:5169/storage/amenities/yoga.jpg',   15, '06:00:00', '20:00:00', 60,  1),
    ('Amn7', N'Sân Bóng Rổ Mini Ngoài Trời',     'http://localhost:5169/storage/amenities/basket.jpg', 10, '07:00:00', '21:00:00', 60,  1),
    ('Amn8', N'Khu Vui Chơi Trẻ Em KidZone',     'http://localhost:5169/storage/amenities/kid.jpg',    25, '08:00:00', '20:30:00', 120, 1);

-- 13. AMENITY BOOKINGS
INSERT INTO AmenityBookings (Id, AmenityId, ResidentId, ApartmentId, StartTime, EndTime, NumberOfGuests, Status) VALUES
    ('AB1', 'Amn1', 'Res1',  'B1-F01-01', '2026-09-12 18:00:00', '2026-09-12 20:00:00', 10, 'Confirmed'),
    ('AB2', 'Amn2', 'Res2',  'B1-F01-02', '2026-09-13 07:00:00', '2026-09-13 08:00:00', 2,  'Confirmed'),
    ('AB3', 'Amn1', 'Res3',  'B1-F02-01', '2026-09-14 18:30:00', '2026-09-14 20:30:00', 12, 'Confirmed'),
    ('AB4', 'Amn5', 'Res4',  'B1-F02-02', '2026-09-15 14:00:00', '2026-09-15 17:00:00', 30, 'Confirmed'),
    ('AB5', 'Amn6', 'Res5',  'B1-F02-03', '2026-09-16 06:30:00', '2026-09-16 07:30:00', 5,  'Completed'),
    ('AB6', 'Amn7', 'Res6',  'B1-F03-01', '2026-09-17 17:30:00', '2026-09-17 18:30:00', 6,  'Confirmed'),
    ('AB7', 'Amn2', 'Res7',  'B1-F03-02', '2026-09-18 18:00:00', '2026-09-18 19:00:00', 4,  'Confirmed'),
    ('AB8', 'Amn5', 'Res8',  'B1-F04-01', '2026-09-20 09:00:00', '2026-09-20 12:00:00', 15, 'Cancelled'),
    ('AB9', 'Amn1', 'Res9',  'B1-F04-02', '2026-09-21 18:00:00', '2026-09-21 20:00:00', 8,  'Confirmed'),
    ('AB10','Amn2', 'Res10', 'B1-F05-01', '2026-09-22 06:00:00', '2026-09-22 07:00:00', 2,  'Confirmed');

-- 14. MONTHLY INVOICES
INSERT INTO MonthlyInvoices (Id, ApartmentId, InvoiceCode, BillingMonth, BillingYear, TotalAmount, PaidAmount, DueDate, GracePeriodUntil, Status, ReminderSent, ReminderDate) VALUES
    ('Inv1',  'B1-F01-01', 'INV-202608-RB0101', 8, 2026, 4100000.00, 4100000.00, '2026-09-15', '2026-09-20', 'Paid',          1, '2026-09-12 08:00:00'),
    ('Inv2',  'B1-F01-02', 'INV-202608-RB0102', 8, 2026, 2282000.00, 2282000.00, '2026-09-15', '2026-09-20', 'Paid',          1, '2026-09-12 08:00:00'),
    ('Inv3',  'B1-F01-03', 'INV-202608-RB0103', 8, 2026, 1350000.00, 0.00,       '2026-09-15', '2026-09-20', 'Unpaid',        1, '2026-09-12 08:00:00'),
    ('Inv4',  'B1-F02-01', 'INV-202608-RB0201', 8, 2026, 3634000.00, 3634000.00, '2026-09-15', '2026-09-20', 'Paid',          1, '2026-09-12 08:00:00'),
    ('Inv5',  'B1-F02-02', 'INV-202608-RB0202', 8, 2026, 4866340.00, 2000000.00, '2026-09-15', '2026-09-20', 'PartiallyPaid', 1, '2026-09-12 08:00:00'),
    ('Inv6',  'B1-F02-03', 'INV-202608-RB0203', 8, 2026, 1874000.00, 0.00,       '2026-09-15', '2026-09-20', 'Unpaid',        1, '2026-09-12 08:00:00'),
    ('Inv7',  'B1-F03-01', 'INV-202608-RB0301', 8, 2026, 2756000.00, 0.00,       '2026-08-15', '2026-08-20', 'Overdue',       1, '2026-08-12 08:00:00'),
    ('Inv8',  'B1-F03-02', 'INV-202608-RB0302', 8, 2026, 4170000.00, 0.00,       '2026-08-15', '2026-08-20', 'Overdue',       1, '2026-08-12 08:00:00'),
    ('Inv9',  'B1-F04-01', 'INV-202608-RB0401', 8, 2026, 2300000.00, 2300000.00, '2026-09-15', '2026-09-20', 'Paid',          1, '2026-09-12 08:00:00'),
    ('Inv10', 'B1-F04-02', 'INV-202608-RB0402', 8, 2026, 2150000.00, 2150000.00, '2026-09-15', '2026-09-20', 'Paid',          1, '2026-09-12 08:00:00'),
    ('Inv11', 'B1-F04-03', 'INV-202608-RB0403', 8, 2026, 1710000.00, 0.00,       '2026-09-15', '2026-09-20', 'Unpaid',        0, NULL),
    ('Inv12', 'B1-F05-01', 'INV-202608-RB0501', 8, 2026, 2850000.00, 2850000.00, '2026-09-15', '2026-09-20', 'Paid',          1, '2026-09-12 08:00:00'),
    ('Inv13', 'B1-F05-02', 'INV-202608-RB0502', 8, 2026, 1996000.00, 0.00,       '2026-09-15', '2026-09-20', 'Unpaid',        0, NULL),
    ('Inv14', 'B1-F05-03', 'INV-202608-RB0503', 8, 2026, 3420000.00, 3420000.00, '2026-09-15', '2026-09-20', 'Paid',          1, '2026-09-12 08:00:00'),
    ('Inv15', 'B3-F01-01', 'INV-202608-EM0101', 8, 2026, 2184000.00, 0.00,       '2026-08-15', '2026-08-20', 'Overdue',       1, '2026-08-12 08:00:00'),
    ('Inv16', 'B3-F01-02', 'INV-202608-EM0102', 8, 2026, 1696000.00, 1696000.00, '2026-09-15', '2026-09-20', 'Paid',          1, '2026-09-12 08:00:00');

-- 15. INVOICE DETAILS
INSERT INTO InvoiceDetails (Id, InvoiceId, ItemType, Description, Quantity, UnitPrice, LineTotal) VALUES
    ('ID1',  'Inv1', 'ManagementFee', N'Phí quản lý căn hộ (95 m2)',      95.00,  18000.00,  1710000.00),
    ('ID2',  'Inv1', 'Electricity',   N'Điện sinh hoạt (270 kWh)',        270.00, 2166.67,   585000.00),
    ('ID3',  'Inv1', 'Water',         N'Nước sinh hoạt (17 m3)',          17.00,  10882.35,  185000.00),
    ('ID4',  'Inv1', 'ParkingFee',    N'Phí giữ xe ô tô 51H-888.66',      1.00,   1500000.00,1500000.00),
    ('ID5',  'Inv1', 'ParkingFee',    N'Phí giữ xe máy 59E1-123.45',      1.00,   120000.00, 120000.00),
    ('ID6',  'Inv4', 'ManagementFee', N'Phí quản lý căn hộ (78.5 m2)',    78.50,  18000.00,  1413000.00),
    ('ID7',  'Inv4', 'Electricity',   N'Điện sinh hoạt (210 kWh)',        210.00, 2323.81,   488000.00),
    ('ID8',  'Inv4', 'Water',         N'Nước sinh hoạt (16 m3)',          16.00,  14562.50,  233000.00),
    ('ID9',  'Inv4', 'ParkingFee',    N'Phí đỗ ô tô 51K-123.99',          1.00,   1500000.00,1500000.00),
    ('ID10', 'Inv5', 'ParkingFee',    N'Phí đỗ ô tô 51G-777.88',          1.00,   1500000.00,1500000.00),
    ('ID11', 'Inv8', 'ManagementFee', N'Phí quản lý căn hộ (95 m2)',      95.00,  18000.00,  1710000.00),
    ('ID12', 'Inv8', 'Electricity',   N'Điện sinh hoạt (220 kWh)',        220.00, 2318.18,   510000.00),
    ('ID13', 'Inv8', 'Water',         N'Nước sinh hoạt (22 m3)',          22.00,  12272.73,  270000.00),
    ('ID14', 'Inv8', 'ParkingFee',    N'Phí giữ xe ô tô 51A-999.11',      1.00,   1500000.00,1500000.00),
    ('ID15', 'Inv8', 'ParkingFee',    N'Phí giữ xe máy 59P2-456.78',      1.00,   120000.00,  120000.00);

-- 16. PAYMENTS
INSERT INTO Payments (Id, InvoiceId, TransactionCode, PaymentMethod, Amount, ProofReceiptUrl, PaymentDate, Status, PayerNote) VALUES
    ('Pay1',  'Inv1',  'TXN_VNPAY_082026_001', 'VNPay',        4100000.00, NULL,                                       '2026-09-02 08:30:15', 'Success', N'Nguyen Van An thanh toan phi thang 8'),
    ('Pay2',  'Inv2',  'TXN_MOMO_082026_002',  'MoMo',         2282000.00, NULL,                                       '2026-09-03 14:15:20', 'Success', N'Tran Thi Binh thanh toan can ho RB-0102'),
    ('Pay3',  'Inv4',  'TXN_BANK_082026_003',  'BankTransfer', 3634000.00, 'http://localhost:5169/storage/receipts/rec01.jpg', '2026-09-04 10:05:00', 'Success', N'Le Hoang Cuong chuyen khoan Techcombank'),
    ('Pay4',  'Inv5',  'TXN_CASH_082026_004',  'Cash',         2000000.00, NULL,                                       '2026-09-05 16:45:10', 'Success', N'Pham Minh Dung dong truoc mot phan'),
    ('Pay5',  'Inv1',  'TXN_VNPAY_FAIL_005',   'VNPay',        4100000.00, NULL,                                       '2026-09-01 20:10:00', 'Failed',  N'Giao dich loi the het han muc'),
    ('Pay6',  'Inv3',  'TXN_VNPAY_PEND_006',   'VNPay',        1350000.00, NULL,                                       '2026-09-09 22:00:00', 'Pending', N'Dang cho cong thanh toan phan hoi'),
    ('Pay7',  'Inv9',  'TXN_BANK_082026_007',  'BankTransfer', 2300000.00, 'http://localhost:5169/storage/receipts/rec02.jpg', '2026-09-06 09:12:33', 'Success', N'Bui Thi Mai thanh toan RB-0401'),
    ('Pay8',  'Inv10', 'TXN_MOMO_082026_008',  'MoMo',         2150000.00, NULL,                                       '2026-09-07 11:22:11', 'Success', N'Trinh Ba Phong thanh toan qua vi MoMo'),
    ('Pay9',  'Inv12', 'TXN_VNPAY_082026_009', 'VNPay',        2850000.00, NULL,                                       '2026-09-08 15:30:00', 'Success', N'Dinh Ngoc Anh thanh toan VNPAY'),
    ('Pay10', 'Inv14', 'TXN_BANK_082026_010',  'BankTransfer', 3420000.00, 'http://localhost:5169/storage/receipts/rec03.jpg', '2026-09-08 17:00:00', 'Success', N'Ta Phuong Thao thanh toan chuyen khoan');

-- 17. LATE PAYMENT PENALTIES
INSERT INTO LatePaymentPenalties (Id, InvoiceId, OverdueDays, InterestRate, PenaltyAmount, Reason, IsResolved) VALUES
    ('Pen1', 'Inv7',  26, 0.05, 35828.00, N'Quá hạn thanh toán 26 ngày kỳ 08/2026', 0),
    ('Pen2', 'Inv8',  26, 0.05, 54210.00, N'Quá hạn thanh toán 26 ngày kỳ 08/2026', 0),
    ('Pen3', 'Inv15', 26, 0.05, 28392.00, N'Quá hạn thanh toán 26 ngày kỳ 08/2026', 0),
    ('Pen4', 'Inv5',  10, 0.05, 14331.00, N'Chậm đóng số tiền nợ còn lại', 0),
    ('Pen5', 'Inv6',  3,  0.05, 2811.00,  N'Trễ hạn thanh toán định kỳ', 0),
    ('Pen6', 'Inv7',  15, 0.05, 20670.00, N'Phạt lũy kế kỳ trước', 1),
    ('Pen7', 'Inv8',  30, 0.05, 62550.00, N'Phạt nợ quá hạn 1 tháng', 1),
    ('Pen8', 'Inv1',  2,  0.05, 4100.00,  N'Chậm quyết toán ban đầu', 1);

-- 18. COMPLAINT REQUESTS
INSERT INTO ComplaintRequests (Id, ResidentId, ApartmentId, Category, Title, Content, AttachedImageUrl, ResolvedImageUrl, Status) VALUES
    ('CR1',  'Res1',  'B1-F01-01', 'Sanitation',     N'Hành lang tầng 1 có rác chưa thu gom',    N'Khu vực trước cửa căn hộ còn tồn ứ thùng carton từ tối qua.',   'http://localhost:5169/storage/complaints/cr1.jpg',  NULL,                                       'Pending'),
    ('CR2',  'Res2',  'B1-F01-02', 'Noise',          N'Tiếng ồn từ căn hộ tầng trên ban đêm',    N'Căn hộ tầng trên thường xuyên mở nhạc lớn sau 23h.',             NULL,                                         NULL,                                       'Processing'),
    ('CR3',  'Res3',  'B1-F02-01', 'FacilityDamage', N'Đèn chiếu sáng sảnh tầng 2 bị nhấp nháy', N'Bóng đèn LED sảnh Ruby tầng 2 bị chớp tắt liên tục.',          'http://localhost:5169/storage/complaints/cr3.jpg',  NULL,                                       'Assigned'),
    ('CR4',  'Res4',  'B1-F02-02', 'Security',       N'Kiểm tra camera an ninh tầng hầm B1',     N'Cần trích xuất camera khu vực ô đỗ B1-CAR-03 từ 14h-16h.',       NULL,                                         'http://localhost:5169/storage/complaints/res_cr4.jpg', 'Resolved'),
    ('CR5',  'Res5',  'B1-F02-03', 'Sanitation',     N'Mùi hôi bốc lên từ hố ga ngoài sân',      N'Hố ga khu vực sân chơi trẻ em bốc mùi cần xử lý nạo vét.',       'http://localhost:5169/storage/complaints/cr5.jpg',  NULL,                                       'Pending'),
    ('CR6',  'Res6',  'B1-F03-01', 'FacilityDamage', N'Cửa chống cháy thoát hiểm tầng 3 bị kẹt', N'Tay nắm cửa chống cháy hướng đông khó mở khi thoát hiểm.',      NULL,                                         NULL,                                       'Assigned'),
    ('CR7',  'Res7',  'B1-F03-02', 'Noise',          N'Chó sủa gây ồn ào giờ nghỉ trưa',         N'Căn hộ bên cạnh nuôi thú cưng sủa lớn vào khoảng 12h-13h.',      NULL,                                         NULL,                                       'Closed'),
    ('CR8',  'Res8',  'B1-F04-01', 'Security',       N'Người lạ vào thang máy không quẹt thẻ',   N'Có người lạ đi nhờ cư dân lên các tầng trên không đăng ký.',     NULL,                                         'http://localhost:5169/storage/complaints/res_cr8.jpg', 'Resolved'),
    ('CR9',  'Res9',  'B1-F04-02', 'FacilityDamage', N'Áp lực nước sinh hoạt quá yếu',          N'Vòi sen và bồn rửa tại căn hộ nước chảy rất chậm.',              NULL,                                         NULL,                                       'Pending'),
    ('CR10', 'Res10', 'B1-F05-01', 'Sanitation',     N'Khu tập kết rác tầng 5 bốc mùi',          N'Cần vệ sinh khử mùi phòng chứa rác tầng 5.',                     NULL,                                         NULL,                                       'Processing');

-- 19. ACCOUNTS
INSERT INTO Accounts (Id, ResidentId, Username, PasswordHash, Email, IsActive) VALUES
    ('Acc1',  NULL,    'superadmin',     '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'superadmin@smartbuilding.vn', 1),
    ('Acc2',  NULL,    'bql.manager01',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'manager@smartbuilding.vn',      1),
    ('Acc3',  NULL,    'ketoan.trang',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'trang.ketoan@smartbuilding.vn',1),
    ('Acc4',  NULL,    'kythuat.hung',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'hung.kythuat@smartbuilding.vn', 1),
    ('Acc5',  NULL,    'anninh.tuan',    '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'tuan.anninh@smartbuilding.vn',  1),
    ('Acc6',  NULL,    'letan.mai',      '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'mai.letan@smartbuilding.vn',    1),
    ('Acc7',  NULL,    'vesinh.lan',     '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'lan.vesinh@smartbuilding.vn',   1),
    ('Acc8',  'Res1',  'nguyenvanan',    '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'an.nguyen@gmail.com',          1),
    ('Acc9',  'Res2',  'tranbinh88',     '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'binh.tran@gmail.com',          1),
    ('Acc10', 'Res3',  'lehoangcuong',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'cuong.le@outlook.com',         1),
    ('Acc11', 'Res4',  'dungpham90',     '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'dung.pham@yahoo.com',          1),
    ('Acc12', 'Res5',  'hoangthutrang',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'trang.hoang@gmail.com',        1),
    ('Acc13', 'Res6',  'doquocbao',      '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'bao.do@fpt.edu.vn',           1),
    ('Acc14', 'Res7',  'vuquockhanh',    '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'khanh.vu@techcorp.vn',         1),
    ('Acc15', 'Res8',  'buithimai',      '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'mai.bui@gmail.com',            1);

-- 20. ROLES
INSERT INTO Roles (Id, RoleCode, RoleName, Description) VALUES
    ('R1', 'SuperAdmin',      N'Quản trị viên cấp cao',  N'Toàn quyền cấu hình hệ thống, cơ sở dữ liệu và bảo mật'),
    ('R2', 'BuildingManager', N'Trưởng Ban Quản Lý',    N'Quản lý điều hành vận hành tòa nhà, duyệt đơn từ cư dân'),
    ('R3', 'Accountant',      N'Kế toán trưởng',         N'Quản lý hóa đơn, thu tiền, đối soát và tính phạt trễ hạn'),
    ('R4', 'Technician',      N'Kỹ sư vận hành',         N'Chốt chỉ số điện nước, xử lý khiếu nại hạ tầng kỹ thuật'),
    ('R5', 'SecurityChief',   N'Đội trưởng An ninh',     N'Quản lý bãi đỗ xe, thẻ từ RFID, tuần tra an ninh'),
    ('R6', 'FrontDesk',       N'Lễ tân tòa nhà',         N'Tiếp nhận cư dân, hỗ trợ đăng ký tạm trú, đặt tiện ích'),
    ('R7', 'SanitationLead',  N'Giám sát vệ sinh',       N'Điều phối nhân công dọn dẹp vệ sinh khuôn viên chung'),
    ('R8', 'Resident',        N'Cư dân chính thức',      N'Truy cập ứng dụng cư dân, thanh toán và gửi yêu cầu');

-- 21. USER ROLES
INSERT INTO UserRoles (AccountId, RoleId) VALUES
    ('Acc1',  'R1'),
    ('Acc2',  'R2'),
    ('Acc3',  'R3'),
    ('Acc4',  'R4'),
    ('Acc5',  'R5'),
    ('Acc6',  'R6'),
    ('Acc7',  'R7'),
    ('Acc8',  'R8'),
    ('Acc9',  'R8'),
    ('Acc10', 'R8'),
    ('Acc11', 'R8'),
    ('Acc12', 'R8'),
    ('Acc13', 'R8'),
    ('Acc14', 'R8'),
    ('Acc15', 'R8');

-- 22. AUDIT TRAILS
INSERT INTO AuditTrails (Id, AccountId, ActionType, TableName, RecordId, OldValues, NewValues, IpAddress) VALUES
    ('AT1', 'Acc1', 'INSERT', 'Buildings',       'B1',        NULL, JSON_OBJECT('BuildingCode', 'RUBY-01', 'Name', 'Ruby Suites'), '192.168.1.10'),
    ('AT2', 'Acc2', 'UPDATE', 'Apartments',      'B1-F01-03', JSON_OBJECT('Status', 'Occupied'), JSON_OBJECT('Status', 'Available'), '192.168.1.25'),
    ('AT3', 'Acc3', 'INSERT', 'MonthlyInvoices', 'Inv1',      NULL, JSON_OBJECT('InvoiceCode', 'INV-202608-RB0101', 'TotalAmount', 4100000), '192.168.1.30'),
    ('AT4', 'Acc4', 'INSERT', 'UtilityUsages',   'Mtr1',      NULL, JSON_OBJECT('Previous', 420, 'Current', 690, 'Consumption', 270), '10.0.4.15'),
    ('AT5', 'Acc8', 'LOGIN',  'Accounts',        'Acc8',      NULL, JSON_OBJECT('LoginStatus', 'Success', 'Device', 'Web Browser Chrome'), '118.69.182.45'),
    ('AT6', 'Acc9', 'INSERT', 'Payments',        'Inv2',      NULL, JSON_OBJECT('Method', 'MoMo', 'Amount', 2282000), '113.161.72.18'),
    ('AT7', 'Acc10','INSERT', 'ComplaintRequests','Res3',     NULL, JSON_OBJECT('Category', 'FacilityDamage', 'Title', 'Den chieu sang...'), '171.244.30.99'),
    ('AT8', 'Acc3', 'UPDATE', 'MonthlyInvoices', 'Inv4',      JSON_OBJECT('Status', 'Unpaid'), JSON_OBJECT('Status', 'Paid', 'PaidAmount', 3634000), '192.168.1.30');

-- 23. AMENITY TIME SLOTS
INSERT INTO AmenityTimeSlots (Id, AmenityId, SlotName, StartTime, EndTime, MaxCapacity, IsActive) VALUES
    ('Slot1', 'Amn3', 'Ca sáng bơi tự do',     '06:00:00', '09:00:00', 30, 1),
    ('Slot2', 'Amn3', 'Ca chiều thư giãn',     '16:00:00', '19:00:00', 30, 1),
    ('Slot3', 'Amn3', 'Ca tối ngắm cảnh',      '19:00:00', '21:30:00', 25, 1),
    ('Slot4', 'Amn1', 'Tiệc BBQ trưa',         '11:00:00', '14:00:00', 20, 1),
    ('Slot5', 'Amn1', 'Tiệc BBQ tối gia đình', '17:30:00', '21:30:00', 20, 1),
    ('Slot6', 'Amn4', 'Gym & Yoga sáng sớm',   '05:30:00', '08:30:00', 25, 1),
    ('Slot7', 'Amn4', 'Gym & Fitness chiều',   '17:00:00', '20:30:00', 25, 1),
    ('Slot8', 'Amn2', 'Giao lưu Tennis sáng',  '06:00:00', '09:00:00', 8,  1),
    ('Slot9', 'Amn2', 'Trận đấu Tennis chiều', '16:00:00', '19:00:00', 8,  1);

-- 24. VEHICLE CARDS (THẺ TỪ RFID RA VÀO)
INSERT INTO VehicleCards (Id, CardNumber, VehicleId, CardType, IssueDate, ExpiryDate, Status) VALUES
    ('Card1',  'RFID-MB-001',   'XM-079095001234-59E112345',  'Monthly', '2024-01-15', '2027-01-15', 'Active'),
    ('Card2',  'RFID-CAR-002',  'OT-079095001234-51H88866',   'Monthly', '2024-01-15', '2027-01-15', 'Active'),
    ('Card3',  'RFID-MB-003',   'XM-079198002345-59F298765',  'Monthly', '2024-02-10', '2027-02-10', 'Active'),
    ('Card4',  'RFID-CAR-004',  'OT-079088003456-51K12399',   'Monthly', '2024-02-10', '2027-02-10', 'Active'),
    ('Card5',  'RFID-CAR-005',  'OT-079092004567-51G77788',   'Monthly', '2024-03-01', '2027-03-01', 'Active'),
    ('Card6',  'RFID-MB-006',   'XM-079196005678-59S355544',  'Monthly', '2024-03-01', '2027-03-01', 'Active'),
    ('Card7',  'RFID-MB-007',   'XM-079099006789-59N144433',  'Monthly', '2024-04-12', '2027-04-12', 'Active'),
    ('Card8',  'RFID-CAR-008',  'OT-079080004455-51A99911',   'Monthly', '2024-04-12', '2027-04-12', 'Active'),
    ('Card9',  'RFID-MB-009',   'XM-079194006677-59X166677',  'Monthly', '2024-05-20', '2027-05-20', 'Active'),
    ('Card10', 'RFID-EB-010',   'XEL-079091001122-59MD11122', 'Monthly', '2024-05-20', '2027-05-20', 'Active');

-- 25. TEMPORARY ABSENCES (KHAI BÁO TẠM VẮNG)
INSERT INTO TemporaryAbsences (Id, ResidentId, ApartmentId, StartDate, EndDate, Reason, ContactPhone, Status, ApprovedBy) VALUES
    ('Abs1', 'Res1', 'B1-F01-01', '2026-09-01', '2026-10-15', 'Đi công tác dài ngày tại Hà Nội', '0909500123', 'Approved', 'Acc2'),
    ('Abs2', 'Res3', 'B1-F02-01', '2026-09-10', '2026-10-25', 'Về quê thăm gia đình và nghỉ dưỡng', '0922334455', 'Approved', 'Acc2'),
    ('Abs3', 'Res5', 'B1-F02-03', '2026-10-01', '2026-11-15', 'Du học trao đổi ngắn hạn tại Singapore', '0944556677', 'Pending', NULL),
    ('Abs4', 'Res7', 'B1-F03-02', '2026-11-20', '2027-01-05', 'Chữa bệnh nội trú tại nước ngoài', '0966778899', 'Pending', NULL);

-- 26. COMPLAINT ATTACHMENTS (ẢNH MINH CHỨNG SỰ CỐ)
INSERT INTO ComplaintAttachments (Id, ComplaintId, FileUrl, FileType) VALUES
    ('CA1', 'CR1', 'http://localhost:5169/storage/complaints/cr1.jpg', 'Image'),
    ('CA2', 'CR3', 'http://localhost:5169/storage/complaints/cr3.jpg', 'Image'),
    ('CA3', 'CR4', 'http://localhost:5169/storage/complaints/res_cr4.jpg', 'Image'),
    ('CA4', 'CR5', 'http://localhost:5169/storage/complaints/cr5.jpg', 'Image'),
    ('CA5', 'CR8', 'http://localhost:5169/storage/complaints/res_cr8.jpg', 'Image');

-- 27. COMPLAINT LOGS (NHẬT KÝ TIẾN ĐỘ XỬ LÝ)
INSERT INTO ComplaintLogs (Id, ComplaintId, StaffAccountId, PreviousStatus, NewStatus, Note) VALUES
    ('CL1', 'CR2', 'Acc2', 'Pending',    'Assigned',   'Trưởng BQL đã tiếp nhận và chuyển cho đội An ninh kiểm tra'),
    ('CL2', 'CR2', 'Acc5', 'Assigned',   'Processing', 'Đội an ninh đã lên nhắc nhở căn hộ tầng trên giữ trật tự sau 23h'),
    ('CL3', 'CR3', 'Acc4', 'Pending',    'Assigned',   'Kỹ thuật viên đã tiếp nhận thông tin đèn hành lang tầng 2 nhấp nháy'),
    ('CL4', 'CR4', 'Acc5', 'Processing', 'Resolved',   'Đã trích xuất camera an ninh và bàn giao dữ liệu cho cư dân'),
    ('CL5', 'CR8', 'Acc5', 'Processing', 'Resolved',   'Đã lập biên bản bảo vệ trực sảnh và chấn chỉnh quy trình quẹt thẻ');

-- 28. NOTIFICATIONS (THÔNG BÁO TÒA NHÀ)
INSERT INTO Notifications (Id, BuildingId, Title, Summary, Content, Category, Priority, CreatedBy) VALUES
    ('Noti1', 'B1', 'Bảo trì định kỳ hệ thống thang máy Tòa Ruby', 'Thang máy Ruby P1 sẽ tạm ngưng từ 09:00 - 11:30 sáng thứ 5.', 'Ban Quản Lý thông báo tiến hành kiểm định và bảo dưỡng định kỳ hệ thống cáp thang máy P1 nhằm đảm bảo an toàn tuyệt đối.', 'Maintenance', 'High', 'Acc2'),
    ('Noti2', NULL, 'Thông báo chốt số điện nước kỳ tháng 08/2026', 'Hóa đơn sinh hoạt kỳ tháng 8 đã được cập nhật trên ứng dụng.', 'Kính gửi toàn thể quý cư dân, chỉ số điện nước và cước phí quản lý tháng 8/2026 đã được phát hành. Kính mời quý cư dân thanh toán trước ngày 15/09/2026.', 'FeeNotice', 'Normal', 'Acc3'),
    ('Noti3', 'B1', 'Kế hoạch phun thuốc diệt côn trùng khuôn viên', 'Phun thuốc muỗi các khu vực hành lang và tầng hầm ngày 20/09.', 'Để phòng chống dịch sốt xuất huyết, BQL sẽ phối hợp trung tâm y tế phun khử khuẩn khu vực công cộng từ 22:00 ngày 20/09/2026.', 'General', 'Normal', 'Acc7'),
    ('Noti4', NULL, 'Thông báo diễn tập phòng cháy chữa cháy (PCCC)', 'Diễn tập thoát hiểm và sử dụng bình chữa cháy vào 08:30 Chủ nhật.', 'Nhằm nâng cao kỹ năng an toàn PCCC, BQL phối hợp cùng Cảnh sát PCCC tổ chức buổi diễn tập thực tế tại sân trung tâm. Kính mời cư dân tham gia.', 'Emergency', 'Urgent', 'Acc2'),
    ('Noti5', 'B1', 'Vận hành thẻ xe RFID thông minh tại hầm B1-B2', 'Áp dụng quẹt thẻ tự động nhận diện biển số từ ngày 01/10/2026.', 'Hệ thống barrier tự động tích hợp nhận diện biển số và quẹt thẻ RFID đã hoàn thiện nâng cấp, giúp cư dân di chuyển nhanh chóng, chống ùn tắc.', 'General', 'Normal', 'Acc5');


-- =============================================================================

-- 29. PHÂN CÔNG TÒA NHÀ CHO NHÂN VIÊN BQL & LỊCH HẸN XEM NHÀ (VIEWING REQUESTS)
ALTER TABLE Accounts ADD COLUMN ManagedBuildingId VARCHAR(36) NULL;
UPDATE Accounts SET ManagedBuildingId = 'B1' WHERE Id IN ('Acc2', 'Acc3', 'Acc4', 'Acc5', 'Acc6', 'Acc7');

CREATE TABLE IF NOT EXISTS ViewingRequests (
    Id VARCHAR(36) PRIMARY KEY,
    FullName VARCHAR(100) NOT NULL,
    PhoneNumber VARCHAR(20) NOT NULL,
    Email VARCHAR(100) NULL,
    BuildingId VARCHAR(36) NULL,
    ApartmentNumber VARCHAR(30) NULL,
    PreferredDate VARCHAR(50) NULL,
    Note VARCHAR(500) NULL,
    Status VARCHAR(30) NOT NULL DEFAULT 'Pending',
    CreatedAt DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
);

INSERT IGNORE INTO ViewingRequests (Id, FullName, PhoneNumber, Email, BuildingId, ApartmentNumber, PreferredDate, Note, Status) VALUES
    ('VR-SEED-01', N'Nguyễn Minh Khang', '0909112233', 'khang.nm@gmail.com', 'B2', 'AQUA-0103', '2026-12-12', N'Muốn xem căn 2PN view sông cuối tuần', 'Pending'),
    ('VR-SEED-02', N'Trần Ngọc Thảo', '0918223344', 'thao.tn@gmail.com', 'B4', 'DIAMOND-0201', '2026-12-14', N'Quan tâm thuê dài hạn 2 năm', 'Confirmed'),
    ('VR-SEED-03', N'Lê Hoàng Phúc', '0938445566', 'phuc.lh@gmail.com', 'B1', 'RB-0103', '2026-12-15', N'Đăng ký tham quan nhà mẫu & tiện ích hồ bơi', 'Pending');

-- 30. DỮ LIỆU MẪU ĐẦY ĐỦ CHO 7 TÒA NHÀ B2 -> B8 (GOM NHÓM GỌN GÀNG)
INSERT IGNORE INTO Residents (Id, FullName, IdentityCardNumber, PhoneNumber, Email, DateOfBirth, Gender, AvatarUrl) VALUES
    ('Res_B2_01', N'Nguyễn Minh Khoa', '07909200101', '091201122', 'aqua01@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B2_02', N'Trần Thảo Vy', '07909200201', '092203344', 'aqua02@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B2_03', N'Trịnh Minh Quân', '07909200301', '093205566', 'aqua03@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B2_04', N'Hoàng Mai Lan', '07909200401', '094207788', 'aqua04@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B2_05', N'Đặng Hữu Phước', '07909200501', '095209900', 'aqua05@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B3_01', N'Lê Thành Đạt', '07909300101', '091301122', 'emerald01@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B3_02', N'Phạm Ngọc Hân', '07909300201', '092303344', 'emerald02@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B3_03', N'Nguyễn Tấn Phát', '07909300301', '093305566', 'emerald03@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B3_04', N'Võ Thị Kim Anh', '07909300401', '094307788', 'emerald04@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B3_05', N'Bùi Đức Mạnh', '07909300501', '095309900', 'emerald05@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B4_01', N'Võ Hoàng Nam', '07909400101', '091401122', 'diamond01@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B4_02', N'Đặng Bảo Châu', '07909400201', '092403344', 'diamond02@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B4_03', N'Phạm Gia Bảo', '07909400301', '093405566', 'diamond03@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B4_04', N'Lê Ngọc Diệp', '07909400401', '094407788', 'diamond04@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B4_05', N'Trần Đình Khôi', '07909400501', '095409900', 'diamond05@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B5_01', N'Huỳnh Gia Huy', '07909500101', '091501122', 'sapphire01@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B5_02', N'Bùi Phương Linh', '07909500201', '092503344', 'sapphire02@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B5_03', N'Hồ Quốc Khánh', '07909500301', '093505566', 'sapphire03@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B5_04', N'Đỗ Thảo Nguyên', '07909500401', '094507788', 'sapphire04@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B5_05', N'Vũ Tuấn Anh', '07909500501', '095509900', 'sapphire05@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B6_01', N'Phan Quốc Vinh', '07909600101', '091601122', 'topaz01@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B6_02', N'Đỗ Khánh An', '07909600201', '092603344', 'topaz02@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B6_03', N'Lâm Chí Thiện', '07909600301', '093605566', 'topaz03@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B6_04', N'Ngô Bảo Trân', '07909600401', '094607788', 'topaz04@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B6_05', N'Phan Hoàng Long', '07909600501', '095609900', 'topaz05@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B7_01', N'Ngô Tuấn Kiệt', '07909700101', '091701122', 'opal01@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B7_02', N'Lý Thanh Trúc', '07909700201', '092703344', 'opal02@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B7_03', N'Dương Minh Triết', '07909700301', '093705566', 'opal03@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B7_04', N'Lý Mỹ Duyên', '07909700401', '094707788', 'opal04@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B7_05', N'Huỳnh Tấn Tài', '07909700501', '095709900', 'opal05@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B8_01', N'Dương Hải Đăng', '07909800101', '091801122', 'pearl01@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B8_02', N'Vũ Minh Thư', '07909800201', '092803344', 'pearl02@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B8_03', N'Tạ Quang Huy', '07909800301', '093805566', 'pearl03@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B8_04', N'Nguyễn Hồng Nhung', '07909800401', '094807788', 'pearl04@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg'),
    ('Res_B8_05', N'Đoàn Quốc Trung', '07909800501', '095809900', 'pearl05@gmail.com', '1992-06-15', 'Nam', 'http://localhost:5169/storage/avatars/res1.jpg');

INSERT IGNORE INTO ApartmentHistories (Id, ApartmentId, ResidentId, ContractType, StartDate, EndDate, ContractFileUrl, IsCurrent) VALUES
    ('Hist_B2_1', 'B2-F01-01', 'Res_B2_01', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B2_2', 'B2-F02-01', 'Res_B2_02', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B2_3', 'B2-F01-02', 'Res_B2_03', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B2_4', 'B2-F02-02', 'Res_B2_04', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B2_5', 'B2-F03-01', 'Res_B2_05', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B3_1', 'B3-F01-01', 'Res_B3_01', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B3_2', 'B3-F02-01', 'Res_B3_02', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B3_3', 'B3-F01-02', 'Res_B3_03', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B3_4', 'B3-F02-02', 'Res_B3_04', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B3_5', 'B3-F03-01', 'Res_B3_05', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B4_1', 'B4-F01-01', 'Res_B4_01', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B4_2', 'B4-F02-01', 'Res_B4_02', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B4_3', 'B4-F01-02', 'Res_B4_03', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B4_4', 'B4-F02-02', 'Res_B4_04', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B4_5', 'B4-F03-01', 'Res_B4_05', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B5_1', 'B5-F01-01', 'Res_B5_01', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B5_2', 'B5-F02-01', 'Res_B5_02', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B5_3', 'B5-F01-02', 'Res_B5_03', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B5_4', 'B5-F02-02', 'Res_B5_04', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B5_5', 'B5-F03-01', 'Res_B5_05', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B6_1', 'B6-F01-01', 'Res_B6_01', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B6_2', 'B6-F02-01', 'Res_B6_02', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B6_3', 'B6-F01-02', 'Res_B6_03', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B6_4', 'B6-F02-02', 'Res_B6_04', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B6_5', 'B6-F03-01', 'Res_B6_05', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B7_1', 'B7-F01-01', 'Res_B7_01', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B7_2', 'B7-F02-01', 'Res_B7_02', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B7_3', 'B7-F01-02', 'Res_B7_03', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B7_4', 'B7-F02-02', 'Res_B7_04', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B7_5', 'B7-F03-01', 'Res_B7_05', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B8_1', 'B8-F01-01', 'Res_B8_01', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B8_2', 'B8-F02-01', 'Res_B8_02', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B8_3', 'B8-F01-02', 'Res_B8_03', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B8_4', 'B8-F02-02', 'Res_B8_04', 'Tenant', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1),
    ('Hist_B8_5', 'B8-F03-01', 'Res_B8_05', 'Owner', '2026-01-01', '2028-01-01', 'http://localhost:5169/storage/contracts/c1.pdf', 1);

UPDATE Apartments SET Status = 'Occupied' WHERE Id IN ('B2-F01-01', 'B2-F02-01', 'B2-F01-02', 'B2-F02-02', 'B2-F03-01', 'B3-F01-01', 'B3-F02-01', 'B3-F01-02', 'B3-F02-02', 'B3-F03-01', 'B4-F01-01', 'B4-F02-01', 'B4-F01-02', 'B4-F02-02', 'B4-F03-01', 'B5-F01-01', 'B5-F02-01', 'B5-F01-02', 'B5-F02-02', 'B5-F03-01', 'B6-F01-01', 'B6-F02-01', 'B6-F01-02', 'B6-F02-02', 'B6-F03-01', 'B7-F01-01', 'B7-F02-01', 'B7-F01-02', 'B7-F02-02', 'B7-F03-01', 'B8-F01-01', 'B8-F02-01', 'B8-F01-02', 'B8-F02-02', 'B8-F03-01');

INSERT IGNORE INTO ResidentDocuments (Id, ResidentId, DocumentType, DocumentNumber, IssuedDate, IssuedPlace, AttachmentUrl, VerificationStatus) VALUES
    ('Doc_B2_1_F', 'Res_B2_01', 'CCCD_Front', '07909200101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B2_1_B', 'Res_B2_01', 'CCCD_Back', '07909200101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B2_2_F', 'Res_B2_02', 'CCCD_Front', '07909200201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B2_2_B', 'Res_B2_02', 'CCCD_Back', '07909200201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B2_3_F', 'Res_B2_03', 'CCCD_Front', '07909200301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B2_3_B', 'Res_B2_03', 'CCCD_Back', '07909200301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B2_4_F', 'Res_B2_04', 'CCCD_Front', '07909200401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B2_4_B', 'Res_B2_04', 'CCCD_Back', '07909200401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B2_5_F', 'Res_B2_05', 'CCCD_Front', '07909200501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B2_5_B', 'Res_B2_05', 'CCCD_Back', '07909200501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B3_1_F', 'Res_B3_01', 'CCCD_Front', '07909300101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B3_1_B', 'Res_B3_01', 'CCCD_Back', '07909300101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B3_2_F', 'Res_B3_02', 'CCCD_Front', '07909300201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B3_2_B', 'Res_B3_02', 'CCCD_Back', '07909300201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B3_3_F', 'Res_B3_03', 'CCCD_Front', '07909300301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B3_3_B', 'Res_B3_03', 'CCCD_Back', '07909300301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B3_4_F', 'Res_B3_04', 'CCCD_Front', '07909300401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B3_4_B', 'Res_B3_04', 'CCCD_Back', '07909300401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B3_5_F', 'Res_B3_05', 'CCCD_Front', '07909300501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B3_5_B', 'Res_B3_05', 'CCCD_Back', '07909300501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B4_1_F', 'Res_B4_01', 'CCCD_Front', '07909400101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B4_1_B', 'Res_B4_01', 'CCCD_Back', '07909400101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B4_2_F', 'Res_B4_02', 'CCCD_Front', '07909400201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B4_2_B', 'Res_B4_02', 'CCCD_Back', '07909400201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B4_3_F', 'Res_B4_03', 'CCCD_Front', '07909400301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B4_3_B', 'Res_B4_03', 'CCCD_Back', '07909400301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B4_4_F', 'Res_B4_04', 'CCCD_Front', '07909400401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B4_4_B', 'Res_B4_04', 'CCCD_Back', '07909400401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B4_5_F', 'Res_B4_05', 'CCCD_Front', '07909400501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B4_5_B', 'Res_B4_05', 'CCCD_Back', '07909400501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B5_1_F', 'Res_B5_01', 'CCCD_Front', '07909500101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B5_1_B', 'Res_B5_01', 'CCCD_Back', '07909500101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B5_2_F', 'Res_B5_02', 'CCCD_Front', '07909500201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B5_2_B', 'Res_B5_02', 'CCCD_Back', '07909500201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B5_3_F', 'Res_B5_03', 'CCCD_Front', '07909500301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B5_3_B', 'Res_B5_03', 'CCCD_Back', '07909500301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B5_4_F', 'Res_B5_04', 'CCCD_Front', '07909500401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B5_4_B', 'Res_B5_04', 'CCCD_Back', '07909500401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B5_5_F', 'Res_B5_05', 'CCCD_Front', '07909500501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B5_5_B', 'Res_B5_05', 'CCCD_Back', '07909500501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B6_1_F', 'Res_B6_01', 'CCCD_Front', '07909600101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B6_1_B', 'Res_B6_01', 'CCCD_Back', '07909600101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B6_2_F', 'Res_B6_02', 'CCCD_Front', '07909600201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B6_2_B', 'Res_B6_02', 'CCCD_Back', '07909600201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B6_3_F', 'Res_B6_03', 'CCCD_Front', '07909600301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B6_3_B', 'Res_B6_03', 'CCCD_Back', '07909600301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B6_4_F', 'Res_B6_04', 'CCCD_Front', '07909600401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B6_4_B', 'Res_B6_04', 'CCCD_Back', '07909600401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B6_5_F', 'Res_B6_05', 'CCCD_Front', '07909600501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B6_5_B', 'Res_B6_05', 'CCCD_Back', '07909600501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B7_1_F', 'Res_B7_01', 'CCCD_Front', '07909700101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B7_1_B', 'Res_B7_01', 'CCCD_Back', '07909700101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B7_2_F', 'Res_B7_02', 'CCCD_Front', '07909700201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B7_2_B', 'Res_B7_02', 'CCCD_Back', '07909700201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B7_3_F', 'Res_B7_03', 'CCCD_Front', '07909700301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B7_3_B', 'Res_B7_03', 'CCCD_Back', '07909700301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B7_4_F', 'Res_B7_04', 'CCCD_Front', '07909700401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B7_4_B', 'Res_B7_04', 'CCCD_Back', '07909700401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B7_5_F', 'Res_B7_05', 'CCCD_Front', '07909700501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B7_5_B', 'Res_B7_05', 'CCCD_Back', '07909700501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B8_1_F', 'Res_B8_01', 'CCCD_Front', '07909800101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B8_1_B', 'Res_B8_01', 'CCCD_Back', '07909800101', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B8_2_F', 'Res_B8_02', 'CCCD_Front', '07909800201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B8_2_B', 'Res_B8_02', 'CCCD_Back', '07909800201', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B8_3_F', 'Res_B8_03', 'CCCD_Front', '07909800301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B8_3_B', 'Res_B8_03', 'CCCD_Back', '07909800301', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending'),
    ('Doc_B8_4_F', 'Res_B8_04', 'CCCD_Front', '07909800401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Approved'),
    ('Doc_B8_4_B', 'Res_B8_04', 'CCCD_Back', '07909800401', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Approved'),
    ('Doc_B8_5_F', 'Res_B8_05', 'CCCD_Front', '07909800501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_f.jpg', 'Pending'),
    ('Doc_B8_5_B', 'Res_B8_05', 'CCCD_Back', '07909800501', '2022-05-10', N'Cục CSQLHC về TTXH', 'http://localhost:5169/storage/docs/cccd_01_b.jpg', 'Pending');

INSERT IGNORE INTO Accounts (Id, ResidentId, Username, PasswordHash, Email, IsActive) VALUES
    ('Acc_B2_1', 'Res_B2_01', 'aqua01', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'aqua01@gmail.com', 1),
    ('Acc_B2_2', 'Res_B2_02', 'aqua02', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'aqua02@gmail.com', 1),
    ('Acc_B2_3', 'Res_B2_03', 'aqua03', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'aqua03@gmail.com', 1),
    ('Acc_B2_4', 'Res_B2_04', 'aqua04', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'aqua04@gmail.com', 1),
    ('Acc_B2_5', 'Res_B2_05', 'aqua05', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'aqua05@gmail.com', 1),
    ('Acc_B3_1', 'Res_B3_01', 'emerald01', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'emerald01@gmail.com', 1),
    ('Acc_B3_2', 'Res_B3_02', 'emerald02', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'emerald02@gmail.com', 1),
    ('Acc_B3_3', 'Res_B3_03', 'emerald03', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'emerald03@gmail.com', 1),
    ('Acc_B3_4', 'Res_B3_04', 'emerald04', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'emerald04@gmail.com', 1),
    ('Acc_B3_5', 'Res_B3_05', 'emerald05', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'emerald05@gmail.com', 1),
    ('Acc_B4_1', 'Res_B4_01', 'diamond01', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'diamond01@gmail.com', 1),
    ('Acc_B4_2', 'Res_B4_02', 'diamond02', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'diamond02@gmail.com', 1),
    ('Acc_B4_3', 'Res_B4_03', 'diamond03', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'diamond03@gmail.com', 1),
    ('Acc_B4_4', 'Res_B4_04', 'diamond04', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'diamond04@gmail.com', 1),
    ('Acc_B4_5', 'Res_B4_05', 'diamond05', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'diamond05@gmail.com', 1),
    ('Acc_B5_1', 'Res_B5_01', 'sapphire01', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'sapphire01@gmail.com', 1),
    ('Acc_B5_2', 'Res_B5_02', 'sapphire02', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'sapphire02@gmail.com', 1),
    ('Acc_B5_3', 'Res_B5_03', 'sapphire03', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'sapphire03@gmail.com', 1),
    ('Acc_B5_4', 'Res_B5_04', 'sapphire04', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'sapphire04@gmail.com', 1),
    ('Acc_B5_5', 'Res_B5_05', 'sapphire05', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'sapphire05@gmail.com', 1),
    ('Acc_B6_1', 'Res_B6_01', 'topaz01', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'topaz01@gmail.com', 1),
    ('Acc_B6_2', 'Res_B6_02', 'topaz02', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'topaz02@gmail.com', 1),
    ('Acc_B6_3', 'Res_B6_03', 'topaz03', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'topaz03@gmail.com', 1),
    ('Acc_B6_4', 'Res_B6_04', 'topaz04', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'topaz04@gmail.com', 1),
    ('Acc_B6_5', 'Res_B6_05', 'topaz05', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'topaz05@gmail.com', 1),
    ('Acc_B7_1', 'Res_B7_01', 'opal01', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'opal01@gmail.com', 1),
    ('Acc_B7_2', 'Res_B7_02', 'opal02', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'opal02@gmail.com', 1),
    ('Acc_B7_3', 'Res_B7_03', 'opal03', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'opal03@gmail.com', 1),
    ('Acc_B7_4', 'Res_B7_04', 'opal04', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'opal04@gmail.com', 1),
    ('Acc_B7_5', 'Res_B7_05', 'opal05', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'opal05@gmail.com', 1),
    ('Acc_B8_1', 'Res_B8_01', 'pearl01', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'pearl01@gmail.com', 1),
    ('Acc_B8_2', 'Res_B8_02', 'pearl02', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'pearl02@gmail.com', 1),
    ('Acc_B8_3', 'Res_B8_03', 'pearl03', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'pearl03@gmail.com', 1),
    ('Acc_B8_4', 'Res_B8_04', 'pearl04', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'pearl04@gmail.com', 1),
    ('Acc_B8_5', 'Res_B8_05', 'pearl05', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'pearl05@gmail.com', 1);

INSERT IGNORE INTO UserRoles (AccountId, RoleId) VALUES
    ('Acc_B2_1', 'R8'),
    ('Acc_B2_2', 'R8'),
    ('Acc_B2_3', 'R8'),
    ('Acc_B2_4', 'R8'),
    ('Acc_B2_5', 'R8'),
    ('Acc_B3_1', 'R8'),
    ('Acc_B3_2', 'R8'),
    ('Acc_B3_3', 'R8'),
    ('Acc_B3_4', 'R8'),
    ('Acc_B3_5', 'R8'),
    ('Acc_B4_1', 'R8'),
    ('Acc_B4_2', 'R8'),
    ('Acc_B4_3', 'R8'),
    ('Acc_B4_4', 'R8'),
    ('Acc_B4_5', 'R8'),
    ('Acc_B5_1', 'R8'),
    ('Acc_B5_2', 'R8'),
    ('Acc_B5_3', 'R8'),
    ('Acc_B5_4', 'R8'),
    ('Acc_B5_5', 'R8'),
    ('Acc_B6_1', 'R8'),
    ('Acc_B6_2', 'R8'),
    ('Acc_B6_3', 'R8'),
    ('Acc_B6_4', 'R8'),
    ('Acc_B6_5', 'R8'),
    ('Acc_B7_1', 'R8'),
    ('Acc_B7_2', 'R8'),
    ('Acc_B7_3', 'R8'),
    ('Acc_B7_4', 'R8'),
    ('Acc_B7_5', 'R8'),
    ('Acc_B8_1', 'R8'),
    ('Acc_B8_2', 'R8'),
    ('Acc_B8_3', 'R8'),
    ('Acc_B8_4', 'R8'),
    ('Acc_B8_5', 'R8');

INSERT IGNORE INTO Vehicles (Id, ResidentId, ApartmentId, VehicleType, LicensePlate, RfidCardCode, Brand, RegistrationPaperUrl, VehicleImageUrl, IsActive) VALUES
    ('XM-07909200301-59X220345', 'Res_B2_03', 'B2-F01-02', 'Motorbike', '59X2-20345', 'XM-07909200301-59X220345', 'Honda SH 150i', 'http://localhost:5169/storage/cavet/xm01.jpg', 'http://localhost:5169/storage/vehicles/xm01.jpg', 1),
    ('OT-07909200401-51K20678', 'Res_B2_04', 'B2-F02-02', 'Car', '51K-20678', 'OT-07909200401-51K20678', 'Mazda CX-5', 'http://localhost:5169/storage/cavet/ot01.jpg', 'http://localhost:5169/storage/vehicles/ot01.jpg', 1),
    ('XM-07909200501-59Y120912', 'Res_B2_05', 'B2-F03-01', 'Motorbike', '59Y1-20912', 'XM-07909200501-59Y120912', 'VinFast Klara', 'http://localhost:5169/storage/cavet/xel01.jpg', 'http://localhost:5169/storage/vehicles/xel01.jpg', 1),
    ('XM-07909300301-59X230345', 'Res_B3_03', 'B3-F01-02', 'Motorbike', '59X2-30345', 'XM-07909300301-59X230345', 'Honda SH 150i', 'http://localhost:5169/storage/cavet/xm01.jpg', 'http://localhost:5169/storage/vehicles/xm01.jpg', 1),
    ('OT-07909300401-51K30678', 'Res_B3_04', 'B3-F02-02', 'Car', '51K-30678', 'OT-07909300401-51K30678', 'Mazda CX-5', 'http://localhost:5169/storage/cavet/ot01.jpg', 'http://localhost:5169/storage/vehicles/ot01.jpg', 1),
    ('XM-07909300501-59Y130912', 'Res_B3_05', 'B3-F03-01', 'Motorbike', '59Y1-30912', 'XM-07909300501-59Y130912', 'VinFast Klara', 'http://localhost:5169/storage/cavet/xel01.jpg', 'http://localhost:5169/storage/vehicles/xel01.jpg', 1),
    ('XM-07909400301-59X240345', 'Res_B4_03', 'B4-F01-02', 'Motorbike', '59X2-40345', 'XM-07909400301-59X240345', 'Honda SH 150i', 'http://localhost:5169/storage/cavet/xm01.jpg', 'http://localhost:5169/storage/vehicles/xm01.jpg', 1),
    ('OT-07909400401-51K40678', 'Res_B4_04', 'B4-F02-02', 'Car', '51K-40678', 'OT-07909400401-51K40678', 'Mazda CX-5', 'http://localhost:5169/storage/cavet/ot01.jpg', 'http://localhost:5169/storage/vehicles/ot01.jpg', 1),
    ('XM-07909400501-59Y140912', 'Res_B4_05', 'B4-F03-01', 'Motorbike', '59Y1-40912', 'XM-07909400501-59Y140912', 'VinFast Klara', 'http://localhost:5169/storage/cavet/xel01.jpg', 'http://localhost:5169/storage/vehicles/xel01.jpg', 1),
    ('XM-07909500301-59X250345', 'Res_B5_03', 'B5-F01-02', 'Motorbike', '59X2-50345', 'XM-07909500301-59X250345', 'Honda SH 150i', 'http://localhost:5169/storage/cavet/xm01.jpg', 'http://localhost:5169/storage/vehicles/xm01.jpg', 1),
    ('OT-07909500401-51K50678', 'Res_B5_04', 'B5-F02-02', 'Car', '51K-50678', 'OT-07909500401-51K50678', 'Mazda CX-5', 'http://localhost:5169/storage/cavet/ot01.jpg', 'http://localhost:5169/storage/vehicles/ot01.jpg', 1),
    ('XM-07909500501-59Y150912', 'Res_B5_05', 'B5-F03-01', 'Motorbike', '59Y1-50912', 'XM-07909500501-59Y150912', 'VinFast Klara', 'http://localhost:5169/storage/cavet/xel01.jpg', 'http://localhost:5169/storage/vehicles/xel01.jpg', 1),
    ('XM-07909600301-59X260345', 'Res_B6_03', 'B6-F01-02', 'Motorbike', '59X2-60345', 'XM-07909600301-59X260345', 'Honda SH 150i', 'http://localhost:5169/storage/cavet/xm01.jpg', 'http://localhost:5169/storage/vehicles/xm01.jpg', 1),
    ('OT-07909600401-51K60678', 'Res_B6_04', 'B6-F02-02', 'Car', '51K-60678', 'OT-07909600401-51K60678', 'Mazda CX-5', 'http://localhost:5169/storage/cavet/ot01.jpg', 'http://localhost:5169/storage/vehicles/ot01.jpg', 1),
    ('XM-07909600501-59Y160912', 'Res_B6_05', 'B6-F03-01', 'Motorbike', '59Y1-60912', 'XM-07909600501-59Y160912', 'VinFast Klara', 'http://localhost:5169/storage/cavet/xel01.jpg', 'http://localhost:5169/storage/vehicles/xel01.jpg', 1),
    ('XM-07909700301-59X270345', 'Res_B7_03', 'B7-F01-02', 'Motorbike', '59X2-70345', 'XM-07909700301-59X270345', 'Honda SH 150i', 'http://localhost:5169/storage/cavet/xm01.jpg', 'http://localhost:5169/storage/vehicles/xm01.jpg', 1),
    ('OT-07909700401-51K70678', 'Res_B7_04', 'B7-F02-02', 'Car', '51K-70678', 'OT-07909700401-51K70678', 'Mazda CX-5', 'http://localhost:5169/storage/cavet/ot01.jpg', 'http://localhost:5169/storage/vehicles/ot01.jpg', 1),
    ('XM-07909700501-59Y170912', 'Res_B7_05', 'B7-F03-01', 'Motorbike', '59Y1-70912', 'XM-07909700501-59Y170912', 'VinFast Klara', 'http://localhost:5169/storage/cavet/xel01.jpg', 'http://localhost:5169/storage/vehicles/xel01.jpg', 1),
    ('XM-07909800301-59X280345', 'Res_B8_03', 'B8-F01-02', 'Motorbike', '59X2-80345', 'XM-07909800301-59X280345', 'Honda SH 150i', 'http://localhost:5169/storage/cavet/xm01.jpg', 'http://localhost:5169/storage/vehicles/xm01.jpg', 1),
    ('OT-07909800401-51K80678', 'Res_B8_04', 'B8-F02-02', 'Car', '51K-80678', 'OT-07909800401-51K80678', 'Mazda CX-5', 'http://localhost:5169/storage/cavet/ot01.jpg', 'http://localhost:5169/storage/vehicles/ot01.jpg', 1),
    ('XM-07909800501-59Y180912', 'Res_B8_05', 'B8-F03-01', 'Motorbike', '59Y1-80912', 'XM-07909800501-59Y180912', 'VinFast Klara', 'http://localhost:5169/storage/cavet/xel01.jpg', 'http://localhost:5169/storage/vehicles/xel01.jpg', 1);

-- Bổ sung ô đỗ tầng hầm B1 & B2 cho cả 8 tòa nhà (B1..B8)
INSERT IGNORE INTO ParkingSlots (Id, BuildingId, VehicleId, SlotCode, BasementLevel, SlotType, IsOccupied) VALUES
    -- B1 (Ruby Suites) thêm chỗ trống
    ('Lot_B1_M08', 'B1', NULL, 'B1-B1-MOTO-08', 'B1', 'Motorbike', 0),
    ('Lot_B1_M09', 'B1', NULL, 'B1-B1-MOTO-09', 'B1', 'Motorbike', 0),
    ('Lot_B1_M10', 'B1', NULL, 'B1-B1-MOTO-10', 'B1', 'Motorbike', 0),
    ('Lot_B1_C05', 'B1', NULL, 'B1-B2-CAR-05',  'B2', 'Car',       0),
    ('Lot_B1_C06', 'B1', NULL, 'B1-B2-CAR-06',  'B2', 'Car',       0),
    ('Lot_B1_C07', 'B1', NULL, 'B1-B2-CAR-07',  'B2', 'Car',       0),
    -- B2 (Aqua Premier)
    ('Lot_B2_M01', 'B2', NULL, 'B2-B1-MOTO-01', 'B1', 'Motorbike', 0),
    ('Lot_B2_M02', 'B2', NULL, 'B2-B1-MOTO-02', 'B1', 'Motorbike', 0),
    ('Lot_B2_M03', 'B2', NULL, 'B2-B1-MOTO-03', 'B1', 'Motorbike', 0),
    ('Lot_B2_M04', 'B2', NULL, 'B2-B1-MOTO-04', 'B1', 'Motorbike', 0),
    ('Lot_B2_M05', 'B2', NULL, 'B2-B1-MOTO-05', 'B1', 'Motorbike', 0),
    ('Lot_B2_C01', 'B2', NULL, 'B2-B2-CAR-01',  'B2', 'Car',       0),
    ('Lot_B2_C02', 'B2', NULL, 'B2-B2-CAR-02',  'B2', 'Car',       0),
    ('Lot_B2_C03', 'B2', NULL, 'B2-B2-CAR-03',  'B2', 'Car',       0),
    ('Lot_B2_C04', 'B2', NULL, 'B2-B2-CAR-04',  'B2', 'Car',       0),
    -- B3 (Emerald Park) thêm chỗ trống
    ('Lot_B3_M03', 'B3', NULL, 'B3-B1-MOTO-03', 'B1', 'Motorbike', 0),
    ('Lot_B3_M04', 'B3', NULL, 'B3-B1-MOTO-04', 'B1', 'Motorbike', 0),
    ('Lot_B3_M05', 'B3', NULL, 'B3-B1-MOTO-05', 'B1', 'Motorbike', 0),
    ('Lot_B3_C02', 'B3', NULL, 'B3-B2-CAR-02',  'B2', 'Car',       0),
    ('Lot_B3_C03', 'B3', NULL, 'B3-B2-CAR-03',  'B2', 'Car',       0),
    ('Lot_B3_C04', 'B3', NULL, 'B3-B2-CAR-04',  'B2', 'Car',       0),
    -- B4 (Diamond Tower)
    ('Lot_B4_M01', 'B4', NULL, 'B4-B1-MOTO-01', 'B1', 'Motorbike', 0),
    ('Lot_B4_M02', 'B4', NULL, 'B4-B1-MOTO-02', 'B1', 'Motorbike', 0),
    ('Lot_B4_M03', 'B4', NULL, 'B4-B1-MOTO-03', 'B1', 'Motorbike', 0),
    ('Lot_B4_M04', 'B4', NULL, 'B4-B1-MOTO-04', 'B1', 'Motorbike', 0),
    ('Lot_B4_M05', 'B4', NULL, 'B4-B1-MOTO-05', 'B1', 'Motorbike', 0),
    ('Lot_B4_C01', 'B4', NULL, 'B4-B2-CAR-01',  'B2', 'Car',       0),
    ('Lot_B4_C02', 'B4', NULL, 'B4-B2-CAR-02',  'B2', 'Car',       0),
    ('Lot_B4_C03', 'B4', NULL, 'B4-B2-CAR-03',  'B2', 'Car',       0),
    ('Lot_B4_C04', 'B4', NULL, 'B4-B2-CAR-04',  'B2', 'Car',       0),
    -- B5 (Sapphire Plaza)
    ('Lot_B5_M01', 'B5', NULL, 'B5-B1-MOTO-01', 'B1', 'Motorbike', 0),
    ('Lot_B5_M02', 'B5', NULL, 'B5-B1-MOTO-02', 'B1', 'Motorbike', 0),
    ('Lot_B5_M03', 'B5', NULL, 'B5-B1-MOTO-03', 'B1', 'Motorbike', 0),
    ('Lot_B5_M04', 'B5', NULL, 'B5-B1-MOTO-04', 'B1', 'Motorbike', 0),
    ('Lot_B5_M05', 'B5', NULL, 'B5-B1-MOTO-05', 'B1', 'Motorbike', 0),
    ('Lot_B5_C01', 'B5', NULL, 'B5-B2-CAR-01',  'B2', 'Car',       0),
    ('Lot_B5_C02', 'B5', NULL, 'B5-B2-CAR-02',  'B2', 'Car',       0),
    ('Lot_B5_C03', 'B5', NULL, 'B5-B2-CAR-03',  'B2', 'Car',       0),
    ('Lot_B5_C04', 'B5', NULL, 'B5-B2-CAR-04',  'B2', 'Car',       0),
    -- B6 (Topaz Residence)
    ('Lot_B6_M01', 'B6', NULL, 'B6-B1-MOTO-01', 'B1', 'Motorbike', 0),
    ('Lot_B6_M02', 'B6', NULL, 'B6-B1-MOTO-02', 'B1', 'Motorbike', 0),
    ('Lot_B6_M03', 'B6', NULL, 'B6-B1-MOTO-03', 'B1', 'Motorbike', 0),
    ('Lot_B6_M04', 'B6', NULL, 'B6-B1-MOTO-04', 'B1', 'Motorbike', 0),
    ('Lot_B6_M05', 'B6', NULL, 'B6-B1-MOTO-05', 'B1', 'Motorbike', 0),
    ('Lot_B6_C01', 'B6', NULL, 'B6-B2-CAR-01',  'B2', 'Car',       0),
    ('Lot_B6_C02', 'B6', NULL, 'B6-B2-CAR-02',  'B2', 'Car',       0),
    ('Lot_B6_C03', 'B6', NULL, 'B6-B2-CAR-03',  'B2', 'Car',       0),
    ('Lot_B6_C04', 'B6', NULL, 'B6-B2-CAR-04',  'B2', 'Car',       0),
    -- B7 (Amber Garden)
    ('Lot_B7_M01', 'B7', NULL, 'B7-B1-MOTO-01', 'B1', 'Motorbike', 0),
    ('Lot_B7_M02', 'B7', NULL, 'B7-B1-MOTO-02', 'B1', 'Motorbike', 0),
    ('Lot_B7_M03', 'B7', NULL, 'B7-B1-MOTO-03', 'B1', 'Motorbike', 0),
    ('Lot_B7_M04', 'B7', NULL, 'B7-B1-MOTO-04', 'B1', 'Motorbike', 0),
    ('Lot_B7_M05', 'B7', NULL, 'B7-B1-MOTO-05', 'B1', 'Motorbike', 0),
    ('Lot_B7_C01', 'B7', NULL, 'B7-B2-CAR-01',  'B2', 'Car',       0),
    ('Lot_B7_C02', 'B7', NULL, 'B7-B2-CAR-02',  'B2', 'Car',       0),
    ('Lot_B7_C03', 'B7', NULL, 'B7-B2-CAR-03',  'B2', 'Car',       0),
    ('Lot_B7_C04', 'B7', NULL, 'B7-B2-CAR-04',  'B2', 'Car',       0),
    -- B8 (Pearl Horizon)
    ('Lot_B8_M01', 'B8', NULL, 'B8-B1-MOTO-01', 'B1', 'Motorbike', 0),
    ('Lot_B8_M02', 'B8', NULL, 'B8-B1-MOTO-02', 'B1', 'Motorbike', 0),
    ('Lot_B8_M03', 'B8', NULL, 'B8-B1-MOTO-03', 'B1', 'Motorbike', 0),
    ('Lot_B8_M04', 'B8', NULL, 'B8-B1-MOTO-04', 'B1', 'Motorbike', 0),
    ('Lot_B8_M05', 'B8', NULL, 'B8-B1-MOTO-05', 'B1', 'Motorbike', 0),
    ('Lot_B8_C01', 'B8', NULL, 'B8-B2-CAR-01',  'B2', 'Car',       0),
    ('Lot_B8_C02', 'B8', NULL, 'B8-B2-CAR-02',  'B2', 'Car',       0),
    ('Lot_B8_C03', 'B8', NULL, 'B8-B2-CAR-03',  'B2', 'Car',       0),
    ('Lot_B8_C04', 'B8', NULL, 'B8-B2-CAR-04',  'B2', 'Car',       0);

UPDATE ParkingSlots SET VehicleId = 'XM-07909200301-59X220345', IsOccupied = 1 WHERE BuildingId = 'B2' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'OT-07909200401-51K20678', IsOccupied = 1 WHERE BuildingId = 'B2' AND SlotType = 'Car' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909200501-59Y120912', IsOccupied = 1 WHERE BuildingId = 'B2' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909300301-59X230345', IsOccupied = 1 WHERE BuildingId = 'B3' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'OT-07909300401-51K30678', IsOccupied = 1 WHERE BuildingId = 'B3' AND SlotType = 'Car' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909300501-59Y130912', IsOccupied = 1 WHERE BuildingId = 'B3' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909400301-59X240345', IsOccupied = 1 WHERE BuildingId = 'B4' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'OT-07909400401-51K40678', IsOccupied = 1 WHERE BuildingId = 'B4' AND SlotType = 'Car' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909400501-59Y140912', IsOccupied = 1 WHERE BuildingId = 'B4' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909500301-59X250345', IsOccupied = 1 WHERE BuildingId = 'B5' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'OT-07909500401-51K50678', IsOccupied = 1 WHERE BuildingId = 'B5' AND SlotType = 'Car' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909500501-59Y150912', IsOccupied = 1 WHERE BuildingId = 'B5' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909600301-59X260345', IsOccupied = 1 WHERE BuildingId = 'B6' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'OT-07909600401-51K60678', IsOccupied = 1 WHERE BuildingId = 'B6' AND SlotType = 'Car' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909600501-59Y160912', IsOccupied = 1 WHERE BuildingId = 'B6' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909700301-59X270345', IsOccupied = 1 WHERE BuildingId = 'B7' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'OT-07909700401-51K70678', IsOccupied = 1 WHERE BuildingId = 'B7' AND SlotType = 'Car' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909700501-59Y170912', IsOccupied = 1 WHERE BuildingId = 'B7' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909800301-59X280345', IsOccupied = 1 WHERE BuildingId = 'B8' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'OT-07909800401-51K80678', IsOccupied = 1 WHERE BuildingId = 'B8' AND SlotType = 'Car' AND IsOccupied = 0 LIMIT 1;
UPDATE ParkingSlots SET VehicleId = 'XM-07909800501-59Y180912', IsOccupied = 1 WHERE BuildingId = 'B8' AND SlotType = 'Motorbike' AND IsOccupied = 0 LIMIT 1;

INSERT IGNORE INTO UtilityMeters (Id, ApartmentId, MeterType, MeterSerialNumber, InstallationDate, IsActive) VALUES
    ('M_B2_1_E', 'B2-F01-01', 'Electricity', 'ELEC-AQUA-0101', '2025-12-01', 1),
    ('M_B2_1_W', 'B2-F01-01', 'Water', 'WATER-AQUA-0101', '2025-12-01', 1),
    ('M_B2_2_E', 'B2-F02-01', 'Electricity', 'ELEC-AQUA-0201', '2025-12-01', 1),
    ('M_B2_2_W', 'B2-F02-01', 'Water', 'WATER-AQUA-0201', '2025-12-01', 1),
    ('M_B2_3_E', 'B2-F01-02', 'Electricity', 'ELEC-AQUA-0102', '2025-12-01', 1),
    ('M_B2_3_W', 'B2-F01-02', 'Water', 'WATER-AQUA-0102', '2025-12-01', 1),
    ('M_B2_4_E', 'B2-F02-02', 'Electricity', 'ELEC-AQUA-0202', '2025-12-01', 1),
    ('M_B2_4_W', 'B2-F02-02', 'Water', 'WATER-AQUA-0202', '2025-12-01', 1),
    ('M_B2_5_E', 'B2-F03-01', 'Electricity', 'ELEC-AQUA-0301', '2025-12-01', 1),
    ('M_B2_5_W', 'B2-F03-01', 'Water', 'WATER-AQUA-0301', '2025-12-01', 1),
    ('M_B3_1_E', 'B3-F01-01', 'Electricity', 'ELEC-EMERALD-0101', '2025-12-01', 1),
    ('M_B3_1_W', 'B3-F01-01', 'Water', 'WATER-EMERALD-0101', '2025-12-01', 1),
    ('M_B3_2_E', 'B3-F02-01', 'Electricity', 'ELEC-EMERALD-0201', '2025-12-01', 1),
    ('M_B3_2_W', 'B3-F02-01', 'Water', 'WATER-EMERALD-0201', '2025-12-01', 1),
    ('M_B3_3_E', 'B3-F01-02', 'Electricity', 'ELEC-EMERALD-0102', '2025-12-01', 1),
    ('M_B3_3_W', 'B3-F01-02', 'Water', 'WATER-EMERALD-0102', '2025-12-01', 1),
    ('M_B3_4_E', 'B3-F02-02', 'Electricity', 'ELEC-EMERALD-0202', '2025-12-01', 1),
    ('M_B3_4_W', 'B3-F02-02', 'Water', 'WATER-EMERALD-0202', '2025-12-01', 1),
    ('M_B3_5_E', 'B3-F03-01', 'Electricity', 'ELEC-EMERALD-0301', '2025-12-01', 1),
    ('M_B3_5_W', 'B3-F03-01', 'Water', 'WATER-EMERALD-0301', '2025-12-01', 1),
    ('M_B4_1_E', 'B4-F01-01', 'Electricity', 'ELEC-DIAMOND-0101', '2025-12-01', 1),
    ('M_B4_1_W', 'B4-F01-01', 'Water', 'WATER-DIAMOND-0101', '2025-12-01', 1),
    ('M_B4_2_E', 'B4-F02-01', 'Electricity', 'ELEC-DIAMOND-0201', '2025-12-01', 1),
    ('M_B4_2_W', 'B4-F02-01', 'Water', 'WATER-DIAMOND-0201', '2025-12-01', 1),
    ('M_B4_3_E', 'B4-F01-02', 'Electricity', 'ELEC-DIAMOND-0102', '2025-12-01', 1),
    ('M_B4_3_W', 'B4-F01-02', 'Water', 'WATER-DIAMOND-0102', '2025-12-01', 1),
    ('M_B4_4_E', 'B4-F02-02', 'Electricity', 'ELEC-DIAMOND-0202', '2025-12-01', 1),
    ('M_B4_4_W', 'B4-F02-02', 'Water', 'WATER-DIAMOND-0202', '2025-12-01', 1),
    ('M_B4_5_E', 'B4-F03-01', 'Electricity', 'ELEC-DIAMOND-0301', '2025-12-01', 1),
    ('M_B4_5_W', 'B4-F03-01', 'Water', 'WATER-DIAMOND-0301', '2025-12-01', 1),
    ('M_B5_1_E', 'B5-F01-01', 'Electricity', 'ELEC-SAPPHIRE-0101', '2025-12-01', 1),
    ('M_B5_1_W', 'B5-F01-01', 'Water', 'WATER-SAPPHIRE-0101', '2025-12-01', 1),
    ('M_B5_2_E', 'B5-F02-01', 'Electricity', 'ELEC-SAPPHIRE-0201', '2025-12-01', 1),
    ('M_B5_2_W', 'B5-F02-01', 'Water', 'WATER-SAPPHIRE-0201', '2025-12-01', 1),
    ('M_B5_3_E', 'B5-F01-02', 'Electricity', 'ELEC-SAPPHIRE-0102', '2025-12-01', 1),
    ('M_B5_3_W', 'B5-F01-02', 'Water', 'WATER-SAPPHIRE-0102', '2025-12-01', 1),
    ('M_B5_4_E', 'B5-F02-02', 'Electricity', 'ELEC-SAPPHIRE-0202', '2025-12-01', 1),
    ('M_B5_4_W', 'B5-F02-02', 'Water', 'WATER-SAPPHIRE-0202', '2025-12-01', 1),
    ('M_B5_5_E', 'B5-F03-01', 'Electricity', 'ELEC-SAPPHIRE-0301', '2025-12-01', 1),
    ('M_B5_5_W', 'B5-F03-01', 'Water', 'WATER-SAPPHIRE-0301', '2025-12-01', 1),
    ('M_B6_1_E', 'B6-F01-01', 'Electricity', 'ELEC-TOPAZ-0101', '2025-12-01', 1),
    ('M_B6_1_W', 'B6-F01-01', 'Water', 'WATER-TOPAZ-0101', '2025-12-01', 1),
    ('M_B6_2_E', 'B6-F02-01', 'Electricity', 'ELEC-TOPAZ-0201', '2025-12-01', 1),
    ('M_B6_2_W', 'B6-F02-01', 'Water', 'WATER-TOPAZ-0201', '2025-12-01', 1),
    ('M_B6_3_E', 'B6-F01-02', 'Electricity', 'ELEC-TOPAZ-0102', '2025-12-01', 1),
    ('M_B6_3_W', 'B6-F01-02', 'Water', 'WATER-TOPAZ-0102', '2025-12-01', 1),
    ('M_B6_4_E', 'B6-F02-02', 'Electricity', 'ELEC-TOPAZ-0202', '2025-12-01', 1),
    ('M_B6_4_W', 'B6-F02-02', 'Water', 'WATER-TOPAZ-0202', '2025-12-01', 1),
    ('M_B6_5_E', 'B6-F03-01', 'Electricity', 'ELEC-TOPAZ-0301', '2025-12-01', 1),
    ('M_B6_5_W', 'B6-F03-01', 'Water', 'WATER-TOPAZ-0301', '2025-12-01', 1),
    ('M_B7_1_E', 'B7-F01-01', 'Electricity', 'ELEC-OPAL-0101', '2025-12-01', 1),
    ('M_B7_1_W', 'B7-F01-01', 'Water', 'WATER-OPAL-0101', '2025-12-01', 1),
    ('M_B7_2_E', 'B7-F02-01', 'Electricity', 'ELEC-OPAL-0201', '2025-12-01', 1),
    ('M_B7_2_W', 'B7-F02-01', 'Water', 'WATER-OPAL-0201', '2025-12-01', 1),
    ('M_B7_3_E', 'B7-F01-02', 'Electricity', 'ELEC-OPAL-0102', '2025-12-01', 1),
    ('M_B7_3_W', 'B7-F01-02', 'Water', 'WATER-OPAL-0102', '2025-12-01', 1),
    ('M_B7_4_E', 'B7-F02-02', 'Electricity', 'ELEC-OPAL-0202', '2025-12-01', 1),
    ('M_B7_4_W', 'B7-F02-02', 'Water', 'WATER-OPAL-0202', '2025-12-01', 1),
    ('M_B7_5_E', 'B7-F03-01', 'Electricity', 'ELEC-OPAL-0301', '2025-12-01', 1),
    ('M_B7_5_W', 'B7-F03-01', 'Water', 'WATER-OPAL-0301', '2025-12-01', 1),
    ('M_B8_1_E', 'B8-F01-01', 'Electricity', 'ELEC-PEARL-0101', '2025-12-01', 1),
    ('M_B8_1_W', 'B8-F01-01', 'Water', 'WATER-PEARL-0101', '2025-12-01', 1),
    ('M_B8_2_E', 'B8-F02-01', 'Electricity', 'ELEC-PEARL-0201', '2025-12-01', 1),
    ('M_B8_2_W', 'B8-F02-01', 'Water', 'WATER-PEARL-0201', '2025-12-01', 1),
    ('M_B8_3_E', 'B8-F01-02', 'Electricity', 'ELEC-PEARL-0102', '2025-12-01', 1),
    ('M_B8_3_W', 'B8-F01-02', 'Water', 'WATER-PEARL-0102', '2025-12-01', 1),
    ('M_B8_4_E', 'B8-F02-02', 'Electricity', 'ELEC-PEARL-0202', '2025-12-01', 1),
    ('M_B8_4_W', 'B8-F02-02', 'Water', 'WATER-PEARL-0202', '2025-12-01', 1),
    ('M_B8_5_E', 'B8-F03-01', 'Electricity', 'ELEC-PEARL-0301', '2025-12-01', 1),
    ('M_B8_5_W', 'B8-F03-01', 'Water', 'WATER-PEARL-0301', '2025-12-01', 1);

INSERT IGNORE INTO UtilityUsages (Id, MeterId, BillingMonth, BillingYear, PreviousReading, CurrentReading, CalculatedAmount, ProofImageUrl) VALUES
    ('Usage9_B2_1_E', 'M_B2_1_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B2_1_W', 'M_B2_1_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B2_2_E', 'M_B2_2_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B2_2_W', 'M_B2_2_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B2_3_E', 'M_B2_3_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B2_3_W', 'M_B2_3_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B2_4_E', 'M_B2_4_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B2_4_W', 'M_B2_4_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B2_5_E', 'M_B2_5_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B2_5_W', 'M_B2_5_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B3_1_E', 'M_B3_1_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B3_1_W', 'M_B3_1_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B3_2_E', 'M_B3_2_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B3_2_W', 'M_B3_2_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B3_3_E', 'M_B3_3_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B3_3_W', 'M_B3_3_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B3_4_E', 'M_B3_4_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B3_4_W', 'M_B3_4_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B3_5_E', 'M_B3_5_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B3_5_W', 'M_B3_5_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B4_1_E', 'M_B4_1_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B4_1_W', 'M_B4_1_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B4_2_E', 'M_B4_2_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B4_2_W', 'M_B4_2_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B4_3_E', 'M_B4_3_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B4_3_W', 'M_B4_3_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B4_4_E', 'M_B4_4_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B4_4_W', 'M_B4_4_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B4_5_E', 'M_B4_5_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B4_5_W', 'M_B4_5_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B5_1_E', 'M_B5_1_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B5_1_W', 'M_B5_1_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B5_2_E', 'M_B5_2_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B5_2_W', 'M_B5_2_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B5_3_E', 'M_B5_3_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B5_3_W', 'M_B5_3_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B5_4_E', 'M_B5_4_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B5_4_W', 'M_B5_4_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B5_5_E', 'M_B5_5_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B5_5_W', 'M_B5_5_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B6_1_E', 'M_B6_1_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B6_1_W', 'M_B6_1_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B6_2_E', 'M_B6_2_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B6_2_W', 'M_B6_2_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B6_3_E', 'M_B6_3_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B6_3_W', 'M_B6_3_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B6_4_E', 'M_B6_4_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B6_4_W', 'M_B6_4_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B6_5_E', 'M_B6_5_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B6_5_W', 'M_B6_5_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B7_1_E', 'M_B7_1_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B7_1_W', 'M_B7_1_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B7_2_E', 'M_B7_2_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B7_2_W', 'M_B7_2_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B7_3_E', 'M_B7_3_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B7_3_W', 'M_B7_3_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B7_4_E', 'M_B7_4_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B7_4_W', 'M_B7_4_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B7_5_E', 'M_B7_5_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B7_5_W', 'M_B7_5_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B8_1_E', 'M_B8_1_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B8_1_W', 'M_B8_1_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B8_2_E', 'M_B8_2_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B8_2_W', 'M_B8_2_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B8_3_E', 'M_B8_3_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B8_3_W', 'M_B8_3_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B8_4_E', 'M_B8_4_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B8_4_W', 'M_B8_4_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg'),
    ('Usage9_B8_5_E', 'M_B8_5_E', 9, 2026, 400, 550, 325000, 'http://localhost:5169/storage/meters/m1_0826.jpg'),
    ('Usage9_B8_5_W', 'M_B8_5_W', 9, 2026, 30, 44, 112000, 'http://localhost:5169/storage/meters/m2_0826.jpg');

INSERT IGNORE INTO MonthlyInvoices (Id, ApartmentId, InvoiceCode, BillingMonth, BillingYear, TotalAmount, PaidAmount, DueDate, GracePeriodUntil, Status) VALUES
    ('INV_B2_1', 'B2-F01-01', 'HD-0926-AQUA-0101', 9, 2026, 2600000, 2600000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B2_2', 'B2-F02-01', 'HD-0926-AQUA-0201', 9, 2026, 2750000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B2_3', 'B2-F01-02', 'HD-0926-AQUA-0102', 9, 2026, 2900000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B2_4', 'B2-F02-02', 'HD-0926-AQUA-0202', 9, 2026, 3050000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B2_5', 'B2-F03-01', 'HD-0926-AQUA-0301', 9, 2026, 3200000, 3200000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B3_1', 'B3-F01-01', 'HD-0926-EMERALD-0101', 9, 2026, 2720000, 2720000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B3_2', 'B3-F02-01', 'HD-0926-EMERALD-0201', 9, 2026, 2870000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B3_3', 'B3-F01-02', 'HD-0926-EMERALD-0102', 9, 2026, 3020000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B3_4', 'B3-F02-02', 'HD-0926-EMERALD-0202', 9, 2026, 3170000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B3_5', 'B3-F03-01', 'HD-0926-EMERALD-0301', 9, 2026, 3320000, 3320000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B4_1', 'B4-F01-01', 'HD-0926-DIAMOND-0101', 9, 2026, 2840000, 2840000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B4_2', 'B4-F02-01', 'HD-0926-DIAMOND-0201', 9, 2026, 2990000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B4_3', 'B4-F01-02', 'HD-0926-DIAMOND-0102', 9, 2026, 3140000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B4_4', 'B4-F02-02', 'HD-0926-DIAMOND-0202', 9, 2026, 3290000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B4_5', 'B4-F03-01', 'HD-0926-DIAMOND-0301', 9, 2026, 3440000, 3440000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B5_1', 'B5-F01-01', 'HD-0926-SAPPHIRE-0101', 9, 2026, 2960000, 2960000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B5_2', 'B5-F02-01', 'HD-0926-SAPPHIRE-0201', 9, 2026, 3110000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B5_3', 'B5-F01-02', 'HD-0926-SAPPHIRE-0102', 9, 2026, 3260000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B5_4', 'B5-F02-02', 'HD-0926-SAPPHIRE-0202', 9, 2026, 3410000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B5_5', 'B5-F03-01', 'HD-0926-SAPPHIRE-0301', 9, 2026, 3560000, 3560000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B6_1', 'B6-F01-01', 'HD-0926-TOPAZ-0101', 9, 2026, 3080000, 3080000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B6_2', 'B6-F02-01', 'HD-0926-TOPAZ-0201', 9, 2026, 3230000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B6_3', 'B6-F01-02', 'HD-0926-TOPAZ-0102', 9, 2026, 3380000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B6_4', 'B6-F02-02', 'HD-0926-TOPAZ-0202', 9, 2026, 3530000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B6_5', 'B6-F03-01', 'HD-0926-TOPAZ-0301', 9, 2026, 3680000, 3680000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B7_1', 'B7-F01-01', 'HD-0926-OPAL-0101', 9, 2026, 3200000, 3200000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B7_2', 'B7-F02-01', 'HD-0926-OPAL-0201', 9, 2026, 3350000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B7_3', 'B7-F01-02', 'HD-0926-OPAL-0102', 9, 2026, 3500000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B7_4', 'B7-F02-02', 'HD-0926-OPAL-0202', 9, 2026, 3650000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B7_5', 'B7-F03-01', 'HD-0926-OPAL-0301', 9, 2026, 3800000, 3800000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B8_1', 'B8-F01-01', 'HD-0926-PEARL-0101', 9, 2026, 3320000, 3320000, '2026-09-25', '2026-09-30', 'Paid'),
    ('INV_B8_2', 'B8-F02-01', 'HD-0926-PEARL-0201', 9, 2026, 3470000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B8_3', 'B8-F01-02', 'HD-0926-PEARL-0102', 9, 2026, 3620000, 0, '2026-09-25', '2026-09-30', 'Overdue'),
    ('INV_B8_4', 'B8-F02-02', 'HD-0926-PEARL-0202', 9, 2026, 3770000, 0, '2026-09-25', '2026-09-30', 'Unpaid'),
    ('INV_B8_5', 'B8-F03-01', 'HD-0926-PEARL-0301', 9, 2026, 3920000, 3920000, '2026-09-25', '2026-09-30', 'Paid');

INSERT IGNORE INTO InvoiceDetails (Id, InvoiceId, ItemType, Description, Quantity, UnitPrice, LineTotal) VALUES
    ('Det_B2_1_1', 'INV_B2_1', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B2_1_2', 'INV_B2_1', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B2_1_3', 'INV_B2_1', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B2_2_1', 'INV_B2_2', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B2_2_2', 'INV_B2_2', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B2_2_3', 'INV_B2_2', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B2_3_1', 'INV_B2_3', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B2_3_2', 'INV_B2_3', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B2_3_3', 'INV_B2_3', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B2_4_1', 'INV_B2_4', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B2_4_2', 'INV_B2_4', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B2_4_3', 'INV_B2_4', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B2_5_1', 'INV_B2_5', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B2_5_2', 'INV_B2_5', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B2_5_3', 'INV_B2_5', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B3_1_1', 'INV_B3_1', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B3_1_2', 'INV_B3_1', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B3_1_3', 'INV_B3_1', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B3_2_1', 'INV_B3_2', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B3_2_2', 'INV_B3_2', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B3_2_3', 'INV_B3_2', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B3_3_1', 'INV_B3_3', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B3_3_2', 'INV_B3_3', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B3_3_3', 'INV_B3_3', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B3_4_1', 'INV_B3_4', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B3_4_2', 'INV_B3_4', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B3_4_3', 'INV_B3_4', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B3_5_1', 'INV_B3_5', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B3_5_2', 'INV_B3_5', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B3_5_3', 'INV_B3_5', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B4_1_1', 'INV_B4_1', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B4_1_2', 'INV_B4_1', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B4_1_3', 'INV_B4_1', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B4_2_1', 'INV_B4_2', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B4_2_2', 'INV_B4_2', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B4_2_3', 'INV_B4_2', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B4_3_1', 'INV_B4_3', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B4_3_2', 'INV_B4_3', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B4_3_3', 'INV_B4_3', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B4_4_1', 'INV_B4_4', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B4_4_2', 'INV_B4_4', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B4_4_3', 'INV_B4_4', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B4_5_1', 'INV_B4_5', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B4_5_2', 'INV_B4_5', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B4_5_3', 'INV_B4_5', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B5_1_1', 'INV_B5_1', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B5_1_2', 'INV_B5_1', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B5_1_3', 'INV_B5_1', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B5_2_1', 'INV_B5_2', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B5_2_2', 'INV_B5_2', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B5_2_3', 'INV_B5_2', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B5_3_1', 'INV_B5_3', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B5_3_2', 'INV_B5_3', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B5_3_3', 'INV_B5_3', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B5_4_1', 'INV_B5_4', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B5_4_2', 'INV_B5_4', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B5_4_3', 'INV_B5_4', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B5_5_1', 'INV_B5_5', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B5_5_2', 'INV_B5_5', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B5_5_3', 'INV_B5_5', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B6_1_1', 'INV_B6_1', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B6_1_2', 'INV_B6_1', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B6_1_3', 'INV_B6_1', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B6_2_1', 'INV_B6_2', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B6_2_2', 'INV_B6_2', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B6_2_3', 'INV_B6_2', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B6_3_1', 'INV_B6_3', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B6_3_2', 'INV_B6_3', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B6_3_3', 'INV_B6_3', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B6_4_1', 'INV_B6_4', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B6_4_2', 'INV_B6_4', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B6_4_3', 'INV_B6_4', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B6_5_1', 'INV_B6_5', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B6_5_2', 'INV_B6_5', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B6_5_3', 'INV_B6_5', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B7_1_1', 'INV_B7_1', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B7_1_2', 'INV_B7_1', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B7_1_3', 'INV_B7_1', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B7_2_1', 'INV_B7_2', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B7_2_2', 'INV_B7_2', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B7_2_3', 'INV_B7_2', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B7_3_1', 'INV_B7_3', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B7_3_2', 'INV_B7_3', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B7_3_3', 'INV_B7_3', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B7_4_1', 'INV_B7_4', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B7_4_2', 'INV_B7_4', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B7_4_3', 'INV_B7_4', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B7_5_1', 'INV_B7_5', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B7_5_2', 'INV_B7_5', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B7_5_3', 'INV_B7_5', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B8_1_1', 'INV_B8_1', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B8_1_2', 'INV_B8_1', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B8_1_3', 'INV_B8_1', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B8_2_1', 'INV_B8_2', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B8_2_2', 'INV_B8_2', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B8_2_3', 'INV_B8_2', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B8_3_1', 'INV_B8_3', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B8_3_2', 'INV_B8_3', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B8_3_3', 'INV_B8_3', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B8_4_1', 'INV_B8_4', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B8_4_2', 'INV_B8_4', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B8_4_3', 'INV_B8_4', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000),
    ('Det_B8_5_1', 'INV_B8_5', 'ManagementFee', N'Phí quản lý vận hành', 90, 18000, 1620000),
    ('Det_B8_5_2', 'INV_B8_5', 'Electricity', N'Tiền điện sinh hoạt', 150, 2167, 325000),
    ('Det_B8_5_3', 'INV_B8_5', 'Water', N'Tiền nước sinh hoạt', 14, 8000, 112000);

INSERT IGNORE INTO Payments (Id, InvoiceId, TransactionCode, PaymentMethod, Amount, ProofReceiptUrl, Status, PayerNote) VALUES
    ('Pay_B2_1', 'INV_B2_1', 'VCB-AQUA-0101-0926', 'BankTransfer', 2600000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B2_2', 'INV_B2_2', 'UNC-AQUA-0201-0926', 'BankTransfer', 2750000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B2_4', 'INV_B2_4', 'UNC-AQUA-0202-0926', 'BankTransfer', 3050000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B2_5', 'INV_B2_5', 'VCB-AQUA-0301-0926', 'BankTransfer', 3200000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B3_1', 'INV_B3_1', 'VCB-EMERALD-0101-0926', 'BankTransfer', 2720000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B3_4', 'INV_B3_4', 'UNC-EMERALD-0202-0926', 'BankTransfer', 3170000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B3_5', 'INV_B3_5', 'VCB-EMERALD-0301-0926', 'BankTransfer', 3320000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B4_1', 'INV_B4_1', 'VCB-DIAMOND-0101-0926', 'BankTransfer', 2840000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B4_2', 'INV_B4_2', 'UNC-DIAMOND-0201-0926', 'BankTransfer', 2990000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B4_4', 'INV_B4_4', 'UNC-DIAMOND-0202-0926', 'BankTransfer', 3290000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B4_5', 'INV_B4_5', 'VCB-DIAMOND-0301-0926', 'BankTransfer', 3440000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B5_1', 'INV_B5_1', 'VCB-SAPPHIRE-0101-0926', 'BankTransfer', 2960000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B5_4', 'INV_B5_4', 'UNC-SAPPHIRE-0202-0926', 'BankTransfer', 3410000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B5_5', 'INV_B5_5', 'VCB-SAPPHIRE-0301-0926', 'BankTransfer', 3560000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B6_1', 'INV_B6_1', 'VCB-TOPAZ-0101-0926', 'BankTransfer', 3080000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B6_2', 'INV_B6_2', 'UNC-TOPAZ-0201-0926', 'BankTransfer', 3230000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B6_4', 'INV_B6_4', 'UNC-TOPAZ-0202-0926', 'BankTransfer', 3530000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B6_5', 'INV_B6_5', 'VCB-TOPAZ-0301-0926', 'BankTransfer', 3680000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B7_1', 'INV_B7_1', 'VCB-OPAL-0101-0926', 'BankTransfer', 3200000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B7_4', 'INV_B7_4', 'UNC-OPAL-0202-0926', 'BankTransfer', 3650000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B7_5', 'INV_B7_5', 'VCB-OPAL-0301-0926', 'BankTransfer', 3800000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B8_1', 'INV_B8_1', 'VCB-PEARL-0101-0926', 'BankTransfer', 3320000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR'),
    ('Pay_B8_2', 'INV_B8_2', 'UNC-PEARL-0201-0926', 'BankTransfer', 3470000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B8_4', 'INV_B8_4', 'UNC-PEARL-0202-0926', 'BankTransfer', 3770000, 'http://localhost:5169/storage/receipts/rec02.jpg', 'Pending', N'Chờ kế toán duyệt UNC'),
    ('Pay_B8_5', 'INV_B8_5', 'VCB-PEARL-0301-0926', 'BankTransfer', 3920000, 'http://localhost:5169/storage/receipts/rec01.jpg', 'Success', N'Chuyển khoản VietQR');

INSERT IGNORE INTO LatePaymentPenalties (Id, InvoiceId, OverdueDays, InterestRate, PenaltyAmount, Reason, IsResolved) VALUES
    ('Pen_B2_3', 'INV_B2_3', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0),
    ('Pen_B3_2', 'INV_B3_2', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0),
    ('Pen_B3_3', 'INV_B3_3', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0),
    ('Pen_B4_3', 'INV_B4_3', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0),
    ('Pen_B5_2', 'INV_B5_2', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0),
    ('Pen_B5_3', 'INV_B5_3', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0),
    ('Pen_B6_3', 'INV_B6_3', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0),
    ('Pen_B7_2', 'INV_B7_2', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0),
    ('Pen_B7_3', 'INV_B7_3', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0),
    ('Pen_B8_3', 'INV_B8_3', 8, 0.05, 115000, N'Quá hạn thanh toán kỳ T09/2026', 0);

INSERT IGNORE INTO ComplaintRequests (Id, ResidentId, ApartmentId, Category, Title, Content, AttachedImageUrl, ResolvedImageUrl, Status) VALUES
    ('CR_B2_01', 'Res_B2_01', 'B2-F01-01', 'FacilityDamage', N'Kiểm tra đèn hành lang tầng 1 (AQUA)', N'Đèn cảm biến sảnh tầng 1 tòa AQUA nhấp nháy.', 'http://localhost:5169/storage/complaints/cr3.jpg', NULL, 'Pending'),
    ('CR_B2_02', 'Res_B2_03', 'B2-F01-02', 'Sanitation', N'Vệ sinh hành lang tầng 1 (AQUA)', N'Khu vực thang máy tầng 1 cần lau dọn.', 'http://localhost:5169/storage/complaints/cr1.jpg', 'http://localhost:5169/storage/complaints/res_cr8.jpg', 'Resolved'),
    ('CR_B3_01', 'Res_B3_01', 'B3-F01-01', 'FacilityDamage', N'Kiểm tra đèn hành lang tầng 1 (EMERALD)', N'Đèn cảm biến sảnh tầng 1 tòa EMERALD nhấp nháy.', 'http://localhost:5169/storage/complaints/cr3.jpg', NULL, 'Pending'),
    ('CR_B3_02', 'Res_B3_03', 'B3-F01-02', 'Sanitation', N'Vệ sinh hành lang tầng 1 (EMERALD)', N'Khu vực thang máy tầng 1 cần lau dọn.', 'http://localhost:5169/storage/complaints/cr1.jpg', 'http://localhost:5169/storage/complaints/res_cr8.jpg', 'Resolved'),
    ('CR_B4_01', 'Res_B4_01', 'B4-F01-01', 'FacilityDamage', N'Kiểm tra đèn hành lang tầng 1 (DIAMOND)', N'Đèn cảm biến sảnh tầng 1 tòa DIAMOND nhấp nháy.', 'http://localhost:5169/storage/complaints/cr3.jpg', NULL, 'Pending'),
    ('CR_B4_02', 'Res_B4_03', 'B4-F01-02', 'Sanitation', N'Vệ sinh hành lang tầng 1 (DIAMOND)', N'Khu vực thang máy tầng 1 cần lau dọn.', 'http://localhost:5169/storage/complaints/cr1.jpg', 'http://localhost:5169/storage/complaints/res_cr8.jpg', 'Resolved'),
    ('CR_B5_01', 'Res_B5_01', 'B5-F01-01', 'FacilityDamage', N'Kiểm tra đèn hành lang tầng 1 (SAPPHIRE)', N'Đèn cảm biến sảnh tầng 1 tòa SAPPHIRE nhấp nháy.', 'http://localhost:5169/storage/complaints/cr3.jpg', NULL, 'Pending'),
    ('CR_B5_02', 'Res_B5_03', 'B5-F01-02', 'Sanitation', N'Vệ sinh hành lang tầng 1 (SAPPHIRE)', N'Khu vực thang máy tầng 1 cần lau dọn.', 'http://localhost:5169/storage/complaints/cr1.jpg', 'http://localhost:5169/storage/complaints/res_cr8.jpg', 'Resolved'),
    ('CR_B6_01', 'Res_B6_01', 'B6-F01-01', 'FacilityDamage', N'Kiểm tra đèn hành lang tầng 1 (TOPAZ)', N'Đèn cảm biến sảnh tầng 1 tòa TOPAZ nhấp nháy.', 'http://localhost:5169/storage/complaints/cr3.jpg', NULL, 'Pending'),
    ('CR_B6_02', 'Res_B6_03', 'B6-F01-02', 'Sanitation', N'Vệ sinh hành lang tầng 1 (TOPAZ)', N'Khu vực thang máy tầng 1 cần lau dọn.', 'http://localhost:5169/storage/complaints/cr1.jpg', 'http://localhost:5169/storage/complaints/res_cr8.jpg', 'Resolved'),
    ('CR_B7_01', 'Res_B7_01', 'B7-F01-01', 'FacilityDamage', N'Kiểm tra đèn hành lang tầng 1 (OPAL)', N'Đèn cảm biến sảnh tầng 1 tòa OPAL nhấp nháy.', 'http://localhost:5169/storage/complaints/cr3.jpg', NULL, 'Pending'),
    ('CR_B7_02', 'Res_B7_03', 'B7-F01-02', 'Sanitation', N'Vệ sinh hành lang tầng 1 (OPAL)', N'Khu vực thang máy tầng 1 cần lau dọn.', 'http://localhost:5169/storage/complaints/cr1.jpg', 'http://localhost:5169/storage/complaints/res_cr8.jpg', 'Resolved'),
    ('CR_B8_01', 'Res_B8_01', 'B8-F01-01', 'FacilityDamage', N'Kiểm tra đèn hành lang tầng 1 (PEARL)', N'Đèn cảm biến sảnh tầng 1 tòa PEARL nhấp nháy.', 'http://localhost:5169/storage/complaints/cr3.jpg', NULL, 'Pending'),
    ('CR_B8_02', 'Res_B8_03', 'B8-F01-02', 'Sanitation', N'Vệ sinh hành lang tầng 1 (PEARL)', N'Khu vực thang máy tầng 1 cần lau dọn.', 'http://localhost:5169/storage/complaints/cr1.jpg', 'http://localhost:5169/storage/complaints/res_cr8.jpg', 'Resolved');

INSERT IGNORE INTO AmenityBookings (Id, AmenityId, ResidentId, ApartmentId, StartTime, EndTime, NumberOfGuests, Status) VALUES
    ('BK_B2_01', 'Am1', 'Res_B2_01', 'B2-F01-01', '2026-09-20 08:00:00', '2026-09-20 10:00:00', 2, 'Confirmed'),
    ('BK_B2_02', 'Am2', 'Res_B2_03', 'B2-F01-02', '2026-09-25 18:00:00', '2026-09-25 20:00:00', 4, 'Pending'),
    ('BK_B3_01', 'Am1', 'Res_B3_01', 'B3-F01-01', '2026-09-20 08:00:00', '2026-09-20 10:00:00', 2, 'Confirmed'),
    ('BK_B3_02', 'Am2', 'Res_B3_03', 'B3-F01-02', '2026-09-25 18:00:00', '2026-09-25 20:00:00', 4, 'Pending'),
    ('BK_B4_01', 'Am1', 'Res_B4_01', 'B4-F01-01', '2026-09-20 08:00:00', '2026-09-20 10:00:00', 2, 'Confirmed'),
    ('BK_B4_02', 'Am2', 'Res_B4_03', 'B4-F01-02', '2026-09-25 18:00:00', '2026-09-25 20:00:00', 4, 'Pending'),
    ('BK_B5_01', 'Am1', 'Res_B5_01', 'B5-F01-01', '2026-09-20 08:00:00', '2026-09-20 10:00:00', 2, 'Confirmed'),
    ('BK_B5_02', 'Am2', 'Res_B5_03', 'B5-F01-02', '2026-09-25 18:00:00', '2026-09-25 20:00:00', 4, 'Pending'),
    ('BK_B6_01', 'Am1', 'Res_B6_01', 'B6-F01-01', '2026-09-20 08:00:00', '2026-09-20 10:00:00', 2, 'Confirmed'),
    ('BK_B6_02', 'Am2', 'Res_B6_03', 'B6-F01-02', '2026-09-25 18:00:00', '2026-09-25 20:00:00', 4, 'Pending'),
    ('BK_B7_01', 'Am1', 'Res_B7_01', 'B7-F01-01', '2026-09-20 08:00:00', '2026-09-20 10:00:00', 2, 'Confirmed'),
    ('BK_B7_02', 'Am2', 'Res_B7_03', 'B7-F01-02', '2026-09-25 18:00:00', '2026-09-25 20:00:00', 4, 'Pending'),
    ('BK_B8_01', 'Am1', 'Res_B8_01', 'B8-F01-01', '2026-09-20 08:00:00', '2026-09-20 10:00:00', 2, 'Confirmed'),
    ('BK_B8_02', 'Am2', 'Res_B8_03', 'B8-F01-02', '2026-09-25 18:00:00', '2026-09-25 20:00:00', 4, 'Pending');

-- 30. ĐỒNG BỘ ĐỦ 6 VỊ TRÍ NHÂN SỰ BQL CHO TỪNG TÒA NHÀ (B1..B8)
-- Đưa 6 nhân sự BQL đầu tiên (Acc2..Acc7) về phụ trách trọn bộ Tòa B1 (Ruby Suites)
UPDATE Accounts SET ManagedBuildingId = 'B1' WHERE Id IN ('Acc2', 'Acc3', 'Acc4', 'Acc5', 'Acc6', 'Acc7');

-- Tạo đủ 6 vị trí (Quản lý, Kế toán, Kỹ sư vận hành, An ninh, Lễ tân, Vệ sinh) cho 7 tòa còn lại (B2..B8)
INSERT IGNORE INTO Accounts (Id, ResidentId, Username, PasswordHash, Email, IsActive, ManagedBuildingId) VALUES
    -- Tòa B2 (Aqua Premier)
    ('Acc_B2_R2', NULL, 'b2.manager', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b2.manager@smartbuilding.vn', 1, 'B2'),
    ('Acc_B2_R3', NULL, 'b2.ketoan',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b2.ketoan@smartbuilding.vn',  1, 'B2'),
    ('Acc_B2_R4', NULL, 'b2.kythuat', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b2.kythuat@smartbuilding.vn', 1, 'B2'),
    ('Acc_B2_R5', NULL, 'b2.anninh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b2.anninh@smartbuilding.vn',  1, 'B2'),
    ('Acc_B2_R6', NULL, 'b2.letan',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b2.letan@smartbuilding.vn',   1, 'B2'),
    ('Acc_B2_R7', NULL, 'b2.vesinh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b2.vesinh@smartbuilding.vn',  1, 'B2'),
    -- Tòa B3 (Emerald Park)
    ('Acc_B3_R2', NULL, 'b3.manager', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b3.manager@smartbuilding.vn', 1, 'B3'),
    ('Acc_B3_R3', NULL, 'b3.ketoan',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b3.ketoan@smartbuilding.vn',  1, 'B3'),
    ('Acc_B3_R4', NULL, 'b3.kythuat', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b3.kythuat@smartbuilding.vn', 1, 'B3'),
    ('Acc_B3_R5', NULL, 'b3.anninh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b3.anninh@smartbuilding.vn',  1, 'B3'),
    ('Acc_B3_R6', NULL, 'b3.letan',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b3.letan@smartbuilding.vn',   1, 'B3'),
    ('Acc_B3_R7', NULL, 'b3.vesinh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b3.vesinh@smartbuilding.vn',  1, 'B3'),
    -- Tòa B4 (Diamond Crown)
    ('Acc_B4_R2', NULL, 'b4.manager', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b4.manager@smartbuilding.vn', 1, 'B4'),
    ('Acc_B4_R3', NULL, 'b4.ketoan',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b4.ketoan@smartbuilding.vn',  1, 'B4'),
    ('Acc_B4_R4', NULL, 'b4.kythuat', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b4.kythuat@smartbuilding.vn', 1, 'B4'),
    ('Acc_B4_R5', NULL, 'b4.anninh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b4.anninh@smartbuilding.vn',  1, 'B4'),
    ('Acc_B4_R6', NULL, 'b4.letan',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b4.letan@smartbuilding.vn',   1, 'B4'),
    ('Acc_B4_R7', NULL, 'b4.vesinh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b4.vesinh@smartbuilding.vn',  1, 'B4'),
    -- Tòa B5 (Sapphire Sky)
    ('Acc_B5_R2', NULL, 'b5.manager', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b5.manager@smartbuilding.vn', 1, 'B5'),
    ('Acc_B5_R3', NULL, 'b5.ketoan',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b5.ketoan@smartbuilding.vn',  1, 'B5'),
    ('Acc_B5_R4', NULL, 'b5.kythuat', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b5.kythuat@smartbuilding.vn', 1, 'B5'),
    ('Acc_B5_R5', NULL, 'b5.anninh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b5.anninh@smartbuilding.vn',  1, 'B5'),
    ('Acc_B5_R6', NULL, 'b5.letan',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b5.letan@smartbuilding.vn',   1, 'B5'),
    ('Acc_B5_R7', NULL, 'b5.vesinh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b5.vesinh@smartbuilding.vn',  1, 'B5'),
    -- Tòa B6 (Topaz Residence)
    ('Acc_B6_R2', NULL, 'b6.manager', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b6.manager@smartbuilding.vn', 1, 'B6'),
    ('Acc_B6_R3', NULL, 'b6.ketoan',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b6.ketoan@smartbuilding.vn',  1, 'B6'),
    ('Acc_B6_R4', NULL, 'b6.kythuat', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b6.kythuat@smartbuilding.vn', 1, 'B6'),
    ('Acc_B6_R5', NULL, 'b6.anninh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b6.anninh@smartbuilding.vn',  1, 'B6'),
    ('Acc_B6_R6', NULL, 'b6.letan',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b6.letan@smartbuilding.vn',   1, 'B6'),
    ('Acc_B6_R7', NULL, 'b6.vesinh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b6.vesinh@smartbuilding.vn',  1, 'B6'),
    -- Tòa B7 (Amber Garden)
    ('Acc_B7_R2', NULL, 'b7.manager', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b7.manager@smartbuilding.vn', 1, 'B7'),
    ('Acc_B7_R3', NULL, 'b7.ketoan',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b7.ketoan@smartbuilding.vn',  1, 'B7'),
    ('Acc_B7_R4', NULL, 'b7.kythuat', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b7.kythuat@smartbuilding.vn', 1, 'B7'),
    ('Acc_B7_R5', NULL, 'b7.anninh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b7.anninh@smartbuilding.vn',  1, 'B7'),
    ('Acc_B7_R6', NULL, 'b7.letan',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b7.letan@smartbuilding.vn',   1, 'B7'),
    ('Acc_B7_R7', NULL, 'b7.vesinh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b7.vesinh@smartbuilding.vn',  1, 'B7'),
    -- Tòa B8 (Pearl Horizon)
    ('Acc_B8_R2', NULL, 'b8.manager', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b8.manager@smartbuilding.vn', 1, 'B8'),
    ('Acc_B8_R3', NULL, 'b8.ketoan',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b8.ketoan@smartbuilding.vn',  1, 'B8'),
    ('Acc_B8_R4', NULL, 'b8.kythuat', '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b8.kythuat@smartbuilding.vn', 1, 'B8'),
    ('Acc_B8_R5', NULL, 'b8.anninh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b8.anninh@smartbuilding.vn',  1, 'B8'),
    ('Acc_B8_R6', NULL, 'b8.letan',   '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b8.letan@smartbuilding.vn',   1, 'B8'),
    ('Acc_B8_R7', NULL, 'b8.vesinh',  '$2a$11$Z8eEw.x7V0pP9Y0s8Z7aCe7.zX9Y0w1W2e3R4t5Y6u7I8o9P0a1B2', 'b8.vesinh@smartbuilding.vn',  1, 'B8');

INSERT IGNORE INTO UserRoles (AccountId, RoleId) VALUES
    ('Acc_B2_R2', 'R2'), ('Acc_B2_R3', 'R3'), ('Acc_B2_R4', 'R4'), ('Acc_B2_R5', 'R5'), ('Acc_B2_R6', 'R6'), ('Acc_B2_R7', 'R7'),
    ('Acc_B3_R2', 'R2'), ('Acc_B3_R3', 'R3'), ('Acc_B3_R4', 'R4'), ('Acc_B3_R5', 'R5'), ('Acc_B3_R6', 'R6'), ('Acc_B3_R7', 'R7'),
    ('Acc_B4_R2', 'R2'), ('Acc_B4_R3', 'R3'), ('Acc_B4_R4', 'R4'), ('Acc_B4_R5', 'R5'), ('Acc_B4_R6', 'R6'), ('Acc_B4_R7', 'R7'),
    ('Acc_B5_R2', 'R2'), ('Acc_B5_R3', 'R3'), ('Acc_B5_R4', 'R4'), ('Acc_B5_R5', 'R5'), ('Acc_B5_R6', 'R6'), ('Acc_B5_R7', 'R7'),
    ('Acc_B6_R2', 'R2'), ('Acc_B6_R3', 'R3'), ('Acc_B6_R4', 'R4'), ('Acc_B6_R5', 'R5'), ('Acc_B6_R6', 'R6'), ('Acc_B6_R7', 'R7'),
    ('Acc_B7_R2', 'R2'), ('Acc_B7_R3', 'R3'), ('Acc_B7_R4', 'R4'), ('Acc_B7_R5', 'R5'), ('Acc_B7_R6', 'R6'), ('Acc_B7_R7', 'R7'),
    ('Acc_B8_R2', 'R2'), ('Acc_B8_R3', 'R3'), ('Acc_B8_R4', 'R4'), ('Acc_B8_R5', 'R5'), ('Acc_B8_R6', 'R6'), ('Acc_B8_R7', 'R7');

-- 31. MỘT SỐ CƯ DÂN SỞ HỮU NHIỀU CĂN HỘ (KÈM HỢP ĐỒNG CAM KẾT CHỐNG ĐẦU CƠ)
INSERT IGNORE INTO ApartmentHistories (Id, ApartmentId, ResidentId, ContractType, StartDate, EndDate, ContractFileUrl, IsCurrent) VALUES
    ('AH_MULTI_1', 'B2-F03-03', 'Res1',      'Owner', '2026-06-01', '2028-06-01', 'ANTI_SPECULATION:24M|Phụ lục cam kết không bán chênh giá / không đầu cơ thâu tóm', 1),
    ('AH_MULTI_2', 'B1-F04-03', 'Res_B2_01', 'Owner', '2026-06-01', '2028-06-01', 'ANTI_SPECULATION:24M|Phụ lục cam kết không bán chênh giá / không đầu cơ thâu tóm', 1);

UPDATE Apartments SET Status = 'Occupied' WHERE Id IN ('B2-F03-03', 'B1-F04-03');
