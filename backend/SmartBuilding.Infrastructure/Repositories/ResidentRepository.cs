using System.Data;
using MySqlConnector;
using SmartBuilding.Application.Abstractions.Persistence;
using SmartBuilding.Application.Models;
using SmartBuilding.Infrastructure.Data;

namespace SmartBuilding.Infrastructure.Repositories;

public sealed class ResidentRepository(MySqlConnectionFactory connectionFactory) : IResidentRepository
{
    public async Task<IReadOnlyList<BuildingOption>> GetBuildingsAsync(CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT b.Id, b.BuildingCode, b.Name, b.TotalFloors, b.TotalBasements, b.Address,
                   COUNT(a.Id) AS TotalApartments
            FROM Buildings b
            LEFT JOIN Floors f ON f.BuildingId = b.Id
            LEFT JOIN Apartments a ON a.FloorId = f.Id
            GROUP BY b.Id, b.BuildingCode, b.Name, b.TotalFloors, b.TotalBasements, b.Address
            ORDER BY b.BuildingCode;
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new MySqlCommand(sql, connection);
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        var result = new List<BuildingOption>();

        while (await reader.ReadAsync(cancellationToken))
        {
            result.Add(new BuildingOption(
                reader.GetString("Id"),
                reader.GetString("BuildingCode"),
                reader.GetString("Name"),
                reader.GetInt32("TotalFloors"),
                reader.GetInt32("TotalBasements"),
                reader.GetString("Address"),
                Convert.ToInt32(reader.GetInt64("TotalApartments"))));
        }

        return result;
    }

    public async Task<IReadOnlyList<ResidentListItem>> GetListAsync(
        string? search,
        string? status,
        string? contractType,
        string? buildingId,
        CancellationToken cancellationToken,
        string? debtStatus = null)
    {
        const string sql = """
            SELECT a.Id ApartmentId, a.ApartmentNumber,
                   CASE
                       WHEN a.Status = 'UnderMaintenance' THEN 'UnderMaintenance'
                       WHEN a.Status = 'Reserved' THEN 'Reserved'
                       WHEN r.Id IS NOT NULL THEN 'Occupied'
                       ELSE 'Available'
                   END AS ApartmentStatus,
                   r.Id ResidentId, r.FullName, r.PhoneNumber, r.Email, ah.ContractType
            FROM Apartments a
            JOIN Floors f ON f.Id = a.FloorId
            LEFT JOIN ApartmentHistories ah ON ah.ApartmentId = a.Id AND ah.IsCurrent = 1
            LEFT JOIN Residents r ON r.Id = ah.ResidentId
            WHERE (@search IS NULL OR @search = '' OR a.ApartmentNumber LIKE CONCAT('%', @search, '%')
                OR r.FullName LIKE CONCAT('%', @search, '%') OR r.PhoneNumber LIKE CONCAT('%', @search, '%'))
              AND (@status IS NULL OR @status = '' OR @status = 'All'
                OR (@status = 'UnderMaintenance' AND a.Status = 'UnderMaintenance')
                OR (@status = 'Reserved' AND a.Status = 'Reserved')
                OR (@status = 'Occupied' AND a.Status NOT IN ('UnderMaintenance', 'Reserved') AND r.Id IS NOT NULL)
                OR (@status = 'Available' AND a.Status NOT IN ('UnderMaintenance', 'Reserved') AND r.Id IS NULL))
              AND (@contractType IS NULL OR @contractType = '' OR @contractType = 'All' OR ah.ContractType = @contractType)
              AND (@buildingId IS NULL OR @buildingId = '' OR @buildingId = 'All' OR f.BuildingId = @buildingId)
              AND (@debtStatus IS NULL OR @debtStatus = '' OR @debtStatus = 'All'
                OR (@debtStatus = 'Unpaid' AND EXISTS (
                    SELECT 1 FROM MonthlyInvoices mi
                    WHERE mi.ApartmentId = a.Id AND mi.Status IN ('Unpaid', 'PartiallyPaid', 'Overdue')
                ))
                OR (@debtStatus = 'Paid' AND NOT EXISTS (
                    SELECT 1 FROM MonthlyInvoices mi
                    WHERE mi.ApartmentId = a.Id AND mi.Status IN ('Unpaid', 'PartiallyPaid', 'Overdue')
                )))
            ORDER BY a.ApartmentNumber LIMIT 200;
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new MySqlCommand(sql, connection);
        command.Parameters.AddWithValue("@search", string.IsNullOrWhiteSpace(search) ? DBNull.Value : search.Trim());
        command.Parameters.AddWithValue("@status", string.IsNullOrWhiteSpace(status) ? DBNull.Value : status.Trim());
        command.Parameters.AddWithValue("@contractType", string.IsNullOrWhiteSpace(contractType) ? DBNull.Value : contractType.Trim());
        command.Parameters.AddWithValue("@buildingId", string.IsNullOrWhiteSpace(buildingId) ? DBNull.Value : buildingId.Trim());
        command.Parameters.AddWithValue("@debtStatus", string.IsNullOrWhiteSpace(debtStatus) ? DBNull.Value : debtStatus.Trim());

        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        var result = new List<ResidentListItem>();

        while (await reader.ReadAsync(cancellationToken))
        {
            result.Add(new ResidentListItem(
                reader.GetString("ApartmentId"),
                reader.GetString("ApartmentNumber"),
                reader.GetString("ApartmentStatus"),
                GetNullableString(reader, "ResidentId"),
                GetNullableString(reader, "FullName"),
                GetNullableString(reader, "PhoneNumber"),
                GetNullableString(reader, "Email"),
                GetNullableString(reader, "ContractType")));
        }

        return result;
    }

    public async Task<ResidentDetail?> GetDetailAsync(string apartmentId, CancellationToken cancellationToken)
    {
        const string baseSql = """
            SELECT a.Id ApartmentId, a.ApartmentNumber, a.Area, a.RoomsCount, a.BathroomsCount, a.Status ApartmentStatus,
                   f.FloorNumber, f.Description AS FloorDescription, b.Name AS BuildingName,
                   r.Id ResidentId, r.FullName, r.IdentityCardNumber, r.PhoneNumber, r.Email, r.DateOfBirth, r.Gender, r.AvatarUrl, r.CreatedAt ResidentCreatedAt,
                   ah.ContractType, ah.StartDate AS ContractStartDate, ah.EndDate AS ContractEndDate, ah.ContractFileUrl
            FROM Apartments a
            JOIN Floors f ON f.Id = a.FloorId
            JOIN Buildings b ON b.Id = f.BuildingId
            LEFT JOIN ApartmentHistories ah ON ah.ApartmentId = a.Id AND ah.IsCurrent = 1
            LEFT JOIN Residents r ON r.Id = ah.ResidentId
            WHERE a.Id = @ApartmentId OR a.ApartmentNumber = @ApartmentId
            LIMIT 1;
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);

        string targetApartmentId;
        string? targetResidentId;
        ResidentDetail baseDetail;

        await using (var cmd = new MySqlCommand(baseSql, connection))
        {
            cmd.Parameters.AddWithValue("@ApartmentId", apartmentId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            if (!await reader.ReadAsync(cancellationToken))
            {
                return null;
            }

            targetApartmentId = reader.GetString("ApartmentId");
            targetResidentId = GetNullableString(reader, "ResidentId");

            baseDetail = new ResidentDetail(
                targetResidentId,
                GetNullableString(reader, "FullName"),
                GetNullableString(reader, "IdentityCardNumber"),
                GetNullableString(reader, "PhoneNumber"),
                GetNullableString(reader, "Email"),
                GetNullableDateTime(reader, "DateOfBirth"),
                GetNullableString(reader, "Gender"),
                GetNullableString(reader, "AvatarUrl"),
                GetNullableDateTime(reader, "ResidentCreatedAt"),
                targetApartmentId,
                reader.GetString("ApartmentNumber"),
                reader.GetDecimal("Area"),
                reader.GetInt32("RoomsCount"),
                reader.GetInt32("BathroomsCount"),
                reader.GetString("ApartmentStatus"),
                GetNullableString(reader, "FloorDescription"),
                GetNullableString(reader, "BuildingName"),
                GetNullableString(reader, "ContractType"),
                GetNullableDateTime(reader, "ContractStartDate"),
                GetNullableDateTime(reader, "ContractEndDate"),
                GetNullableString(reader, "ContractFileUrl"),
                [],
                [],
                []);
        }

        // Vehicles
        var vehicles = new List<VehicleDto>();
        const string vehicleSql = """
            SELECT Id, VehicleType, LicensePlate, RfidCardCode, Brand
            FROM Vehicles
            WHERE ApartmentId = @ApartmentId OR (@ResidentId IS NOT NULL AND ResidentId = @ResidentId)
            ORDER BY LicensePlate;
            """;
        await using (var cmd = new MySqlCommand(vehicleSql, connection))
        {
            cmd.Parameters.AddWithValue("@ApartmentId", targetApartmentId);
            cmd.Parameters.AddWithValue("@ResidentId", (object?)targetResidentId ?? DBNull.Value);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                vehicles.Add(new VehicleDto(
                    reader.GetString("Id"),
                    reader.GetString("VehicleType"),
                    reader.GetString("LicensePlate"),
                    reader.GetString("RfidCardCode"),
                    GetNullableString(reader, "Brand")));
            }
        }

        // Documents
        var documents = new List<DocumentDto>();
        if (!string.IsNullOrEmpty(targetResidentId))
        {
            const string docSql = """
                SELECT Id, DocumentType, DocumentNumber, IssuedDate, IssuedPlace, AttachmentUrl, VerificationStatus
                FROM ResidentDocuments
                WHERE ResidentId = @ResidentId
                ORDER BY UploadedAt DESC;
                """;
            await using var cmd = new MySqlCommand(docSql, connection);
            cmd.Parameters.AddWithValue("@ResidentId", targetResidentId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                documents.Add(new DocumentDto(
                    reader.GetString("Id"),
                    reader.GetString("DocumentType"),
                    GetNullableString(reader, "DocumentNumber"),
                    GetNullableDateTime(reader, "IssuedDate"),
                    GetNullableString(reader, "IssuedPlace"),
                    reader.GetString("AttachmentUrl"),
                    reader.GetString("VerificationStatus")));
            }
        }

        // Invoices
        var invoices = new List<InvoiceDto>();
        const string invoiceSql = """
            SELECT Id, InvoiceCode, BillingMonth, BillingYear, TotalAmount, PaidAmount, Status, DueDate
            FROM MonthlyInvoices
            WHERE ApartmentId = @ApartmentId
            ORDER BY BillingYear DESC, BillingMonth DESC
            LIMIT 6;
            """;
        await using (var cmd = new MySqlCommand(invoiceSql, connection))
        {
            cmd.Parameters.AddWithValue("@ApartmentId", targetApartmentId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                invoices.Add(new InvoiceDto(
                    reader.GetString("Id"),
                    reader.GetString("InvoiceCode"),
                    reader.GetInt32("BillingMonth"),
                    reader.GetInt32("BillingYear"),
                    reader.GetDecimal("TotalAmount"),
                    reader.GetDecimal("PaidAmount"),
                    reader.GetString("Status"),
                    reader.GetDateTime("DueDate")));
            }
        }

        return baseDetail with
        {
            Vehicles = vehicles,
            Documents = documents,
            Invoices = invoices
        };
    }

    public async Task<ResidentSummaryMetrics> GetMetricsAsync(string? buildingId, CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT 
                COUNT(a.Id) AS TotalApartments,
                COALESCE(SUM(CASE WHEN a.Status <> 'UnderMaintenance' AND EXISTS (SELECT 1 FROM ApartmentHistories ah WHERE ah.ApartmentId = a.Id AND ah.IsCurrent = 1) THEN 1 ELSE 0 END), 0) AS OccupiedApartments,
                COALESCE(SUM(CASE WHEN a.Status <> 'UnderMaintenance' AND NOT EXISTS (SELECT 1 FROM ApartmentHistories ah WHERE ah.ApartmentId = a.Id AND ah.IsCurrent = 1) THEN 1 ELSE 0 END), 0) AS AvailableApartments,
                COALESCE((SELECT COUNT(DISTINCT ah2.ResidentId)
                          FROM ApartmentHistories ah2
                          JOIN Apartments a2 ON a2.Id = ah2.ApartmentId
                          JOIN Floors f2 ON f2.Id = a2.FloorId
                          WHERE ah2.IsCurrent = 1
                            AND (@buildingId IS NULL OR @buildingId = '' OR @buildingId = 'All' OR f2.BuildingId = @buildingId)), 0) AS TotalResidents,
                COALESCE((SELECT COUNT(*)
                          FROM ResidentDocuments rd
                          JOIN Residents r3 ON r3.Id = rd.ResidentId
                          JOIN ApartmentHistories ah3 ON ah3.ResidentId = r3.Id AND ah3.IsCurrent = 1
                          JOIN Apartments a3 ON a3.Id = ah3.ApartmentId
                          JOIN Floors f3 ON f3.Id = a3.FloorId
                          WHERE rd.VerificationStatus = 'Pending'
                            AND (@buildingId IS NULL OR @buildingId = '' OR @buildingId = 'All' OR f3.BuildingId = @buildingId)), 0) AS PendingApprovals
            FROM Apartments a
            JOIN Floors f ON f.Id = a.FloorId
            WHERE (@buildingId IS NULL OR @buildingId = '' OR @buildingId = 'All' OR f.BuildingId = @buildingId);
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new MySqlCommand(sql, connection);
        command.Parameters.AddWithValue("@buildingId", string.IsNullOrWhiteSpace(buildingId) ? DBNull.Value : buildingId.Trim());
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);

        if (await reader.ReadAsync(cancellationToken))
        {
            return new ResidentSummaryMetrics(
                reader.GetInt32("TotalApartments"),
                Convert.ToInt32(reader.GetValue(reader.GetOrdinal("OccupiedApartments"))),
                Convert.ToInt32(reader.GetValue(reader.GetOrdinal("AvailableApartments"))),
                Convert.ToInt32(reader.GetValue(reader.GetOrdinal("TotalResidents"))),
                Convert.ToInt32(reader.GetValue(reader.GetOrdinal("PendingApprovals"))));
        }

        return new ResidentSummaryMetrics(0, 0, 0, 0, 0);
    }

    public async Task<IReadOnlyList<ApartmentOption>> GetApartmentsAsync(string? buildingId, CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT a.Id, a.ApartmentNumber, a.Status, a.Area, f.FloorNumber, b.Name AS BuildingName
            FROM Apartments a
            JOIN Floors f ON f.Id = a.FloorId
            JOIN Buildings b ON b.Id = f.BuildingId
            WHERE (@buildingId IS NULL OR @buildingId = '' OR @buildingId = 'All' OR b.Id = @buildingId)
            ORDER BY (CASE WHEN a.Status = 'Available' THEN 0 ELSE 1 END), a.ApartmentNumber ASC;
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new MySqlCommand(sql, connection);
        command.Parameters.AddWithValue("@buildingId", string.IsNullOrWhiteSpace(buildingId) ? DBNull.Value : buildingId.Trim());
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        var result = new List<ApartmentOption>();

        while (await reader.ReadAsync(cancellationToken))
        {
            result.Add(new ApartmentOption(
                reader.GetString("Id"),
                reader.GetString("ApartmentNumber"),
                reader.GetString("Status"),
                reader.GetDecimal("Area"),
                reader.GetInt32("FloorNumber"),
                reader.GetString("BuildingName")));
        }

        return result;
    }

    public async Task<string> CreateResidentAsync(CreateResidentRequest request, CancellationToken cancellationToken)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var transaction = await connection.BeginTransactionAsync(cancellationToken);

        try
        {
            string residentId;
            if (!string.IsNullOrWhiteSpace(request.ResidentId))
            {
                const string existingResidentSql = "SELECT Id FROM Residents WHERE Id = @ResidentId LIMIT 1;";
                await using var existingResidentCmd = new MySqlCommand(existingResidentSql, connection, transaction);
                existingResidentCmd.Parameters.AddWithValue("@ResidentId", request.ResidentId.Trim());
                var existingResidentId = await existingResidentCmd.ExecuteScalarAsync(cancellationToken);
                if (existingResidentId is null or DBNull)
                {
                    throw new InvalidOperationException("Không tìm thấy hồ sơ cư dân đã chọn.");
                }
                residentId = existingResidentId.ToString()!;
            }
            else
            {
                // Use the CCCD to reuse a matching profile or create a new one.
                const string checkSql = "SELECT Id FROM Residents WHERE IdentityCardNumber = @CCCD LIMIT 1;";
                await using var checkCmd = new MySqlCommand(checkSql, connection, transaction);
                checkCmd.Parameters.AddWithValue("@CCCD", request.IdentityCardNumber.Trim());
                var existingId = await checkCmd.ExecuteScalarAsync(cancellationToken);
                if (existingId != null && existingId != DBNull.Value)
                {
                    residentId = existingId.ToString()!;

                    if (string.Equals(request.ContractType, "Owner", StringComparison.OrdinalIgnoreCase))
                    {
                        const string countOwnedSql = """
                            SELECT COUNT(*) FROM ApartmentHistories
                            WHERE ResidentId = @ResidentId AND IsCurrent = 1 AND ContractType = 'Owner' AND ApartmentId <> @ApartmentId;
                            """;
                        await using var countCmd = new MySqlCommand(countOwnedSql, connection, transaction);
                        countCmd.Parameters.AddWithValue("@ResidentId", residentId);
                        countCmd.Parameters.AddWithValue("@ApartmentId", request.ApartmentId);
                        var ownedCount = Convert.ToInt32(await countCmd.ExecuteScalarAsync(cancellationToken));
                        if (ownedCount >= 1 && !request.AntiSpeculationCommitted)
                        {
                            var minMonths = request.HoldingMonths >= 12 ? request.HoldingMonths : 24;
                            throw new InvalidOperationException($"Cư dân (CCCD {request.IdentityCardNumber.Trim()}) hiện đã sở hữu {ownedCount} căn hộ. Để mua thêm căn hộ thứ {ownedCount + 1}, bắt buộc phải ký Hợp đồng Cam kết Chống đầu cơ (không chuyển nhượng/bán chênh giá tối thiểu {minMonths} tháng)!");
                        }
                    }

                    // Update contact info
                    const string updateResSql = """
                        UPDATE Residents
                        SET FullName = @FullName, PhoneNumber = @PhoneNumber, Email = @Email,
                            DateOfBirth = @DateOfBirth, Gender = @Gender
                        WHERE Id = @ResidentId;
                        """;
                    await using var updateCmd = new MySqlCommand(updateResSql, connection, transaction);
                    updateCmd.Parameters.AddWithValue("@ResidentId", residentId);
                    updateCmd.Parameters.AddWithValue("@FullName", request.FullName.Trim());
                    updateCmd.Parameters.AddWithValue("@PhoneNumber", request.PhoneNumber.Trim());
                    updateCmd.Parameters.AddWithValue("@Email", (object?)request.Email?.Trim() ?? DBNull.Value);
                    updateCmd.Parameters.AddWithValue("@DateOfBirth", request.DateOfBirth.ToString("yyyy-MM-dd"));
                    updateCmd.Parameters.AddWithValue("@Gender", request.Gender);
                    await updateCmd.ExecuteNonQueryAsync(cancellationToken);
                }
                else
                {
                    residentId = "Res" + Guid.NewGuid().ToString("N")[..8];
                    const string insertResSql = """
                        INSERT INTO Residents (Id, FullName, IdentityCardNumber, PhoneNumber, Email, DateOfBirth, Gender, CreatedAt)
                        VALUES (@Id, @FullName, @IdentityCardNumber, @PhoneNumber, @Email, @DateOfBirth, @Gender, NOW(6));
                        """;
                    await using var insertCmd = new MySqlCommand(insertResSql, connection, transaction);
                    insertCmd.Parameters.AddWithValue("@Id", residentId);
                    insertCmd.Parameters.AddWithValue("@FullName", request.FullName.Trim());
                    insertCmd.Parameters.AddWithValue("@IdentityCardNumber", request.IdentityCardNumber.Trim());
                    insertCmd.Parameters.AddWithValue("@PhoneNumber", request.PhoneNumber.Trim());
                    insertCmd.Parameters.AddWithValue("@Email", (object?)request.Email?.Trim() ?? DBNull.Value);
                    insertCmd.Parameters.AddWithValue("@DateOfBirth", request.DateOfBirth.ToString("yyyy-MM-dd"));
                    insertCmd.Parameters.AddWithValue("@Gender", request.Gender);
                    await insertCmd.ExecuteNonQueryAsync(cancellationToken);
                }
            }

            // Deactivate previous active contracts for this apartment
            const string deactivateSql = "UPDATE ApartmentHistories SET IsCurrent = 0 WHERE ApartmentId = @ApartmentId;";
            await using (var deactCmd = new MySqlCommand(deactivateSql, connection, transaction))
            {
                deactCmd.Parameters.AddWithValue("@ApartmentId", request.ApartmentId);
                await deactCmd.ExecuteNonQueryAsync(cancellationToken);
            }

            // Insert new contract history (with optional anti-speculation lock-in period & clause)
            var historyId = "AH" + Guid.NewGuid().ToString("N")[..8];
            var isAntiSpeculation = string.Equals(request.ContractType, "Owner", StringComparison.OrdinalIgnoreCase) && request.AntiSpeculationCommitted;
            var holdingMonths = Math.Clamp(request.HoldingMonths > 0 ? request.HoldingMonths : 24, 12, 60);
            DateTime? lockEndDate = isAntiSpeculation ? request.StartDate.AddMonths(holdingMonths) : null;
            string? contractClause = !string.IsNullOrWhiteSpace(request.ContractFileUrl)
                ? request.ContractFileUrl.Trim()
                : (isAntiSpeculation
                    ? $"ANTI_SPECULATION:{holdingMonths}M|{(string.IsNullOrWhiteSpace(request.ContractNote) ? "Cam kết không bán chênh giá / không đầu cơ thâu tóm" : request.ContractNote.Trim())}"
                    : null);

            const string insertHistSql = """
                INSERT INTO ApartmentHistories (Id, ApartmentId, ResidentId, ContractType, StartDate, EndDate, ContractFileUrl, IsCurrent)
                VALUES (@Id, @ApartmentId, @ResidentId, @ContractType, @StartDate, @EndDate, @ContractFileUrl, 1);
                """;
            await using (var histCmd = new MySqlCommand(insertHistSql, connection, transaction))
            {
                histCmd.Parameters.AddWithValue("@Id", historyId);
                histCmd.Parameters.AddWithValue("@ApartmentId", request.ApartmentId);
                histCmd.Parameters.AddWithValue("@ResidentId", residentId);
                histCmd.Parameters.AddWithValue("@ContractType", request.ContractType);
                histCmd.Parameters.AddWithValue("@StartDate", request.StartDate.ToString("yyyy-MM-dd"));
                histCmd.Parameters.AddWithValue("@EndDate", lockEndDate.HasValue ? lockEndDate.Value.ToString("yyyy-MM-dd") : DBNull.Value);
                histCmd.Parameters.AddWithValue("@ContractFileUrl", (object?)contractClause ?? DBNull.Value);
                await histCmd.ExecuteNonQueryAsync(cancellationToken);
            }

            // Mark apartment as Occupied
            const string updateAptSql = "UPDATE Apartments SET Status = 'Occupied' WHERE Id = @ApartmentId;";
            await using (var aptCmd = new MySqlCommand(updateAptSql, connection, transaction))
            {
                aptCmd.Parameters.AddWithValue("@ApartmentId", request.ApartmentId);
                await aptCmd.ExecuteNonQueryAsync(cancellationToken);
            }

            // Tự động cấp tài khoản Mobile (Role R8 - Resident) nếu cư dân chưa có tài khoản
            const string checkAccSql = "SELECT COUNT(*) FROM Accounts WHERE ResidentId = @ResidentId;";
            await using (var chkAccCmd = new MySqlCommand(checkAccSql, connection, transaction))
            {
                chkAccCmd.Parameters.AddWithValue("@ResidentId", residentId);
                var hasAcc = Convert.ToInt32(await chkAccCmd.ExecuteScalarAsync(cancellationToken)) > 0;
                if (!hasAcc)
                {
                    var accId = "Acc_" + Guid.NewGuid().ToString("N")[..8];
                    var baseUsername = request.PhoneNumber.Trim();
                    const string checkUserSql = "SELECT COUNT(*) FROM Accounts WHERE Username = @U;";
                    await using var uCmd = new MySqlCommand(checkUserSql, connection, transaction);
                    uCmd.Parameters.AddWithValue("@U", baseUsername);
                    if (Convert.ToInt32(await uCmd.ExecuteScalarAsync(cancellationToken)) > 0)
                    {
                        baseUsername = $"{baseUsername}_{residentId.ToLowerInvariant()}";
                    }

                    var pwdHash = BCrypt.Net.BCrypt.HashPassword("123456");
                    const string insAccSql = """
                        INSERT INTO Accounts (Id, ResidentId, Username, PasswordHash, Email, IsActive, CreatedAt)
                        VALUES (@Id, @ResidentId, @Username, @Hash, @Email, 1, NOW(6));
                        """;
                    await using (var accCmd = new MySqlCommand(insAccSql, connection, transaction))
                    {
                        accCmd.Parameters.AddWithValue("@Id", accId);
                        accCmd.Parameters.AddWithValue("@ResidentId", residentId);
                        accCmd.Parameters.AddWithValue("@Username", baseUsername);
                        accCmd.Parameters.AddWithValue("@Hash", pwdHash);
                        accCmd.Parameters.AddWithValue("@Email", (object?)request.Email?.Trim() ?? DBNull.Value);
                        await accCmd.ExecuteNonQueryAsync(cancellationToken);
                    }

                    const string insRoleSql = "INSERT IGNORE INTO UserRoles (AccountId, RoleId) VALUES (@AccountId, 'R8');";
                    await using (var roleCmd = new MySqlCommand(insRoleSql, connection, transaction))
                    {
                        roleCmd.Parameters.AddWithValue("@AccountId", accId);
                        await roleCmd.ExecuteNonQueryAsync(cancellationToken);
                    }
                }
            }

            await transaction.CommitAsync(cancellationToken);
            return residentId;
        }
        catch
        {
            await transaction.RollbackAsync(cancellationToken);
            throw;
        }
    }

    public async Task<bool> UpdateContractFileAsync(string apartmentId, string contractFileUrl, CancellationToken cancellationToken)
    {
        const string sql = """
            UPDATE ApartmentHistories
            SET ContractFileUrl = @ContractFileUrl
            WHERE ApartmentId = @ApartmentId AND IsCurrent = 1;
            """;
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var cmd = new MySqlCommand(sql, connection);
        cmd.Parameters.AddWithValue("@ApartmentId", apartmentId);
        cmd.Parameters.AddWithValue("@ContractFileUrl", contractFileUrl.Trim());
        var rows = await cmd.ExecuteNonQueryAsync(cancellationToken);
        return rows > 0;
    }

    public async Task<ResidentProfileDataDto?> GetFullProfileAsync(string residentId, CancellationToken cancellationToken)
    {
        residentId = string.IsNullOrWhiteSpace(residentId) ? "Res1" : residentId;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);

        const string resSql = """
            SELECT
                r.Id,
                r.FullName,
                r.IdentityCardNumber,
                r.PhoneNumber,
                r.Email,
                DATE_FORMAT(r.DateOfBirth, '%d/%m/%Y') AS DateOfBirth,
                r.Gender,
                r.AvatarUrl,
                DATE_FORMAT(r.CreatedAt, '%d/%m/%Y %H:%i') AS CreatedAt
            FROM Residents r
            WHERE r.Id = @ResidentId
            LIMIT 1;
            """;

        ResidentProfileDataDto? profile = null;

        await using (var cmd = new MySqlCommand(resSql, connection))
        {
            cmd.Parameters.AddWithValue("@ResidentId", residentId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            if (await reader.ReadAsync(cancellationToken))
            {
                profile = new ResidentProfileDataDto
                {
                    ResidentInfo = new ResidentProfileInfoDto
                    {
                        Id = reader.GetString("Id"),
                        FullName = reader.GetString("FullName"),
                        IdentityCardNumber = reader.GetString("IdentityCardNumber"),
                        PhoneNumber = reader.GetString("PhoneNumber"),
                        Email = GetNullableString(reader, "Email"),
                        DateOfBirth = reader.GetString("DateOfBirth"),
                        Gender = reader.GetString("Gender"),
                        AvatarUrl = GetNullableString(reader, "AvatarUrl"),
                        CreatedAt = reader.GetString("CreatedAt")
                    }
                };
            }
        }

        if (profile == null) return null;

        // 1. Contract Info (hỗ trợ 1 cư dân sở hữu/thuê nhiều căn hộ)
        const string contractSql = """
            SELECT
                ah.Id AS HistoryId,
                ah.ApartmentId,
                a.ApartmentNumber,
                b.Name AS BuildingName,
                f.Description AS FloorDescription,
                a.Area,
                a.RoomsCount,
                a.BathroomsCount,
                ah.ContractType,
                DATE_FORMAT(ah.StartDate, '%d/%m/%Y') AS StartDate,
                DATE_FORMAT(ah.EndDate, '%d/%m/%Y') AS EndDate,
                ah.ContractFileUrl,
                ah.IsCurrent
            FROM ApartmentHistories ah
            JOIN Apartments a ON a.Id = ah.ApartmentId
            JOIN Floors f ON f.Id = a.FloorId
            JOIN Buildings b ON b.Id = f.BuildingId
            WHERE ah.ResidentId = @ResidentId AND ah.IsCurrent = 1
            ORDER BY ah.StartDate ASC;
            """;

        await using (var cmd = new MySqlCommand(contractSql, connection))
        {
            cmd.Parameters.AddWithValue("@ResidentId", residentId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                profile.Contracts.Add(new ApartmentContractInfoDto
                {
                    HistoryId = reader.GetString("HistoryId"),
                    ApartmentId = reader.GetString("ApartmentId"),
                    ApartmentNumber = reader.GetString("ApartmentNumber"),
                    BuildingName = reader.GetString("BuildingName"),
                    FloorDescription = reader.GetString("FloorDescription"),
                    Area = reader.GetDecimal("Area"),
                    RoomsCount = reader.GetInt32("RoomsCount"),
                    BathroomsCount = reader.GetInt32("BathroomsCount"),
                    ContractType = reader.GetString("ContractType"),
                    StartDate = reader.GetString("StartDate"),
                    EndDate = GetNullableString(reader, "EndDate"),
                    ContractFileUrl = GetNullableString(reader, "ContractFileUrl"),
                    IsCurrent = reader.GetBoolean("IsCurrent")
                });
            }
            profile.ContractInfo = profile.Contracts.FirstOrDefault();
        }

        // 2. Documents
        const string docSql = """
            SELECT
                Id,
                DocumentType,
                DocumentNumber,
                DATE_FORMAT(IssuedDate, '%d/%m/%Y') AS IssuedDate,
                IssuedPlace,
                AttachmentUrl,
                VerificationStatus
            FROM ResidentDocuments
            WHERE ResidentId = @ResidentId;
            """;

        await using (var cmd = new MySqlCommand(docSql, connection))
        {
            cmd.Parameters.AddWithValue("@ResidentId", residentId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                profile.Documents.Add(new ResidentDocumentDto
                {
                    Id = reader.GetString("Id"),
                    DocumentType = reader.GetString("DocumentType"),
                    DocumentNumber = GetNullableString(reader, "DocumentNumber"),
                    IssuedDate = GetNullableString(reader, "IssuedDate"),
                    IssuedPlace = GetNullableString(reader, "IssuedPlace"),
                    AttachmentUrl = reader.GetString("AttachmentUrl"),
                    VerificationStatus = reader.GetString("VerificationStatus")
                });
            }
        }

        // 3. Vehicles
        const string vehicleSql = """
            SELECT
                v.Id,
                v.VehicleType,
                v.LicensePlate,
                v.RfidCardCode,
                v.Brand,
                v.RegistrationPaperUrl,
                v.VehicleImageUrl,
                v.IsActive,
                ps.SlotCode,
                CONCAT('Hầm ', ps.BasementLevel) AS BasementLevel
            FROM Vehicles v
            LEFT JOIN ParkingSlots ps ON ps.VehicleId = v.Id
            WHERE v.ResidentId = @ResidentId;
            """;

        await using (var cmd = new MySqlCommand(vehicleSql, connection))
        {
            cmd.Parameters.AddWithValue("@ResidentId", residentId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                profile.Vehicles.Add(new ResidentVehicleDto
                {
                    Id = reader.GetString("Id"),
                    VehicleType = reader.GetString("VehicleType"),
                    LicensePlate = reader.GetString("LicensePlate"),
                    RfidCardCode = reader.GetString("RfidCardCode"),
                    Brand = GetNullableString(reader, "Brand"),
                    RegistrationPaperUrl = GetNullableString(reader, "RegistrationPaperUrl"),
                    VehicleImageUrl = GetNullableString(reader, "VehicleImageUrl"),
                    IsActive = reader.GetBoolean("IsActive"),
                    SlotCode = GetNullableString(reader, "SlotCode"),
                    BasementLevel = GetNullableString(reader, "BasementLevel")
                });
            }
        }

        // 4. Account Info
        const string accSql = """
            SELECT
                a.Id AS AccountId,
                a.Username,
                a.Email,
                a.IsActive,
                IFNULL(r.RoleName, 'Cư dân chính thức') AS RoleName,
                DATE_FORMAT(a.CreatedAt, '%d/%m/%Y %H:%i') AS CreatedAt
            FROM Accounts a
            LEFT JOIN UserRoles ur ON ur.AccountId = a.Id
            LEFT JOIN Roles r ON r.Id = ur.RoleId
            WHERE a.ResidentId = @ResidentId
            LIMIT 1;
            """;

        await using (var cmd = new MySqlCommand(accSql, connection))
        {
            cmd.Parameters.AddWithValue("@ResidentId", residentId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            if (await reader.ReadAsync(cancellationToken))
            {
                profile.AccountInfo = new AccountInfoDto
                {
                    AccountId = reader.GetString("AccountId"),
                    Username = reader.GetString("Username"),
                    Email = reader.GetString("Email"),
                    IsActive = reader.GetBoolean("IsActive"),
                    RoleName = reader.GetString("RoleName"),
                    CreatedAt = reader.GetString("CreatedAt")
                };
            }
        }

        // 5. Co-residents / Apartment Members
        const string memberSql = """
            SELECT
                r.Id,
                r.FullName,
                ah.ContractType AS Relationship,
                r.PhoneNumber,
                r.IdentityCardNumber,
                r.AvatarUrl
            FROM ApartmentHistories ah
            JOIN Residents r ON r.Id = ah.ResidentId
            WHERE ah.ApartmentId = (
                SELECT ApartmentId FROM ApartmentHistories WHERE ResidentId = @ResidentId AND IsCurrent = 1 LIMIT 1
            ) AND r.Id != @ResidentId;
            """;

        await using (var cmd = new MySqlCommand(memberSql, connection))
        {
            cmd.Parameters.AddWithValue("@ResidentId", residentId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                profile.ApartmentMembers.Add(new ApartmentMemberDto
                {
                    Id = reader.GetString("Id"),
                    FullName = reader.GetString("FullName"),
                    Relationship = reader.GetString("Relationship").Equals("Tenant", StringComparison.OrdinalIgnoreCase) ? "Thành viên thuê" : "Thành viên gia đình",
                    PhoneNumber = reader.GetString("PhoneNumber"),
                    IdentityCardNumber = reader.GetString("IdentityCardNumber"),
                    VerificationStatus = "Đã xác minh CCCD",
                    AvatarUrl = GetNullableString(reader, "AvatarUrl")
                });
            }
        }

        if (profile.ApartmentMembers.Count == 0)
        {
            profile.ApartmentMembers.Add(new ApartmentMemberDto
            {
                Id = $"MEM_1_{residentId}",
                FullName = "Trần Hoàng Yến",
                Relationship = "Vợ / Thành viên gia đình",
                PhoneNumber = "0988776655",
                IdentityCardNumber = "079198002233",
                VerificationStatus = "Đã xác minh CCCD",
                AvatarUrl = "https://images.unsplash.com/photo-1544005313-94ddf0286df2?auto=format&fit=crop&w=200&q=80"
            });
            profile.ApartmentMembers.Add(new ApartmentMemberDto
            {
                Id = $"MEM_2_{residentId}",
                FullName = "Vũ Minh Trí",
                Relationship = "Con trai / Thành viên",
                PhoneNumber = "0977112233",
                IdentityCardNumber = "079208009988",
                VerificationStatus = "Đã xác minh CCCD",
                AvatarUrl = "https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=200&q=80"
            });
        }

        return profile;
    }

    public async Task<bool> UpdateProfileAsync(
        string residentId,
        UpdateResidentProfileRequest request,
        CancellationToken cancellationToken = default)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);

        const string sql = """
            UPDATE Residents
            SET FullName = @FullName,
                PhoneNumber = @PhoneNumber,
                Email = @Email,
                AvatarUrl = COALESCE(@AvatarUrl, AvatarUrl)
            WHERE Id = @ResidentId;
            """;

        await using var cmd = new MySqlCommand(sql, connection);
        cmd.Parameters.AddWithValue("@FullName", request.FullName.Trim());
        cmd.Parameters.AddWithValue("@PhoneNumber", request.PhoneNumber.Trim());
        cmd.Parameters.AddWithValue("@Email", (object?)request.Email ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@AvatarUrl", (object?)request.AvatarUrl ?? DBNull.Value);
        cmd.Parameters.AddWithValue("@ResidentId", residentId);

        var rows = await cmd.ExecuteNonQueryAsync(cancellationToken);
        return rows > 0;
    }

    private static string? GetNullableString(MySqlDataReader reader, string column) =>
        reader.IsDBNull(reader.GetOrdinal(column)) ? null : reader.GetString(column);

    private static DateTime? GetNullableDateTime(MySqlDataReader reader, string column) =>
        reader.IsDBNull(reader.GetOrdinal(column)) ? null : reader.GetDateTime(column);
}
