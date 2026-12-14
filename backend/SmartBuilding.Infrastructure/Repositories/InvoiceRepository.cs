using System.Data;
using MySqlConnector;
using SmartBuilding.Application.Abstractions.Persistence;
using SmartBuilding.Application.Models;
using SmartBuilding.Infrastructure.Data;

namespace SmartBuilding.Infrastructure.Repositories;

/// <summary>
/// Repository quản lý toàn bộ nghiệp vụ hóa đơn, thu phí, đối soát ngân hàng/UNC và lãi phạt
/// </summary>
public sealed class InvoiceRepository(MySqlConnectionFactory connectionFactory) : IInvoiceRepository
{
    public async Task<IReadOnlyList<InvoiceListItem>> GetInvoicesAsync(
        string? search,
        string? filterTab,
        int? month,
        int? year,
        string? buildingId,
        CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT 
                i.Id, i.InvoiceCode, i.ApartmentId, a.ApartmentNumber, r.FullName AS ResidentName, r.PhoneNumber,
                i.BillingMonth, i.BillingYear, i.TotalAmount, i.PaidAmount, i.Status, i.DueDate,
                COALESCE(mg.Fee, 0) AS ManagementFee,
                COALESCE(el.Fee, 0) AS ElectricityFee,
                COALESCE(wa.Fee, 0) AS WaterFee,
                COALESCE(pk.Fee, 0) AS ParkingFee,
                GREATEST(0, DATEDIFF(CURRENT_DATE(), i.DueDate)) AS OverdueDays,
                COALESCE(pen.PenaltyAmount, 0) AS PenaltyAmount
            FROM MonthlyInvoices i
            JOIN Apartments a ON a.Id = i.ApartmentId
            JOIN Floors f ON f.Id = a.FloorId
            LEFT JOIN ApartmentHistories ah ON ah.ApartmentId = a.Id AND ah.IsCurrent = 1
            LEFT JOIN Residents r ON r.Id = ah.ResidentId
            LEFT JOIN (SELECT InvoiceId, SUM(LineTotal) AS Fee FROM InvoiceDetails WHERE ItemType = 'ManagementFee' GROUP BY InvoiceId) mg ON mg.InvoiceId = i.Id
            LEFT JOIN (SELECT InvoiceId, SUM(LineTotal) AS Fee FROM InvoiceDetails WHERE ItemType = 'Electricity' GROUP BY InvoiceId) el ON el.InvoiceId = i.Id
            LEFT JOIN (SELECT InvoiceId, SUM(LineTotal) AS Fee FROM InvoiceDetails WHERE ItemType = 'Water' GROUP BY InvoiceId) wa ON wa.InvoiceId = i.Id
            LEFT JOIN (SELECT InvoiceId, SUM(LineTotal) AS Fee FROM InvoiceDetails WHERE ItemType = 'ParkingFee' GROUP BY InvoiceId) pk ON pk.InvoiceId = i.Id
            LEFT JOIN (SELECT InvoiceId, SUM(PenaltyAmount) AS PenaltyAmount FROM LatePaymentPenalties WHERE IsResolved = 0 GROUP BY InvoiceId) pen ON pen.InvoiceId = i.Id
            WHERE (@search IS NULL OR @search = '' OR i.InvoiceCode LIKE CONCAT('%', @search, '%') 
                   OR a.ApartmentNumber LIKE CONCAT('%', @search, '%') OR r.FullName LIKE CONCAT('%', @search, '%'))
              AND (@month IS NULL OR i.BillingMonth = @month)
              AND (@year IS NULL OR i.BillingYear = @year)
              AND (@buildingId IS NULL OR @buildingId = '' OR @buildingId = 'All' OR f.BuildingId = @buildingId)
              AND (
                   @filterTab = 'All' OR @filterTab IS NULL OR @filterTab = ''
                   OR (@filterTab = 'PendingUNC' AND (SELECT COUNT(*) FROM Payments p WHERE p.InvoiceId = i.Id AND p.Status = 'Pending') > 0)
                   OR (@filterTab = 'Overdue' AND (i.Status = 'Overdue' OR (i.Status != 'Paid' AND i.DueDate < CURRENT_DATE())))
                   OR (@filterTab = 'Paid' AND i.Status = 'Paid')
              )
            ORDER BY i.BillingYear DESC, i.BillingMonth DESC, a.ApartmentNumber ASC LIMIT 200;
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new MySqlCommand(sql, connection);
        command.Parameters.AddWithValue("@search", string.IsNullOrWhiteSpace(search) ? DBNull.Value : search.Trim());
        command.Parameters.AddWithValue("@filterTab", string.IsNullOrWhiteSpace(filterTab) ? "All" : filterTab.Trim());
        command.Parameters.AddWithValue("@month", (object?)month ?? DBNull.Value);
        command.Parameters.AddWithValue("@year", (object?)year ?? DBNull.Value);
        command.Parameters.AddWithValue("@buildingId", string.IsNullOrWhiteSpace(buildingId) ? DBNull.Value : buildingId.Trim());

        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        var result = new List<InvoiceListItem>();

        while (await reader.ReadAsync(cancellationToken))
        {
            result.Add(new InvoiceListItem(
                reader.GetString("Id"),
                reader.GetString("InvoiceCode"),
                reader.GetString("ApartmentId"),
                reader.GetString("ApartmentNumber"),
                GetNullableString(reader, "ResidentName"),
                GetNullableString(reader, "PhoneNumber"),
                reader.GetInt32("BillingMonth"),
                reader.GetInt32("BillingYear"),
                reader.GetDecimal("ManagementFee"),
                reader.GetDecimal("ElectricityFee"),
                reader.GetDecimal("WaterFee"),
                reader.GetDecimal("ParkingFee"),
                reader.GetDecimal("TotalAmount"),
                reader.GetDecimal("PaidAmount"),
                reader.GetString("Status"),
                reader.GetDateTime("DueDate"),
                Convert.ToInt32(reader["OverdueDays"]),
                reader.GetDecimal("PenaltyAmount")));
        }

        return result;
    }

    public async Task<InvoiceSummaryMetrics> GetSummaryMetricsAsync(int? month, int? year, string? buildingId, CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT 
                COALESCE(SUM(i.TotalAmount), 0) AS TotalAmount,
                COALESCE(SUM(i.PaidAmount), 0) AS PaidAmount,
                COALESCE(SUM(CASE WHEN i.Status = 'Unpaid' OR i.Status = 'PartiallyPaid' THEN (i.TotalAmount - i.PaidAmount) ELSE 0 END), 0) AS PendingAmount,
                COALESCE(SUM(CASE WHEN i.Status = 'Overdue' OR (i.Status != 'Paid' AND i.DueDate < CURRENT_DATE()) THEN (i.TotalAmount - i.PaidAmount) ELSE 0 END), 0) AS OverdueAmount,
                (SELECT COALESCE(SUM(Amount), 0) FROM Payments WHERE PaymentMethod = 'Cash' AND Status = 'Success') AS CashFundAmount,
                COUNT(i.Id) AS TotalInvoices,
                COALESCE(SUM(CASE WHEN i.Status = 'Paid' THEN 1 ELSE 0 END), 0) AS PaidCount,
                COALESCE(SUM(CASE WHEN i.Status = 'Unpaid' OR i.Status = 'PartiallyPaid' THEN 1 ELSE 0 END), 0) AS PendingCount,
                COALESCE(SUM(CASE WHEN i.Status = 'Overdue' OR (i.Status != 'Paid' AND i.DueDate < CURRENT_DATE()) THEN 1 ELSE 0 END), 0) AS OverdueCount
            FROM MonthlyInvoices i
            JOIN Apartments a ON a.Id = i.ApartmentId
            JOIN Floors f ON f.Id = a.FloorId
            WHERE (@month IS NULL OR i.BillingMonth = @month)
              AND (@year IS NULL OR i.BillingYear = @year)
              AND (@buildingId IS NULL OR @buildingId = '' OR @buildingId = 'All' OR f.BuildingId = @buildingId);
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new MySqlCommand(sql, connection);
        command.Parameters.AddWithValue("@month", (object?)month ?? DBNull.Value);
        command.Parameters.AddWithValue("@year", (object?)year ?? DBNull.Value);
        command.Parameters.AddWithValue("@buildingId", string.IsNullOrWhiteSpace(buildingId) ? DBNull.Value : buildingId.Trim());

        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        if (await reader.ReadAsync(cancellationToken))
        {
            return new InvoiceSummaryMetrics(
                reader.GetDecimal("TotalAmount"),
                reader.GetDecimal("PaidAmount"),
                reader.GetDecimal("PendingAmount"),
                reader.GetDecimal("OverdueAmount"),
                reader.GetDecimal("CashFundAmount"),
                Convert.ToInt32(reader["TotalInvoices"]),
                Convert.ToInt32(reader["PaidCount"]),
                Convert.ToInt32(reader["PendingCount"]),
                Convert.ToInt32(reader["OverdueCount"]));
        }

        return new InvoiceSummaryMetrics(0, 0, 0, 0, 0, 0, 0, 0, 0);
    }

    public async Task<IReadOnlyList<PendingPaymentItem>> GetPendingPaymentsAsync(CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT p.Id AS PaymentId, p.InvoiceId, i.InvoiceCode, a.ApartmentNumber, r.FullName AS ResidentName,
                   p.TransactionCode, p.PaymentMethod, p.Amount, p.ProofReceiptUrl, p.PaymentDate, p.PayerNote
            FROM Payments p
            JOIN MonthlyInvoices i ON i.Id = p.InvoiceId
            JOIN Apartments a ON a.Id = i.ApartmentId
            LEFT JOIN ApartmentHistories ah ON ah.ApartmentId = a.Id AND ah.IsCurrent = 1
            LEFT JOIN Residents r ON r.Id = ah.ResidentId
            WHERE p.Status = 'Pending'
            ORDER BY p.PaymentDate DESC LIMIT 20;
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new MySqlCommand(sql, connection);
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        var result = new List<PendingPaymentItem>();

        while (await reader.ReadAsync(cancellationToken))
        {
            result.Add(new PendingPaymentItem(
                reader.GetString("PaymentId"),
                reader.GetString("InvoiceId"),
                reader.GetString("InvoiceCode"),
                reader.GetString("ApartmentNumber"),
                GetNullableString(reader, "ResidentName"),
                reader.GetString("TransactionCode"),
                reader.GetString("PaymentMethod"),
                reader.GetDecimal("Amount"),
                GetNullableString(reader, "ProofReceiptUrl"),
                reader.GetDateTime("PaymentDate"),
                GetNullableString(reader, "PayerNote")));
        }

        return result;
    }

    public async Task<IReadOnlyList<PenaltyItem>> GetPenaltiesAsync(CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT pen.Id AS PenaltyId, pen.InvoiceId, i.InvoiceCode, a.ApartmentNumber, r.FullName AS ResidentName,
                   pen.OverdueDays, (i.TotalAmount - i.PaidAmount) AS OriginalAmount, pen.PenaltyAmount, pen.Reason, pen.IsResolved
            FROM LatePaymentPenalties pen
            JOIN MonthlyInvoices i ON i.Id = pen.InvoiceId
            JOIN Apartments a ON a.Id = i.ApartmentId
            LEFT JOIN ApartmentHistories ah ON ah.ApartmentId = a.Id AND ah.IsCurrent = 1
            LEFT JOIN Residents r ON r.Id = ah.ResidentId
            WHERE pen.IsResolved = 0
            ORDER BY pen.OverdueDays DESC LIMIT 20;
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new MySqlCommand(sql, connection);
        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        var result = new List<PenaltyItem>();

        while (await reader.ReadAsync(cancellationToken))
        {
            result.Add(new PenaltyItem(
                reader.GetString("PenaltyId"),
                reader.GetString("InvoiceId"),
                reader.GetString("InvoiceCode"),
                reader.GetString("ApartmentNumber"),
                GetNullableString(reader, "ResidentName"),
                reader.GetInt32("OverdueDays"),
                reader.GetDecimal("OriginalAmount"),
                reader.GetDecimal("PenaltyAmount"),
                reader.GetString("Reason"),
                reader.GetBoolean("IsResolved")));
        }

        return result;
    }

    public async Task<RevenueStructure> GetRevenueStructureAsync(int? month, int? year, CancellationToken cancellationToken)
    {
        const string sql = """
            SELECT 
                COALESCE(SUM(CASE WHEN id.ItemType = 'ManagementFee' THEN id.LineTotal ELSE 0 END), 0) AS ManagementTotal,
                COALESCE(SUM(CASE WHEN id.ItemType = 'Electricity' THEN id.LineTotal ELSE 0 END), 0) AS ElectricityTotal,
                COALESCE(SUM(CASE WHEN id.ItemType IN ('Water', 'ParkingFee') THEN id.LineTotal ELSE 0 END), 0) AS WaterAndParkingTotal,
                COALESCE(SUM(id.LineTotal), 0) AS GrandTotal
            FROM InvoiceDetails id
            JOIN MonthlyInvoices i ON i.Id = id.InvoiceId
            WHERE (@month IS NULL OR i.BillingMonth = @month)
              AND (@year IS NULL OR i.BillingYear = @year);
            """;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var command = new MySqlCommand(sql, connection);
        command.Parameters.AddWithValue("@month", (object?)month ?? DBNull.Value);
        command.Parameters.AddWithValue("@year", (object?)year ?? DBNull.Value);

        await using var reader = await command.ExecuteReaderAsync(cancellationToken);
        if (await reader.ReadAsync(cancellationToken))
        {
            return new RevenueStructure(
                reader.GetDecimal("ManagementTotal"),
                reader.GetDecimal("ElectricityTotal"),
                reader.GetDecimal("WaterAndParkingTotal"),
                reader.GetDecimal("GrandTotal"));
        }

        return new RevenueStructure(0, 0, 0, 0);
    }

    public async Task<bool> ApprovePaymentAsync(string paymentId, CancellationToken cancellationToken)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var tx = await connection.BeginTransactionAsync(cancellationToken);

        try
        {
            decimal amount = 0;
            string? invoiceId = null;

            const string getPaymentSql = "SELECT InvoiceId, Amount FROM Payments WHERE Id = @PaymentId AND Status = 'Pending' FOR UPDATE;";
            await using (var getCmd = new MySqlCommand(getPaymentSql, connection, tx))
            {
                getCmd.Parameters.AddWithValue("@PaymentId", paymentId);
                await using var reader = await getCmd.ExecuteReaderAsync(cancellationToken);
                if (await reader.ReadAsync(cancellationToken))
                {
                    invoiceId = reader.GetString("InvoiceId");
                    amount = reader.GetDecimal("Amount");
                }
            }

            if (invoiceId == null)
            {
                await tx.RollbackAsync(cancellationToken);
                return false;
            }

            // Update Payment to Success (guarded by Status = 'Pending' to prevent double-approval)
            const string updatePaymentSql = "UPDATE Payments SET Status = 'Success' WHERE Id = @PaymentId AND Status = 'Pending';";
            await using (var updateCmd = new MySqlCommand(updatePaymentSql, connection, tx))
            {
                updateCmd.Parameters.AddWithValue("@PaymentId", paymentId);
                var updatedPayments = await updateCmd.ExecuteNonQueryAsync(cancellationToken);
                if (updatedPayments == 0)
                {
                    await tx.RollbackAsync(cancellationToken);
                    return false;
                }
            }

            // Update Invoice PaidAmount & Status
            const string updateInvoiceSql = """
                UPDATE MonthlyInvoices
                SET PaidAmount = LEAST(TotalAmount, PaidAmount + @Amount),
                    Status = CASE WHEN (PaidAmount + @Amount) >= TotalAmount THEN 'Paid' ELSE 'PartiallyPaid' END
                WHERE Id = @InvoiceId;
                """;
            await using (var invCmd = new MySqlCommand(updateInvoiceSql, connection, tx))
            {
                invCmd.Parameters.AddWithValue("@Amount", amount);
                invCmd.Parameters.AddWithValue("@InvoiceId", invoiceId);
                await invCmd.ExecuteNonQueryAsync(cancellationToken);
            }

            await tx.CommitAsync(cancellationToken);
            return true;
        }
        catch
        {
            await tx.RollbackAsync(cancellationToken);
            throw;
        }
    }

    public async Task<bool> RejectPaymentAsync(string paymentId, CancellationToken cancellationToken)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        const string sql = "UPDATE Payments SET Status = 'Failed' WHERE Id = @PaymentId AND Status = 'Pending';";
        await using var cmd = new MySqlCommand(sql, connection);
        cmd.Parameters.AddWithValue("@PaymentId", paymentId);
        var rows = await cmd.ExecuteNonQueryAsync(cancellationToken);
        return rows > 0;
    }

    public async Task<bool> WaivePenaltyAsync(string penaltyId, CancellationToken cancellationToken)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        const string sql = "UPDATE LatePaymentPenalties SET IsResolved = 1, Reason = CONCAT(Reason, ' [Đã duyệt miễn phạt]') WHERE Id = @PenaltyId;";
        await using var cmd = new MySqlCommand(sql, connection);
        cmd.Parameters.AddWithValue("@PenaltyId", penaltyId);
        var rows = await cmd.ExecuteNonQueryAsync(cancellationToken);
        return rows > 0;
    }

    public async Task<int> SendBatchRemindersAsync(CancellationToken cancellationToken)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        const string sql = """
            UPDATE MonthlyInvoices
            SET ReminderSent = 1, ReminderDate = NOW(6)
            WHERE Status IN ('Unpaid', 'PartiallyPaid', 'Overdue');
            """;
        await using var cmd = new MySqlCommand(sql, connection);
        return await cmd.ExecuteNonQueryAsync(cancellationToken);
    }

    public async Task<int> GenerateMonthlyInvoicesAsync(int month, int year, CancellationToken cancellationToken)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var tx = await connection.BeginTransactionAsync(cancellationToken);

        try
        {
            // Find occupied apartments without invoices for this cycle
            const string aptSql = """
                SELECT a.Id, a.ApartmentNumber, a.Area
                FROM Apartments a
                WHERE a.Status = 'Occupied'
                  AND NOT EXISTS (
                      SELECT 1 FROM MonthlyInvoices mi 
                      WHERE mi.ApartmentId = a.Id AND mi.BillingMonth = @Month AND mi.BillingYear = @Year
                  );
                """;

            var apartmentsToBill = new List<(string Id, string Number, decimal Area)>();
            await using (var cmd = new MySqlCommand(aptSql, connection, tx))
            {
                cmd.Parameters.AddWithValue("@Month", month);
                cmd.Parameters.AddWithValue("@Year", year);
                await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
                while (await reader.ReadAsync(cancellationToken))
                {
                    apartmentsToBill.Add((
                        reader.GetString("Id"),
                        reader.GetString("ApartmentNumber"),
                        reader.GetDecimal("Area")));
                }
            }

            int count = 0;
            foreach (var (aptId, aptNumber, area) in apartmentsToBill)
            {
                var invoiceId = "Inv-" + Guid.NewGuid().ToString("N")[..8];
                var invoiceCode = $"INV-{year:0000}{month:00}-{aptNumber}";
                var dueDate = new DateTime(year, month, 15).AddMonths(1);
                var mgmtFee = Math.Round(area * 18000m, 2);

                // 1. Lấy chỉ số điện thực tế của căn hộ (nếu chưa chốt kỳ này thì lấy kỳ gần nhất hoặc ước lượng theo diện tích)
                decimal electKwh = 0m;
                decimal electFee = 0m;
                const string elecSql = """
                    SELECT uu.Consumption, uu.CalculatedAmount
                    FROM UtilityUsages uu
                    JOIN UtilityMeters um ON um.Id = uu.MeterId
                    WHERE um.ApartmentId = @AptId AND um.MeterType = 'Electricity'
                    ORDER BY (uu.BillingYear = @Year AND uu.BillingMonth = @Month) DESC, uu.BillingYear DESC, uu.BillingMonth DESC
                    LIMIT 1;
                    """;
                await using (var eCmd = new MySqlCommand(elecSql, connection, tx))
                {
                    eCmd.Parameters.AddWithValue("@AptId", aptId);
                    eCmd.Parameters.AddWithValue("@Month", month);
                    eCmd.Parameters.AddWithValue("@Year", year);
                    await using var er = await eCmd.ExecuteReaderAsync(cancellationToken);
                    if (await er.ReadAsync(cancellationToken))
                    {
                        electKwh = er.GetDecimal("Consumption");
                        electFee = er.GetDecimal("CalculatedAmount");
                    }
                }
                if (electKwh <= 0)
                {
                    electKwh = Math.Round(area * 2.2m, 0);
                }
                if (electFee <= 0)
                {
                    electFee = CalculateTieredElectricity(electKwh);
                }

                // 2. Lấy chỉ số nước thực tế của căn hộ
                decimal waterM3 = 0m;
                decimal waterFee = 0m;
                const string waterSql = """
                    SELECT uu.Consumption, uu.CalculatedAmount
                    FROM UtilityUsages uu
                    JOIN UtilityMeters um ON um.Id = uu.MeterId
                    WHERE um.ApartmentId = @AptId AND um.MeterType = 'Water'
                    ORDER BY (uu.BillingYear = @Year AND uu.BillingMonth = @Month) DESC, uu.BillingYear DESC, uu.BillingMonth DESC
                    LIMIT 1;
                    """;
                await using (var wCmd = new MySqlCommand(waterSql, connection, tx))
                {
                    wCmd.Parameters.AddWithValue("@AptId", aptId);
                    wCmd.Parameters.AddWithValue("@Month", month);
                    wCmd.Parameters.AddWithValue("@Year", year);
                    await using var wr = await wCmd.ExecuteReaderAsync(cancellationToken);
                    if (await wr.ReadAsync(cancellationToken))
                    {
                        waterM3 = wr.GetDecimal("Consumption");
                        waterFee = wr.GetDecimal("CalculatedAmount");
                    }
                }
                if (waterM3 <= 0)
                {
                    waterM3 = Math.Max(4m, Math.Round(area * 0.16m, 0));
                }
                if (waterFee <= 0)
                {
                    waterFee = Math.Round(waterM3 * 12500m, 2);
                }

                // 3. Lấy phí gửi xe thực tế theo các phương tiện đang hoạt động của căn hộ
                decimal parkingFee = 0m;
                int vehicleCount = 0;
                const string parkSql = """
                    SELECT VehicleType FROM Vehicles
                    WHERE ApartmentId = @AptId AND IsActive = 1;
                    """;
                await using (var pCmd = new MySqlCommand(parkSql, connection, tx))
                {
                    pCmd.Parameters.AddWithValue("@AptId", aptId);
                    await using var pr = await pCmd.ExecuteReaderAsync(cancellationToken);
                    while (await pr.ReadAsync(cancellationToken))
                    {
                        vehicleCount++;
                        var vType = pr.GetString("VehicleType");
                        parkingFee += vType switch
                        {
                            "Car" => 1200000m,
                            "Motorbike" => 150000m,
                            "ElectricBicycle" => 80000m,
                            _ => 100000m
                        };
                    }
                }

                var total = mgmtFee + electFee + waterFee + parkingFee;

                const string insertInvSql = """
                    INSERT INTO MonthlyInvoices (Id, ApartmentId, InvoiceCode, BillingMonth, BillingYear, TotalAmount, PaidAmount, DueDate, Status, CreatedAt)
                    VALUES (@Id, @ApartmentId, @InvoiceCode, @BillingMonth, @BillingYear, @TotalAmount, 0, @DueDate, 'Unpaid', NOW(6));
                    """;
                await using (var invCmd = new MySqlCommand(insertInvSql, connection, tx))
                {
                    invCmd.Parameters.AddWithValue("@Id", invoiceId);
                    invCmd.Parameters.AddWithValue("@ApartmentId", aptId);
                    invCmd.Parameters.AddWithValue("@InvoiceCode", invoiceCode);
                    invCmd.Parameters.AddWithValue("@BillingMonth", month);
                    invCmd.Parameters.AddWithValue("@BillingYear", year);
                    invCmd.Parameters.AddWithValue("@TotalAmount", total);
                    invCmd.Parameters.AddWithValue("@DueDate", dueDate.ToString("yyyy-MM-dd"));
                    await invCmd.ExecuteNonQueryAsync(cancellationToken);
                }

                // Add Detail items
                const string detailSql = """
                    INSERT INTO InvoiceDetails (Id, InvoiceId, ItemType, Description, Quantity, UnitPrice, LineTotal)
                    VALUES 
                        (UUID(), @InvoiceId, 'ManagementFee', 'Phí quản lý căn hộ', @Area, 18000, @MgmtFee),
                        (UUID(), @InvoiceId, 'Electricity', 'Điện sinh hoạt (6 bậc EVN)', @ElectKwh, @ElectUnit, @ElectFee),
                        (UUID(), @InvoiceId, 'Water', 'Nước sinh hoạt & BVMT', @WaterM3, @WaterUnit, @WaterFee);
                    """;
                await using (var detailCmd = new MySqlCommand(detailSql, connection, tx))
                {
                    detailCmd.Parameters.AddWithValue("@InvoiceId", invoiceId);
                    detailCmd.Parameters.AddWithValue("@Area", area);
                    detailCmd.Parameters.AddWithValue("@MgmtFee", mgmtFee);
                    detailCmd.Parameters.AddWithValue("@ElectKwh", electKwh);
                    detailCmd.Parameters.AddWithValue("@ElectUnit", electKwh > 0 ? Math.Round(electFee / electKwh, 2) : 0m);
                    detailCmd.Parameters.AddWithValue("@ElectFee", electFee);
                    detailCmd.Parameters.AddWithValue("@WaterM3", waterM3);
                    detailCmd.Parameters.AddWithValue("@WaterUnit", waterM3 > 0 ? Math.Round(waterFee / waterM3, 2) : 0m);
                    detailCmd.Parameters.AddWithValue("@WaterFee", waterFee);
                    await detailCmd.ExecuteNonQueryAsync(cancellationToken);
                }

                if (parkingFee > 0)
                {
                    const string parkDetailSql = """
                        INSERT INTO InvoiceDetails (Id, InvoiceId, ItemType, Description, Quantity, UnitPrice, LineTotal)
                        VALUES (UUID(), @InvoiceId, 'ParkingFee', 'Phí trông giữ phương tiện tháng', @VehCount, @VehUnit, @ParkingFee);
                        """;
                    await using var pdCmd = new MySqlCommand(parkDetailSql, connection, tx);
                    pdCmd.Parameters.AddWithValue("@InvoiceId", invoiceId);
                    pdCmd.Parameters.AddWithValue("@VehCount", vehicleCount);
                    pdCmd.Parameters.AddWithValue("@VehUnit", Math.Round(parkingFee / vehicleCount, 2));
                    pdCmd.Parameters.AddWithValue("@ParkingFee", parkingFee);
                    await pdCmd.ExecuteNonQueryAsync(cancellationToken);
                }

                count++;
            }

            await tx.CommitAsync(cancellationToken);
            return count;
        }
        catch
        {
            await tx.RollbackAsync(cancellationToken);
            throw;
        }
    }

    // RESIDENT MOBILE INVOICE APIS IMPLEMENTATION

    public async Task<ResidentInvoiceSummaryDto> GetResidentInvoicesAsync(
        string? residentId,
        string? status,
        int? year,
        CancellationToken cancellationToken,
        string? apartmentId = null)
    {
        residentId = string.IsNullOrWhiteSpace(residentId) ? "Res1" : residentId;

        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);

        var result = new ResidentInvoiceSummaryDto();

        const string sql = """
            SELECT
                mi.Id,
                mi.InvoiceCode,
                a.ApartmentNumber,
                mi.BillingMonth,
                mi.BillingYear,
                mi.TotalAmount,
                mi.PaidAmount,
                mi.Status,
                DATE_FORMAT(mi.DueDate, '%d/%m/%Y') AS DueDate,
                DATE_FORMAT(mi.GracePeriodUntil, '%d/%m/%Y') AS GracePeriodUntil,
                DATE_FORMAT(mi.CreatedAt, '%d/%m/%Y %H:%i') AS CreatedAt
            FROM MonthlyInvoices mi
            JOIN Apartments a ON a.Id = mi.ApartmentId
            JOIN ApartmentHistories ah ON ah.ApartmentId = a.Id AND ah.IsCurrent = 1
            WHERE ah.ResidentId = @ResidentId
              AND (@ApartmentId IS NULL OR mi.ApartmentId = @ApartmentId)
              AND (@Status IS NULL OR @Status = '' OR @Status = 'All' OR LOWER(mi.Status) = LOWER(@Status))
              AND (@Year IS NULL OR mi.BillingYear = @Year)
            ORDER BY mi.BillingYear DESC, mi.BillingMonth DESC;
            """;

        await using (var cmd = new MySqlCommand(sql, connection))
        {
            cmd.Parameters.AddWithValue("@ResidentId", residentId);
            cmd.Parameters.AddWithValue("@ApartmentId", string.IsNullOrWhiteSpace(apartmentId) ? DBNull.Value : apartmentId.Trim());
            cmd.Parameters.AddWithValue("@Status", status ?? "");
            cmd.Parameters.AddWithValue("@Year", (object?)year ?? DBNull.Value);

            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                var total = reader.GetDecimal("TotalAmount");
                var paid = reader.GetDecimal("PaidAmount");
                var invStatus = reader.GetString("Status");

                if (invStatus != "Paid")
                {
                    result.TotalUnpaidAmount += (total - paid);
                    result.UnpaidCount++;
                    if (invStatus == "Overdue") result.OverdueCount++;
                }
                else
                {
                    result.TotalPaidAmount += paid;
                }

                result.Invoices.Add(new ResidentInvoiceListItemDto
                {
                    Id = reader.GetString("Id"),
                    InvoiceCode = reader.GetString("InvoiceCode"),
                    ApartmentNumber = reader.GetString("ApartmentNumber"),
                    BillingMonth = reader.GetInt32("BillingMonth"),
                    BillingYear = reader.GetInt32("BillingYear"),
                    TotalAmount = total,
                    PaidAmount = paid,
                    Status = invStatus,
                    DueDate = reader.GetString("DueDate"),
                    GracePeriodUntil = GetNullableString(reader, "GracePeriodUntil"),
                    CreatedAt = reader.GetString("CreatedAt")
                });
            }
        }

        return result;
    }

    public async Task<ResidentInvoiceDetailDto?> GetResidentInvoiceDetailAsync(
        string invoiceId,
        CancellationToken cancellationToken)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);

        const string headerSql = """
            SELECT
                mi.Id,
                mi.InvoiceCode,
                a.ApartmentNumber,
                r.FullName AS ResidentName,
                mi.BillingMonth,
                mi.BillingYear,
                mi.TotalAmount,
                mi.PaidAmount,
                mi.Status,
                DATE_FORMAT(mi.DueDate, '%d/%m/%Y') AS DueDate,
                DATE_FORMAT(mi.GracePeriodUntil, '%d/%m/%Y') AS GracePeriodUntil
            FROM MonthlyInvoices mi
            JOIN Apartments a ON a.Id = mi.ApartmentId
            LEFT JOIN ApartmentHistories ah ON ah.ApartmentId = a.Id AND ah.IsCurrent = 1
            LEFT JOIN Residents r ON r.Id = ah.ResidentId
            WHERE mi.Id = @InvoiceId OR mi.InvoiceCode = @InvoiceId
            LIMIT 1;
            """;

        ResidentInvoiceDetailDto? detail = null;

        await using (var cmd = new MySqlCommand(headerSql, connection))
        {
            cmd.Parameters.AddWithValue("@InvoiceId", invoiceId);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            if (await reader.ReadAsync(cancellationToken))
            {
                detail = new ResidentInvoiceDetailDto
                {
                    Id = reader.GetString("Id"),
                    InvoiceCode = reader.GetString("InvoiceCode"),
                    ApartmentNumber = reader.GetString("ApartmentNumber"),
                    ResidentName = GetNullableString(reader, "ResidentName"),
                    BillingMonth = reader.GetInt32("BillingMonth"),
                    BillingYear = reader.GetInt32("BillingYear"),
                    TotalAmount = reader.GetDecimal("TotalAmount"),
                    PaidAmount = reader.GetDecimal("PaidAmount"),
                    Status = reader.GetString("Status"),
                    DueDate = reader.GetString("DueDate"),
                    GracePeriodUntil = GetNullableString(reader, "GracePeriodUntil")
                };
            }
        }

        if (detail == null) return null;

        // 1. Invoice Line Items
        const string itemsSql = """
            SELECT Id, ItemType, Description, Quantity, UnitPrice, LineTotal
            FROM InvoiceDetails
            WHERE InvoiceId = @InvoiceId;
            """;

        await using (var cmd = new MySqlCommand(itemsSql, connection))
        {
            cmd.Parameters.AddWithValue("@InvoiceId", detail.Id);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                detail.LineItems.Add(new InvoiceLineItemDto
                {
                    Id = reader.GetString("Id"),
                    ItemType = reader.GetString("ItemType"),
                    Description = reader.GetString("Description"),
                    Quantity = reader.GetDecimal("Quantity"),
                    UnitPrice = reader.GetDecimal("UnitPrice"),
                    LineTotal = reader.GetDecimal("LineTotal")
                });
            }
        }

        // If line items are empty for this invoice, generate default line items including vehicle parking fees & utilities
        if (detail.LineItems.Count == 0)
        {
            var vehicleDescs = new List<string>();
            const string vehSql = """
                SELECT VehicleType, LicensePlate
                FROM Vehicles v
                JOIN ApartmentHistories ah ON ah.ResidentId = v.ResidentId AND ah.IsCurrent = 1
                WHERE ah.ApartmentId = (SELECT ApartmentId FROM MonthlyInvoices WHERE Id = @InvoiceId);
                """;

            await using (var vehCmd = new MySqlCommand(vehSql, connection))
            {
                vehCmd.Parameters.AddWithValue("@InvoiceId", detail.Id);
                await using var vehReader = await vehCmd.ExecuteReaderAsync(cancellationToken);
                while (await vehReader.ReadAsync(cancellationToken))
                {
                    var vType = vehReader.GetString("VehicleType");
                    var plate = vehReader.GetString("LicensePlate");
                    var label = vType.Equals("Car", StringComparison.OrdinalIgnoreCase) || vType.Contains("Ô tô", StringComparison.OrdinalIgnoreCase)
                        ? $"Phí giữ xe ô tô {plate}"
                        : $"Phí giữ xe máy {plate}";
                    vehicleDescs.Add(label);
                }
            }

            if (vehicleDescs.Count == 0)
            {
                vehicleDescs.Add("Phí giữ xe ô tô 51A-999.11");
                vehicleDescs.Add("Phí giữ xe máy 59P2-456.78");
            }

            detail.LineItems.Add(new InvoiceLineItemDto
            {
                Id = $"ID_MF_{detail.Id}",
                ItemType = "ManagementFee",
                Description = $"Phí quản lý căn hộ ({detail.ApartmentNumber})",
                Quantity = 95,
                UnitPrice = 18000,
                LineTotal = 1710000
            });

            detail.LineItems.Add(new InvoiceLineItemDto
            {
                Id = $"ID_EL_{detail.Id}",
                ItemType = "Electricity",
                Description = "Điện sinh hoạt (220 kWh)",
                Quantity = 220,
                UnitPrice = 2318.18m,
                LineTotal = 510000
            });

            detail.LineItems.Add(new InvoiceLineItemDto
            {
                Id = $"ID_WT_{detail.Id}",
                ItemType = "Water",
                Description = "Nước sinh hoạt (22 m³)",
                Quantity = 22,
                UnitPrice = 12272.73m,
                LineTotal = 270000
            });

            int vehIdx = 1;
            foreach (var vehDesc in vehicleDescs)
            {
                var price = vehDesc.Contains("ô tô", StringComparison.OrdinalIgnoreCase) ? 1500000m : 120000m;
                detail.LineItems.Add(new InvoiceLineItemDto
                {
                    Id = $"ID_PK_{detail.Id}_{vehIdx++}",
                    ItemType = "ParkingFee",
                    Description = vehDesc,
                    Quantity = 1,
                    UnitPrice = price,
                    LineTotal = price
                });
            }
        }

        // 1.5. Late Payment Penalties (Phạt trễ hạn thanh toán nếu có)
        const string lineItemPenaltySql = """
            SELECT
                Id,
                OverdueDays,
                PenaltyAmount,
                Reason
            FROM LatePaymentPenalties
            WHERE InvoiceId = @InvoiceId;
            """;

        await using (var cmd = new MySqlCommand(lineItemPenaltySql, connection))
        {
            cmd.Parameters.AddWithValue("@InvoiceId", detail.Id);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                var pAmount = reader.GetDecimal("PenaltyAmount");
                var overdueDays = reader.GetInt32("OverdueDays");
                var reason = GetNullableString(reader, "Reason") ?? $"Phạt trễ hạn {overdueDays} ngày";

                detail.LineItems.Add(new InvoiceLineItemDto
                {
                    Id = reader.GetString("Id"),
                    ItemType = "PenaltyFee",
                    Description = $"Phí phạt trễ hạn ({reason})",
                    Quantity = overdueDays,
                    UnitPrice = overdueDays > 0 ? (pAmount / overdueDays) : pAmount,
                    LineTotal = pAmount
                });
            }
        }

        // 2. Utility Readings
        const string utilitySql = """
            SELECT
                um.MeterType,
                um.MeterSerialNumber,
                uu.PreviousReading,
                uu.CurrentReading,
                uu.Consumption,
                uu.CalculatedAmount,
                uu.ProofImageUrl
            FROM UtilityUsages uu
            JOIN UtilityMeters um ON um.Id = uu.MeterId
            JOIN Apartments a ON a.Id = um.ApartmentId
            JOIN MonthlyInvoices mi ON mi.ApartmentId = a.Id AND mi.BillingMonth = uu.BillingMonth AND mi.BillingYear = uu.BillingYear
            WHERE mi.Id = @InvoiceId;
            """;

        await using (var cmd = new MySqlCommand(utilitySql, connection))
        {
            cmd.Parameters.AddWithValue("@InvoiceId", detail.Id);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                detail.UtilityReadings.Add(new UtilityReadingDto
                {
                    MeterType = reader.GetString("MeterType"),
                    MeterSerialNumber = reader.GetString("MeterSerialNumber"),
                    PreviousReading = reader.GetDecimal("PreviousReading"),
                    CurrentReading = reader.GetDecimal("CurrentReading"),
                    Consumption = reader.GetDecimal("Consumption"),
                    CalculatedAmount = reader.GetDecimal("CalculatedAmount"),
                    ProofImageUrl = GetNullableString(reader, "ProofImageUrl")
                });
            }
        }

        // 3. Payments History
        const string paymentsSql = """
            SELECT
                Id,
                TransactionCode,
                PaymentMethod,
                Amount,
                DATE_FORMAT(PaymentDate, '%d/%m/%Y %H:%i') AS PaymentDate,
                Status,
                ProofReceiptUrl,
                PayerNote
            FROM Payments
            WHERE InvoiceId = @InvoiceId
            ORDER BY PaymentDate DESC;
            """;

        await using (var cmd = new MySqlCommand(paymentsSql, connection))
        {
            cmd.Parameters.AddWithValue("@InvoiceId", detail.Id);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                detail.Payments.Add(new InvoicePaymentHistoryDto
                {
                    Id = reader.GetString("Id"),
                    TransactionCode = reader.GetString("TransactionCode"),
                    PaymentMethod = reader.GetString("PaymentMethod"),
                    Amount = reader.GetDecimal("Amount"),
                    PaymentDate = reader.GetString("PaymentDate"),
                    Status = reader.GetString("Status"),
                    ProofReceiptUrl = GetNullableString(reader, "ProofReceiptUrl"),
                    PayerNote = GetNullableString(reader, "PayerNote")
                });
            }
        }

        // 4. Late Penalties
        const string penaltySql = """
            SELECT
                Id,
                OverdueDays,
                InterestRate,
                PenaltyAmount,
                Reason,
                IsResolved
            FROM LatePaymentPenalties
            WHERE InvoiceId = @InvoiceId;
            """;

        await using (var cmd = new MySqlCommand(penaltySql, connection))
        {
            cmd.Parameters.AddWithValue("@InvoiceId", detail.Id);
            await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
            while (await reader.ReadAsync(cancellationToken))
            {
                detail.Penalties.Add(new InvoicePenaltyDto
                {
                    Id = reader.GetString("Id"),
                    OverdueDays = reader.GetInt32("OverdueDays"),
                    InterestRate = reader.GetDecimal("InterestRate"),
                    PenaltyAmount = reader.GetDecimal("PenaltyAmount"),
                    Reason = reader.GetString("Reason"),
                    IsResolved = reader.GetBoolean("IsResolved")
                });
            }
        }

        return detail;
    }

    public async Task<SubmitInvoicePaymentResult?> SubmitPaymentAsync(
        string invoiceId,
        SubmitInvoicePaymentRequest request,
        CancellationToken cancellationToken)
    {
        await using var connection = connectionFactory.CreateConnection();
        await connection.OpenAsync(cancellationToken);
        await using var tx = await connection.BeginTransactionAsync(cancellationToken);

        try
        {
            const string invSql = "SELECT TotalAmount, PaidAmount FROM MonthlyInvoices WHERE Id = @InvoiceId FOR UPDATE;";
            decimal totalAmount = 0, currentPaid = 0;
            await using (var cmd = new MySqlCommand(invSql, connection, tx))
            {
                cmd.Parameters.AddWithValue("@InvoiceId", invoiceId);
                await using var reader = await cmd.ExecuteReaderAsync(cancellationToken);
                if (await reader.ReadAsync(cancellationToken))
                {
                    totalAmount = reader.GetDecimal("TotalAmount");
                    currentPaid = reader.GetDecimal("PaidAmount");
                }
                else
                {
                    await tx.RollbackAsync(cancellationToken);
                    return null;
                }
            }

            var normalizedMethod = request.PaymentMethod?.Trim() switch
            {
                "VietQR" => "BankTransfer",
                "VNPay" or "BankTransfer" or "Cash" or "MoMo" => request.PaymentMethod.Trim(),
                _ => "BankTransfer"
            };

            var requiresManualApproval = string.Equals(normalizedMethod, "BankTransfer", StringComparison.OrdinalIgnoreCase)
                || !string.IsNullOrWhiteSpace(request.ProofReceiptUrl);
            var paymentStatus = requiresManualApproval ? "Pending" : "Success";

            var paymentId = "Pay-" + Guid.NewGuid().ToString("N")[..8];
            var txnCode = $"TXN_{normalizedMethod.ToUpper()}_{DateTime.Now:yyyyMMdd}_{Guid.NewGuid().ToString("N")[..4]}";

            const string insertPaySql = """
                INSERT INTO Payments (Id, InvoiceId, TransactionCode, PaymentMethod, Amount, ProofReceiptUrl, PaymentDate, Status, PayerNote)
                VALUES (@Id, @InvoiceId, @TxnCode, @Method, @Amount, @ProofUrl, NOW(6), @Status, @Note);
                """;

            await using (var payCmd = new MySqlCommand(insertPaySql, connection, tx))
            {
                payCmd.Parameters.AddWithValue("@Id", paymentId);
                payCmd.Parameters.AddWithValue("@InvoiceId", invoiceId);
                payCmd.Parameters.AddWithValue("@TxnCode", txnCode);
                payCmd.Parameters.AddWithValue("@Method", normalizedMethod);
                payCmd.Parameters.AddWithValue("@Amount", request.Amount);
                payCmd.Parameters.AddWithValue("@ProofUrl", (object?)request.ProofReceiptUrl ?? DBNull.Value);
                payCmd.Parameters.AddWithValue("@Status", paymentStatus);
                payCmd.Parameters.AddWithValue("@Note", (object?)request.PayerNote ?? DBNull.Value);
                await payCmd.ExecuteNonQueryAsync(cancellationToken);
            }

            // Only update invoice balance immediately for non-UNC direct payments;
            // BankTransfer / UNC receipts stay Pending until Accountant approves them.
            if (!requiresManualApproval)
            {
                var newPaidAmount = Math.Min(totalAmount, currentPaid + request.Amount);
                var newStatus = newPaidAmount >= totalAmount ? "Paid" : "PartiallyPaid";

                const string updateInvSql = """
                    UPDATE MonthlyInvoices
                    SET PaidAmount = @NewPaidAmount, Status = @NewStatus
                    WHERE Id = @InvoiceId;
                    """;

                await using (var updCmd = new MySqlCommand(updateInvSql, connection, tx))
                {
                    updCmd.Parameters.AddWithValue("@NewPaidAmount", newPaidAmount);
                    updCmd.Parameters.AddWithValue("@NewStatus", newStatus);
                    updCmd.Parameters.AddWithValue("@InvoiceId", invoiceId);
                    await updCmd.ExecuteNonQueryAsync(cancellationToken);
                }
            }

            await tx.CommitAsync(cancellationToken);
            return new SubmitInvoicePaymentResult(paymentId, txnCode, normalizedMethod, paymentStatus);
        }
        catch
        {
            await tx.RollbackAsync(cancellationToken);
            throw;
        }
    }

    private static decimal CalculateTieredElectricity(decimal consumption)
    {
        decimal total = 0m;
        decimal remaining = consumption;
        decimal[] limits = [50m, 50m, 100m, 100m, 100m, decimal.MaxValue];
        decimal[] rates = [1806m, 1866m, 2167m, 2729m, 3050m, 3151m];
        for (int i = 0; i < limits.Length && remaining > 0; i++)
        {
            var take = Math.Min(remaining, limits[i]);
            total += take * rates[i];
            remaining -= take;
        }
        return Math.Round(total * 1.1m, 2); // VAT 10%
    }

    private static string? GetNullableString(MySqlDataReader reader, string column) =>
        reader.IsDBNull(reader.GetOrdinal(column)) ? null : reader.GetString(column);
}
