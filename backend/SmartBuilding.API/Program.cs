using SmartBuilding.Application.Abstractions.Persistence;
using SmartBuilding.Application.Models;
using SmartBuilding.Infrastructure;
using SmartBuilding.Infrastructure.Data;
using SmartBuilding.API.Services;

var builder = WebApplication.CreateBuilder(args);
builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: true);
var connectionString = builder.Configuration.GetConnectionString("SmartBuilding")
    ?? throw new InvalidOperationException("Missing SmartBuilding connection string.");

builder.Services.AddOpenApi();
builder.Services.AddCors(options => options.AddDefaultPolicy(policy => policy
    .AllowAnyOrigin()
    .AllowAnyHeader()
    .AllowAnyMethod()));
builder.Services.AddInfrastructure(connectionString);
builder.Services.AddHttpClient<IPasswordResetDeliveryService, PasswordResetDeliveryService>();
var app = builder.Build();
app.UseCors();
app.UseStaticFiles();
if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
    app.UseSwaggerUI(options =>
    {
        options.SwaggerEndpoint("/openapi/v1.json", "SmartBuilding API v1");
        options.RoutePrefix = "swagger";
    });
}

await PasswordResetSchema.EnsureAsync(connectionString);

// 0. TÒA NHÀ (BUILDINGS)

app.MapGet("/api/buildings", async (IResidentRepository repository, CancellationToken token) =>
    Results.Ok(await repository.GetBuildingsAsync(token)));

app.MapGet("/api/buildings/{buildingId}/floors", async (
    string buildingId,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);

    // Tự động đảm bảo có đủ tầng 1..TotalFloors cho tòa nhà nếu DB mẫu chỉ mới seed vài tầng đầu
    const string bldSql = "SELECT Name, TotalFloors FROM Buildings WHERE Id = @BuildingId LIMIT 1;";
    string? bldName = null;
    int totalFloors = 0;
    await using (var bCmd = new MySqlConnector.MySqlCommand(bldSql, conn))
    {
        bCmd.Parameters.AddWithValue("@BuildingId", buildingId);
        await using var bReader = await bCmd.ExecuteReaderAsync(token);
        if (await bReader.ReadAsync(token))
        {
            bldName = bReader.GetString("Name");
            totalFloors = bReader.GetInt32("TotalFloors");
        }
    }

    if (totalFloors > 0 && !string.IsNullOrEmpty(bldName))
    {
        for (var f = 1; f <= totalFloors; f++)
        {
            const string ensureSql = """
                INSERT IGNORE INTO Floors (Id, BuildingId, FloorNumber, TotalApartments, Description)
                VALUES (@Id, @BuildingId, @FloorNumber, 0, @Desc);
                """;
            await using var eCmd = new MySqlConnector.MySqlCommand(ensureSql, conn);
            eCmd.Parameters.AddWithValue("@Id", $"{buildingId}-F{f:D2}");
            eCmd.Parameters.AddWithValue("@BuildingId", buildingId);
            eCmd.Parameters.AddWithValue("@FloorNumber", f);
            eCmd.Parameters.AddWithValue("@Desc", $"{bldName} - Tầng {f}");
            await eCmd.ExecuteNonQueryAsync(token);
        }
    }

    const string sql = """
        SELECT f.Id, f.BuildingId, f.FloorNumber,
               COUNT(a.Id) AS TotalApartments,
               COALESCE(SUM(a.Area), 0) AS UsedArea,
               f.Description
        FROM Floors f
        LEFT JOIN Apartments a ON a.FloorId = f.Id
        WHERE f.BuildingId = @BuildingId
        GROUP BY f.Id, f.BuildingId, f.FloorNumber, f.Description
        ORDER BY f.FloorNumber ASC;
        """;
    await using var cmd = new MySqlConnector.MySqlCommand(sql, conn);
    cmd.Parameters.AddWithValue("@BuildingId", buildingId);
    var floors = new List<object>();
    await using var reader = await cmd.ExecuteReaderAsync(token);
    while (await reader.ReadAsync(token))
    {
        var usedArea = reader.GetDecimal("UsedArea");
        var maxFloorArea = 480m;
        floors.Add(new
        {
            Id = reader.GetString("Id"),
            BuildingId = reader.GetString("BuildingId"),
            FloorNumber = reader.GetInt32("FloorNumber"),
            TotalApartments = reader.GetInt32("TotalApartments"),
            UsedArea = usedArea,
            MaxArea = maxFloorArea,
            RemainingArea = Math.Max(0m, maxFloorArea - usedArea),
            Description = reader.IsDBNull(reader.GetOrdinal("Description")) ? $"Tầng {reader.GetInt32("FloorNumber")}" : reader.GetString("Description")
        });
    }
    return Results.Ok(floors);
});

app.MapPost("/api/buildings", async (
    SaveBuildingBody body,
    IConfiguration config,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(body.BuildingCode) || string.IsNullOrWhiteSpace(body.Name))
        return Results.BadRequest(new { message = "Mã tòa nhà và tên tòa nhà không được để trống" });
    if (body.TotalFloors <= 0)
        return Results.BadRequest(new { message = "Số tầng phải lớn hơn 0" });

    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);
    await using var tx = await conn.BeginTransactionAsync(token);
    try
    {
        var id = "B_" + Guid.NewGuid().ToString("N")[..6].ToUpperInvariant();
        const string insertBld = """
            INSERT INTO Buildings (Id, BuildingCode, Name, TotalFloors, TotalBasements, Address, CreatedAt)
            VALUES (@Id, @Code, @Name, @Floors, @Basements, @Address, NOW(6));
            """;
        await using (var cmd = new MySqlConnector.MySqlCommand(insertBld, conn, tx))
        {
            cmd.Parameters.AddWithValue("@Id", id);
            cmd.Parameters.AddWithValue("@Code", body.BuildingCode.Trim().ToUpperInvariant());
            cmd.Parameters.AddWithValue("@Name", body.Name.Trim());
            cmd.Parameters.AddWithValue("@Floors", body.TotalFloors);
            cmd.Parameters.AddWithValue("@Basements", Math.Max(0, body.TotalBasements));
            cmd.Parameters.AddWithValue("@Address", string.IsNullOrWhiteSpace(body.Address) ? "Khu đô thị SmartBuilding" : body.Address.Trim());
            await cmd.ExecuteNonQueryAsync(token);
        }

        for (var f = 1; f <= body.TotalFloors; f++)
        {
            const string insertFloor = """
                INSERT INTO Floors (Id, BuildingId, FloorNumber, TotalApartments, Description)
                VALUES (@Id, @BuildingId, @FloorNumber, 0, @Desc);
                """;
            await using var fCmd = new MySqlConnector.MySqlCommand(insertFloor, conn, tx);
            fCmd.Parameters.AddWithValue("@Id", $"{id}-F{f:D2}");
            fCmd.Parameters.AddWithValue("@BuildingId", id);
            fCmd.Parameters.AddWithValue("@FloorNumber", f);
            fCmd.Parameters.AddWithValue("@Desc", $"{body.Name.Trim()} - Tầng {f}");
            await fCmd.ExecuteNonQueryAsync(token);
        }

        await tx.CommitAsync(token);
        return Results.Created($"/api/buildings/{id}", new { id, message = $"Đã thêm tòa nhà {body.Name.Trim()} ({body.TotalFloors} tầng)!" });
    }
    catch (MySqlConnector.MySqlException ex) when (ex.Number == 1062)
    {
        await tx.RollbackAsync(token);
        return Results.BadRequest(new { message = "Mã tòa nhà đã tồn tại!" });
    }
    catch (Exception ex)
    {
        await tx.RollbackAsync(token);
        return Results.Problem(detail: ex.Message, statusCode: 500, title: "Lỗi thêm tòa nhà");
    }
});

app.MapPut("/api/buildings/{id}", async (
    string id,
    SaveBuildingBody body,
    IConfiguration config,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(body.BuildingCode) || string.IsNullOrWhiteSpace(body.Name))
        return Results.BadRequest(new { message = "Mã tòa nhà và tên tòa nhà không được để trống" });
    if (body.TotalFloors <= 0)
        return Results.BadRequest(new { message = "Số tầng phải lớn hơn 0" });

    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);
    await using var tx = await conn.BeginTransactionAsync(token);
    try
    {
        const string updateSql = """
            UPDATE Buildings
            SET BuildingCode = @Code, Name = @Name, TotalFloors = @Floors,
                TotalBasements = @Basements, Address = @Address
            WHERE Id = @Id;
            """;
        await using (var cmd = new MySqlConnector.MySqlCommand(updateSql, conn, tx))
        {
            cmd.Parameters.AddWithValue("@Id", id);
            cmd.Parameters.AddWithValue("@Code", body.BuildingCode.Trim().ToUpperInvariant());
            cmd.Parameters.AddWithValue("@Name", body.Name.Trim());
            cmd.Parameters.AddWithValue("@Floors", body.TotalFloors);
            cmd.Parameters.AddWithValue("@Basements", Math.Max(0, body.TotalBasements));
            cmd.Parameters.AddWithValue("@Address", string.IsNullOrWhiteSpace(body.Address) ? "Khu đô thị SmartBuilding" : body.Address.Trim());
            var rows = await cmd.ExecuteNonQueryAsync(token);
            if (rows == 0)
            {
                await tx.RollbackAsync(token);
                return Results.NotFound(new { message = "Không tìm thấy tòa nhà" });
            }
        }

        for (var f = 1; f <= body.TotalFloors; f++)
        {
            const string ensureFloor = """
                INSERT IGNORE INTO Floors (Id, BuildingId, FloorNumber, TotalApartments, Description)
                VALUES (@Id, @BuildingId, @FloorNumber, 0, @Desc);
                """;
            await using var fCmd = new MySqlConnector.MySqlCommand(ensureFloor, conn, tx);
            fCmd.Parameters.AddWithValue("@Id", $"{id}-F{f:D2}");
            fCmd.Parameters.AddWithValue("@BuildingId", id);
            fCmd.Parameters.AddWithValue("@FloorNumber", f);
            fCmd.Parameters.AddWithValue("@Desc", $"{body.Name.Trim()} - Tầng {f}");
            await fCmd.ExecuteNonQueryAsync(token);
        }

        await tx.CommitAsync(token);
        return Results.Ok(new { message = $"Đã cập nhật tòa nhà {body.Name.Trim()}!" });
    }
    catch (MySqlConnector.MySqlException ex) when (ex.Number == 1062)
    {
        await tx.RollbackAsync(token);
        return Results.BadRequest(new { message = "Mã tòa nhà bị trùng!" });
    }
});

app.MapDelete("/api/buildings/{id}", async (
    string id,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);
    await using var tx = await conn.BeginTransactionAsync(token);
    try
    {
        const string checkSql = """
            SELECT COUNT(*)
            FROM Apartments a
            JOIN Floors f ON f.Id = a.FloorId
            WHERE f.BuildingId = @Id AND a.Status = 'Occupied';
            """;
        await using (var chk = new MySqlConnector.MySqlCommand(checkSql, conn, tx))
        {
            chk.Parameters.AddWithValue("@Id", id);
            var occupied = Convert.ToInt32(await chk.ExecuteScalarAsync(token));
            if (occupied > 0)
            {
                await tx.RollbackAsync(token);
                return Results.BadRequest(new { message = $"Không thể xóa tòa nhà vì vẫn còn {occupied} căn hộ đang có cư dân ở!" });
            }
        }

        const string delAptsSql = """
            DELETE a FROM Apartments a
            JOIN Floors f ON f.Id = a.FloorId
            WHERE f.BuildingId = @Id;
            """;
        await using (var delApts = new MySqlConnector.MySqlCommand(delAptsSql, conn, tx))
        {
            delApts.Parameters.AddWithValue("@Id", id);
            await delApts.ExecuteNonQueryAsync(token);
        }

        const string delBldSql = "DELETE FROM Buildings WHERE Id = @Id;";
        await using (var delBld = new MySqlConnector.MySqlCommand(delBldSql, conn, tx))
        {
            delBld.Parameters.AddWithValue("@Id", id);
            var rows = await delBld.ExecuteNonQueryAsync(token);
            if (rows == 0)
            {
                await tx.RollbackAsync(token);
                return Results.NotFound(new { message = "Không tìm thấy tòa nhà" });
            }
        }

        await tx.CommitAsync(token);
        return Results.Ok(new { message = "Đã xóa tòa nhà thành công!" });
    }
    catch (Exception ex)
    {
        await tx.RollbackAsync(token);
        return Results.BadRequest(new { message = "Không thể xóa tòa nhà do còn dữ liệu liên quan: " + ex.Message });
    }
});


// 1. CƯ DÂN & CĂN HỘ (RESIDENTS & APARTMENTS)

app.MapGet("/api/residents", async (
    string? search,
    string? status,
    string? contractType,
    string? buildingId,
    string? debtStatus,
    IResidentRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetListAsync(search, status, contractType, buildingId, token, debtStatus)));

app.MapGet("/api/residents/summary", async (
    string? buildingId,
    IResidentRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetMetricsAsync(buildingId, token)));

app.MapGet("/api/residents/full-profile", async (
    string? residentId,
    IResidentRepository repository,
    CancellationToken token) =>
{
    var profile = await repository.GetFullProfileAsync(residentId ?? "Res1", token);
    return profile is null ? Results.NotFound(new { message = "Không tìm thấy hồ sơ cư dân" }) : Results.Ok(profile);
});

app.MapGet("/api/residents/{residentId}/profile", async (
    string residentId,
    IResidentRepository repository,
    CancellationToken token) =>
{
    var profile = await repository.GetFullProfileAsync(residentId, token);
    return profile is null ? Results.NotFound(new { message = "Không tìm thấy hồ sơ cư dân" }) : Results.Ok(profile);
});

app.MapPut("/api/residents/{residentId}/profile", async (
    string residentId,
    UpdateResidentProfileRequest request,
    IResidentRepository repository,
    CancellationToken token) =>
{
    var success = await repository.UpdateProfileAsync(residentId, request, token);
    return success
        ? Results.Ok(new { message = "Cập nhật thông tin cá nhân thành công!" })
        : Results.NotFound(new { message = "Không tìm thấy hồ sơ cư dân." });
});

app.MapGet("/api/residents/{apartmentId}/detail", async (
    string apartmentId,
    IResidentRepository repository,
    CancellationToken token) =>
{
    var detail = await repository.GetDetailAsync(apartmentId, token);
    return detail is null ? Results.NotFound(new { message = $"Không tìm thấy thông tin căn hộ {apartmentId}" }) : Results.Ok(detail);
});

app.MapGet("/api/apartments", async (
    string? buildingId,
    IResidentRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetApartmentsAsync(buildingId, token)));

app.MapPost("/api/apartments", async (
    SaveApartmentBody body,
    IConfiguration config,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(body.FloorId) || string.IsNullOrWhiteSpace(body.ApartmentNumber))
        return Results.BadRequest(new { message = "Vui lòng chọn tầng và nhập mã căn hộ!" });
    if (body.RoomsCount < 1 || body.BathroomsCount < 1)
        return Results.BadRequest(new { message = "Mỗi căn hộ bắt buộc phải có ít nhất 1 phòng ngủ, 1 WC, 1 phòng khách và 1 nhà bếp!" });
    var minRequiredArea = Math.Max(35m, 18m + (body.RoomsCount * 10m) + (body.BathroomsCount * 4m));
    if (body.Area < minRequiredArea || body.Area > 150)
        return Results.BadRequest(new { message = $"Với {body.RoomsCount} PN + {body.BathroomsCount} WC (kèm 1 PK + 1 Bếp), diện tích phải từ {minRequiredArea:0} m² đến 150 m²!" });

    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);
    try
    {
        const string countFloorSql = "SELECT COUNT(*), COALESCE(SUM(Area), 0) FROM Apartments WHERE FloorId = @FloorId;";
        await using (var countCmd = new MySqlConnector.MySqlCommand(countFloorSql, conn))
        {
            countCmd.Parameters.AddWithValue("@FloorId", body.FloorId.Trim());
            await using var fReader = await countCmd.ExecuteReaderAsync(token);
            if (await fReader.ReadAsync(token))
            {
                var existingOnFloor = fReader.GetInt32(0);
                var usedArea = fReader.GetDecimal(1);
                if (existingOnFloor >= 4)
                {
                    return Results.BadRequest(new { message = "Mỗi tầng chỉ được phép có tối đa 4 căn hộ! Tầng này đã đủ 4/4 căn." });
                }
                if (usedArea + body.Area > 480m)
                {
                    var remainingArea = Math.Max(0m, 480m - usedArea);
                    return Results.BadRequest(new { message = $"Tổng diện tích sàn mỗi tầng tối đa 480 m²! Tầng này hiện còn trống {remainingArea:0.##} m²." });
                }
            }
        }

        var id = "APT_" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant();
        var status = string.IsNullOrWhiteSpace(body.Status) ? "Available" : body.Status.Trim();
        const string sql = """
            INSERT INTO Apartments (Id, FloorId, ApartmentNumber, Area, RoomsCount, BathroomsCount, Status, Version)
            VALUES (@Id, @FloorId, @Number, @Area, @Rooms, @Baths, @Status, 1);
            """;
        await using (var cmd = new MySqlConnector.MySqlCommand(sql, conn))
        {
            cmd.Parameters.AddWithValue("@Id", id);
            cmd.Parameters.AddWithValue("@FloorId", body.FloorId.Trim());
            cmd.Parameters.AddWithValue("@Number", body.ApartmentNumber.Trim().ToUpperInvariant());
            cmd.Parameters.AddWithValue("@Area", body.Area);
            cmd.Parameters.AddWithValue("@Rooms", Math.Max(0, body.RoomsCount));
            cmd.Parameters.AddWithValue("@Baths", Math.Max(0, body.BathroomsCount));
            cmd.Parameters.AddWithValue("@Status", status);
            await cmd.ExecuteNonQueryAsync(token);
        }

        const string syncFloorSql = "UPDATE Floors SET TotalApartments = (SELECT COUNT(*) FROM Apartments WHERE FloorId = @FloorId) WHERE Id = @FloorId;";
        await using (var syncCmd = new MySqlConnector.MySqlCommand(syncFloorSql, conn))
        {
            syncCmd.Parameters.AddWithValue("@FloorId", body.FloorId.Trim());
            await syncCmd.ExecuteNonQueryAsync(token);
        }

        return Results.Created($"/api/apartments/{id}", new { id, message = $"Đã thêm căn hộ {body.ApartmentNumber.Trim().ToUpperInvariant()}!" });
    }
    catch (MySqlConnector.MySqlException ex) when (ex.Number == 1062)
    {
        return Results.BadRequest(new { message = "Mã căn hộ này đã tồn tại trên tầng được chọn!" });
    }
});

app.MapPut("/api/apartments/{id}", async (
    string id,
    SaveApartmentBody body,
    IConfiguration config,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(body.ApartmentNumber))
        return Results.BadRequest(new { message = "Mã căn hộ không được để trống!" });
    if (body.RoomsCount < 1 || body.BathroomsCount < 1)
        return Results.BadRequest(new { message = "Mỗi căn hộ bắt buộc phải có ít nhất 1 phòng ngủ, 1 WC, 1 phòng khách và 1 nhà bếp!" });
    var minRequiredArea = Math.Max(35m, 18m + (body.RoomsCount * 10m) + (body.BathroomsCount * 4m));
    if (body.Area < minRequiredArea || body.Area > 150)
        return Results.BadRequest(new { message = $"Với {body.RoomsCount} PN + {body.BathroomsCount} WC (kèm 1 PK + 1 Bếp), diện tích phải từ {minRequiredArea:0} m² đến 150 m²!" });

    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);
    await using var tx = await conn.BeginTransactionAsync(token);
    try
    {
        const string checkAreaSql = """
            SELECT COALESCE(SUM(a2.Area), 0)
            FROM Apartments a1
            JOIN Apartments a2 ON a2.FloorId = a1.FloorId AND a2.Id <> a1.Id
            WHERE a1.Id = @Id;
            """;
        await using (var areaCmd = new MySqlConnector.MySqlCommand(checkAreaSql, conn, tx))
        {
            areaCmd.Parameters.AddWithValue("@Id", id);
            var otherArea = Convert.ToDecimal(await areaCmd.ExecuteScalarAsync(token));
            if (otherArea + body.Area > 480m)
            {
                await tx.RollbackAsync(token);
                var maxAllowed = Math.Max(0m, 480m - otherArea);
                return Results.BadRequest(new { message = $"Tổng diện tích sàn tầng tối đa 480 m²! Diện tích tối đa cho phép của căn này là {maxAllowed:0.##} m²." });
            }
        }
        var status = string.IsNullOrWhiteSpace(body.Status) ? "Available" : body.Status.Trim();
        const string sql = """
            UPDATE Apartments
            SET ApartmentNumber = @Number,
                Area = @Area,
                RoomsCount = @Rooms,
                BathroomsCount = @Baths,
                Status = @Status,
                Version = Version + 1
            WHERE Id = @Id;
            """;
        await using (var cmd = new MySqlConnector.MySqlCommand(sql, conn, tx))
        {
            cmd.Parameters.AddWithValue("@Id", id);
            cmd.Parameters.AddWithValue("@Number", body.ApartmentNumber.Trim().ToUpperInvariant());
            cmd.Parameters.AddWithValue("@Area", body.Area);
            cmd.Parameters.AddWithValue("@Rooms", Math.Max(0, body.RoomsCount));
            cmd.Parameters.AddWithValue("@Baths", Math.Max(0, body.BathroomsCount));
            cmd.Parameters.AddWithValue("@Status", status);
            var rows = await cmd.ExecuteNonQueryAsync(token);
            if (rows == 0)
            {
                await tx.RollbackAsync(token);
                return Results.NotFound(new { message = "Không tìm thấy căn hộ" });
            }
        }

        if (string.Equals(status, "Available", StringComparison.OrdinalIgnoreCase))
        {
            const string debtSql = """
                SELECT COUNT(*)
                FROM MonthlyInvoices
                WHERE ApartmentId = @Id AND Status IN ('Unpaid', 'PartiallyPaid', 'Overdue');
                """;
            await using (var debtCmd = new MySqlConnector.MySqlCommand(debtSql, conn, tx))
            {
                debtCmd.Parameters.AddWithValue("@Id", id);
                var unpaidCount = Convert.ToInt32(await debtCmd.ExecuteScalarAsync(token));
                if (unpaidCount > 0)
                {
                    await tx.RollbackAsync(token);
                    return Results.BadRequest(new { message = $"Không thể chuyển căn hộ về Trống vì còn {unpaidCount} hóa đơn chưa thanh toán!" });
                }
            }

            const string lockSql = """
                SELECT DATE_FORMAT(EndDate, '%d/%m/%Y')
                FROM ApartmentHistories
                WHERE ApartmentId = @Id AND IsCurrent = 1 AND ContractType = 'Owner'
                  AND EndDate IS NOT NULL AND EndDate > CURRENT_DATE()
                LIMIT 1;
                """;
            await using (var lockCmd = new MySqlConnector.MySqlCommand(lockSql, conn, tx))
            {
                lockCmd.Parameters.AddWithValue("@Id", id);
                var lockUntil = await lockCmd.ExecuteScalarAsync(token);
                if (lockUntil != null && lockUntil != DBNull.Value)
                {
                    await tx.RollbackAsync(token);
                    return Results.BadRequest(new { message = $"Căn hộ đang trong thời gian khóa cam kết chống đầu cơ đến {lockUntil}, chưa thể chuyển nhượng/trả căn!" });
                }
            }

            const string clearHistSql = "UPDATE ApartmentHistories SET IsCurrent = 0 WHERE ApartmentId = @Id AND IsCurrent = 1;";
            await using (var hCmd = new MySqlConnector.MySqlCommand(clearHistSql, conn, tx))
            {
                hCmd.Parameters.AddWithValue("@Id", id);
                await hCmd.ExecuteNonQueryAsync(token);
            }

            const string freeSlotsSql = """
                UPDATE ParkingSlots ps
                JOIN Vehicles v ON v.Id = ps.VehicleId
                SET ps.VehicleId = NULL, ps.IsOccupied = 0
                WHERE v.ApartmentId = @Id;
                """;
            await using (var slotCmd = new MySqlConnector.MySqlCommand(freeSlotsSql, conn, tx))
            {
                slotCmd.Parameters.AddWithValue("@Id", id);
                await slotCmd.ExecuteNonQueryAsync(token);
            }

            const string disableVehiclesSql = "UPDATE Vehicles SET IsActive = 0 WHERE ApartmentId = @Id;";
            await using (var vCmd = new MySqlConnector.MySqlCommand(disableVehiclesSql, conn, tx))
            {
                vCmd.Parameters.AddWithValue("@Id", id);
                await vCmd.ExecuteNonQueryAsync(token);
            }
        }

        await tx.CommitAsync(token);
        return Results.Ok(new { message = $"Đã cập nhật căn hộ {body.ApartmentNumber.Trim().ToUpperInvariant()}!" });
    }
    catch (MySqlConnector.MySqlException ex) when (ex.Number == 1062)
    {
        await tx.RollbackAsync(token);
        return Results.BadRequest(new { message = "Mã căn hộ bị trùng trên cùng tầng!" });
    }
});

app.MapDelete("/api/apartments/{id}", async (
    string id,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);
    try
    {
        const string checkSql = "SELECT COUNT(*) FROM ApartmentHistories WHERE ApartmentId = @Id AND IsCurrent = 1;";
        await using (var chk = new MySqlConnector.MySqlCommand(checkSql, conn))
        {
            chk.Parameters.AddWithValue("@Id", id);
            var active = Convert.ToInt32(await chk.ExecuteScalarAsync(token));
            if (active > 0)
            {
                return Results.BadRequest(new { message = "Không thể xóa căn hộ đang có cư dân sinh sống! Hãy chuyển trạng thái về Trống trước." });
            }
        }

        const string delSql = "DELETE FROM Apartments WHERE Id = @Id;";
        await using var cmd = new MySqlConnector.MySqlCommand(delSql, conn);
        cmd.Parameters.AddWithValue("@Id", id);
        var rows = await cmd.ExecuteNonQueryAsync(token);
        return rows > 0
            ? Results.Ok(new { message = "Đã xóa căn hộ thành công!" })
            : Results.NotFound(new { message = "Không tìm thấy căn hộ" });
    }
    catch (Exception ex)
    {
        return Results.BadRequest(new { message = "Không thể xóa căn hộ do đã phát sinh hóa đơn/hợp đồng liên quan: " + ex.Message });
    }
});

app.MapPost("/api/apartments/{id}/checkout", async (
    string id,
    CheckoutApartmentBody body,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);
    await using var tx = await conn.BeginTransactionAsync(token);

    try
    {
        // 1. Kiểm tra hóa đơn còn nợ
        const string unpaidSql = """
            SELECT Id, InvoiceCode, (TotalAmount - PaidAmount) AS Remaining
            FROM MonthlyInvoices
            WHERE ApartmentId = @Id AND Status IN ('Unpaid', 'PartiallyPaid', 'Overdue') AND (TotalAmount - PaidAmount) > 0;
            """;
        var unpaidInvoices = new List<(string InvoiceId, string Code, decimal Remaining)>();
        await using (var uCmd = new MySqlConnector.MySqlCommand(unpaidSql, conn, tx))
        {
            uCmd.Parameters.AddWithValue("@Id", id);
            await using var r = await uCmd.ExecuteReaderAsync(token);
            while (await r.ReadAsync(token))
            {
                unpaidInvoices.Add((r.GetString("Id"), r.GetString("InvoiceCode"), r.GetDecimal("Remaining")));
            }
        }

        var unpaidTotal = unpaidInvoices.Sum(x => x.Remaining);
        if (unpaidInvoices.Count > 0 && !body.SettleDebt)
        {
            await tx.RollbackAsync(token);
            return Results.Json(new
            {
                code = "UNPAID_DEBT",
                unpaidCount = unpaidInvoices.Count,
                unpaidTotal,
                invoiceCodes = unpaidInvoices.Select(x => x.Code).ToList(),
                message = $"Căn hộ còn {unpaidInvoices.Count} hóa đơn chưa thanh toán (Tổng nợ: {unpaidTotal:N0} đ). Cần tất toán hoặc gửi nhắc nợ trước khi trả căn!"
            }, statusCode: 409);
        }

        // 2. Kiểm tra khóa cam kết chống đầu cơ
        const string lockSql = """
            SELECT DATE_FORMAT(EndDate, '%d/%m/%Y')
            FROM ApartmentHistories
            WHERE ApartmentId = @Id AND IsCurrent = 1 AND ContractType = 'Owner'
              AND EndDate IS NOT NULL AND EndDate > CURRENT_DATE()
            LIMIT 1;
            """;
        string? lockUntil = null;
        await using (var lCmd = new MySqlConnector.MySqlCommand(lockSql, conn, tx))
        {
            lCmd.Parameters.AddWithValue("@Id", id);
            var obj = await lCmd.ExecuteScalarAsync(token);
            if (obj != null && obj != DBNull.Value) lockUntil = obj.ToString();
        }

        if (!string.IsNullOrEmpty(lockUntil) && !body.OverrideAntiSpeculationWithPenalty)
        {
            await tx.RollbackAsync(token);
            return Results.Json(new
            {
                code = "ANTI_SPECULATION_LOCK",
                lockUntil,
                message = $"Căn hộ đang trong thời hạn khóa chống đầu cơ đến {lockUntil}. Chỉ được thanh lý sớm nếu lập biên bản xử lý vi phạm hợp đồng!"
            }, statusCode: 409);
        }

        // 3. Nếu chọn tất toán công nợ tại quầy / khấu trừ cọc -> Tạo Payment + gạch nợ toàn bộ
        if (unpaidInvoices.Count > 0 && body.SettleDebt)
        {
            var method = string.IsNullOrWhiteSpace(body.PaymentMethod) ? "Cash" : body.PaymentMethod.Trim();
            foreach (var inv in unpaidInvoices)
            {
                const string insPay = """
                    INSERT INTO Payments (Id, InvoiceId, TransactionCode, PaymentMethod, Amount, PaymentDate, Status, PayerNote)
                    VALUES (@Id, @InvoiceId, @TxCode, @Method, @Amount, NOW(6), 'Success', @Note);
                    """;
                await using (var pCmd = new MySqlConnector.MySqlCommand(insPay, conn, tx))
                {
                    pCmd.Parameters.AddWithValue("@Id", "PAY_" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant());
                    pCmd.Parameters.AddWithValue("@InvoiceId", inv.InvoiceId);
                    pCmd.Parameters.AddWithValue("@TxCode", $"SETTLE-{DateTime.UtcNow:yyyyMMddHHmmss}-{Guid.NewGuid().ToString("N")[..4].ToUpperInvariant()}");
                    pCmd.Parameters.AddWithValue("@Method", method);
                    pCmd.Parameters.AddWithValue("@Amount", inv.Remaining);
                    pCmd.Parameters.AddWithValue("@Note", string.IsNullOrWhiteSpace(body.Note) ? "Khấu trừ cọc / Tất toán công nợ khi trả căn hộ" : body.Note.Trim());
                    await pCmd.ExecuteNonQueryAsync(token);
                }

                const string updInv = "UPDATE MonthlyInvoices SET PaidAmount = TotalAmount, Status = 'Paid' WHERE Id = @InvoiceId;";
                await using (var iCmd = new MySqlConnector.MySqlCommand(updInv, conn, tx))
                {
                    iCmd.Parameters.AddWithValue("@InvoiceId", inv.InvoiceId);
                    await iCmd.ExecuteNonQueryAsync(token);
                }
            }
        }

        // 4. Đóng hợp đồng, khóa thẻ xe, giải phóng ô đỗ và trả căn về Available
        const string closeHistSql = "UPDATE ApartmentHistories SET IsCurrent = 0, EndDate = CURRENT_DATE() WHERE ApartmentId = @Id AND IsCurrent = 1;";
        await using (var chCmd = new MySqlConnector.MySqlCommand(closeHistSql, conn, tx))
        {
            chCmd.Parameters.AddWithValue("@Id", id);
            await chCmd.ExecuteNonQueryAsync(token);
        }

        const string freeSlotsSql = """
            UPDATE ParkingSlots ps
            JOIN Vehicles v ON v.Id = ps.VehicleId
            SET ps.VehicleId = NULL, ps.IsOccupied = 0
            WHERE v.ApartmentId = @Id;
            """;
        await using (var fsCmd = new MySqlConnector.MySqlCommand(freeSlotsSql, conn, tx))
        {
            fsCmd.Parameters.AddWithValue("@Id", id);
            await fsCmd.ExecuteNonQueryAsync(token);
        }

        const string disableVehSql = "UPDATE Vehicles SET IsActive = 0 WHERE ApartmentId = @Id;";
        await using (var dvCmd = new MySqlConnector.MySqlCommand(disableVehSql, conn, tx))
        {
            dvCmd.Parameters.AddWithValue("@Id", id);
            await dvCmd.ExecuteNonQueryAsync(token);
        }

        const string updAptSql = "UPDATE Apartments SET Status = 'Available', Version = Version + 1 WHERE Id = @Id;";
        await using (var uaCmd = new MySqlConnector.MySqlCommand(updAptSql, conn, tx))
        {
            uaCmd.Parameters.AddWithValue("@Id", id);
            await uaCmd.ExecuteNonQueryAsync(token);
        }

        await tx.CommitAsync(token);
        return Results.Ok(new
        {
            message = unpaidTotal > 0
                ? $"Đã tất toán {unpaidTotal:N0} đ công nợ, khóa thẻ xe và hoàn tất trả căn hộ!"
                : "Đã thanh lý hợp đồng, khóa thẻ xe và chuyển căn hộ về trạng thái Trống!"
        });
    }
    catch (Exception ex)
    {
        await tx.RollbackAsync(token);
        return Results.Problem(detail: ex.Message, statusCode: 500, title: "Lỗi xử lý trả căn hộ");
    }
});

app.MapPost("/api/residents", async (
    CreateResidentRequest request,
    IResidentRepository repository,
    CancellationToken token) =>
{
    var linkingExistingResident = !string.IsNullOrWhiteSpace(request.ResidentId);
    if (!linkingExistingResident && string.IsNullOrWhiteSpace(request.FullName))
        return Results.BadRequest(new { message = "Họ và tên không được để trống" });
    if (!linkingExistingResident && string.IsNullOrWhiteSpace(request.IdentityCardNumber))
        return Results.BadRequest(new { message = "Số CCCD/CMND không được để trống" });
    if (!linkingExistingResident && string.IsNullOrWhiteSpace(request.PhoneNumber))
        return Results.BadRequest(new { message = "Số điện thoại không được để trống" });
    if (string.IsNullOrWhiteSpace(request.ApartmentId))
        return Results.BadRequest(new { message = "Vui lòng chọn căn hộ" });

    try
    {
        var id = await repository.CreateResidentAsync(request, token);
        return Results.Created($"/api/residents/{request.ApartmentId}/detail", new { id, message = "Thêm mới cư dân thành công!" });
    }
    catch (InvalidOperationException ex)
    {
        return Results.BadRequest(new { message = ex.Message });
    }
    catch (MySqlConnector.MySqlException ex) when (ex.Number == 1062)
    {
        return Results.Conflict(new
        {
            message = "Số điện thoại hoặc CCCD đã thuộc hồ sơ cư dân khác. Hãy chọn hồ sơ cư dân đã có để gắn vào căn hộ, không tạo hồ sơ trùng."
        });
    }
    catch (Exception ex)
    {
        return Results.Problem(detail: ex.Message, statusCode: 500, title: "Lỗi thêm cư dân");
    }
});

app.MapPut("/api/residents/{apartmentId}/contract", async (
    string apartmentId,
    UpdateContractFileBody body,
    IResidentRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(body.ContractFileUrl))
    {
        return Results.BadRequest(new { message = "Đường dẫn ảnh hợp đồng không được để trống" });
    }

    var updated = await repository.UpdateContractFileAsync(apartmentId, body.ContractFileUrl, token);
    return updated
        ? Results.Ok(new { message = "Đã cập nhật ảnh hợp đồng thành công!" })
        : Results.NotFound(new { message = "Không tìm thấy hợp đồng hiện tại của căn hộ này" });
});


// 2. BÃI XE & RFID (PARKING & VEHICLES)

app.MapGet("/api/parking", async (
    string? search,
    string? basement,
    string? slotType,
    bool? isOccupied,
    string? buildingId,
    IParkingRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetListAsync(search, basement, slotType, isOccupied, buildingId, token)));

app.MapGet("/api/parking/summary", async (
    string? buildingId,
    IParkingRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetMetricsAsync(buildingId, token)));

app.MapGet("/api/parking/{slotId}/detail", async (
    string slotId,
    IParkingRepository repository,
    CancellationToken token) =>
{
    var detail = await repository.GetDetailAsync(slotId, token);
    return detail is null ? Results.NotFound(new { message = $"Không tìm thấy vị trí đỗ {slotId}" }) : Results.Ok(detail);
});

app.MapPost("/api/parking/register", async (
    CreateVehicleRequest request,
    IParkingRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.ResidentId))
        return Results.BadRequest(new { message = "Vui lòng chọn cư dân" });
    if (string.IsNullOrWhiteSpace(request.ApartmentId))
        return Results.BadRequest(new { message = "Vui lòng chọn căn hộ" });
    if (string.IsNullOrWhiteSpace(request.LicensePlate))
        return Results.BadRequest(new { message = "Biển số xe không được để trống" });
    if (string.IsNullOrWhiteSpace(request.RfidCardCode))
        return Results.BadRequest(new { message = "Mã thẻ RFID không được để trống" });

    try
    {
        var vehicleId = await repository.RegisterVehicleAsync(request, token);
        return Results.Created($"/api/parking/register/{vehicleId}", new { vehicleId, message = "Đăng ký xe & cấp thẻ RFID thành công!" });
    }
    catch (Exception ex)
    {
        return Results.Problem(detail: ex.Message, statusCode: 500, title: "Lỗi đăng ký xe");
    }
});

app.MapPost("/api/residents/register-vehicle", async (
    CreateVehicleRequest request,
    IParkingRepository parkingRepo,
    IResidentRepository residentRepo,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.ResidentId))
        return Results.BadRequest(new { message = "Vui lòng chọn cư dân" });
    if (request.VehicleType is not ("Car" or "Motorbike" or "ElectricBicycle"))
        return Results.BadRequest(new { message = "Loại phương tiện không hợp lệ" });
    if (string.IsNullOrWhiteSpace(request.LicensePlate))
        return Results.BadRequest(new { message = "Biển số xe không được để trống" });

    var licensePlate = System.Text.RegularExpressions.Regex.Replace(
        request.LicensePlate.Trim().ToUpperInvariant(),
        @"\s+",
        string.Empty);
    if (licensePlate.Length > 20 ||
        !System.Text.RegularExpressions.Regex.IsMatch(
            licensePlate,
            @"^\d{2}[A-Z]{1,2}\d?-\d{3}\.?\d{2}$"))
    {
        return Results.BadRequest(new { message = "Biển số xe không đúng định dạng (ví dụ: 59E1-888.88)" });
    }

    if (!string.IsNullOrWhiteSpace(request.Brand) && request.Brand.Trim().Length > 50)
        return Results.BadRequest(new { message = "Hãng/mẫu xe không được vượt quá 50 ký tự" });
    if (!string.IsNullOrWhiteSpace(request.RfidCardCode) && request.RfidCardCode.Trim().Length > 50)
        return Results.BadRequest(new { message = "Mã RFID không được vượt quá 50 ký tự" });
    if (!IsVehicleImageUrl(request.RegistrationPaperUrl) || !IsVehicleImageUrl(request.VehicleImageUrl))
        return Results.BadRequest(new { message = "Vui lòng tải lên ảnh cà-vẹt và ảnh phương tiện hợp lệ" });

    var profile = await residentRepo.GetFullProfileAsync(request.ResidentId.Trim(), token);
    if (profile is null)
        return Results.NotFound(new { message = "Không tìm thấy cư dân" });

    var apartmentId = request.ApartmentId?.Trim();
    var activeApartment = profile.Contracts.FirstOrDefault(contract =>
        contract.IsCurrent &&
        (string.IsNullOrWhiteSpace(apartmentId) || contract.ApartmentId == apartmentId));
    if (activeApartment is null)
        return Results.BadRequest(new { message = "Cư dân chưa có hợp đồng hiệu lực cho căn hộ đã chọn" });

    try
    {
        var req = request with
        {
            ResidentId = request.ResidentId.Trim(),
            ApartmentId = activeApartment.ApartmentId,
            VehicleType = request.VehicleType,
            LicensePlate = licensePlate,
            RfidCardCode = string.IsNullOrWhiteSpace(request.RfidCardCode)
                ? null
                : request.RfidCardCode.Trim(),
            Brand = string.IsNullOrWhiteSpace(request.Brand) ? null : request.Brand.Trim(),
            SlotId = null
        };
        var vehicleId = await parkingRepo.RegisterVehicleAsync(req, token);
        return Results.Created($"/api/parking/register/{vehicleId}", new { vehicleId, message = "Đăng ký phương tiện thành công!" });
    }
    catch (MySqlConnector.MySqlException ex) when (ex.Number == 1062)
    {
        return Results.Conflict(new { message = "Biển số xe đã được đăng ký trước đó" });
    }
    catch (Exception ex)
    {
        return Results.Problem(detail: ex.Message, statusCode: 500, title: "Lỗi đăng ký phương tiện");
    }
});

app.MapPost("/api/parking/{slotId}/release", async (
    string slotId,
    IParkingRepository repository,
    CancellationToken token) =>
{
    var success = await repository.ReleaseSlotAsync(slotId, token);
    return success
        ? Results.Ok(new { success = true, message = "Đã thu hồi thẻ và trả vị trí ô đỗ thành công!" })
        : Results.NotFound(new { success = false, message = "Không tìm thấy vị trí ô đỗ" });
});


// 3. HÓA ĐƠN & THU PHÍ (INVOICES & BILLING & RECONCILIATION)

app.MapGet("/api/invoices/resident", async (
    string? residentId,
    string? status,
    int? year,
    string? apartmentId,
    IInvoiceRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetResidentInvoicesAsync(residentId, status, year, token, apartmentId)));

app.MapGet("/api/invoices/{invoiceId}/resident-detail", async (
    string invoiceId,
    IInvoiceRepository repository,
    CancellationToken token) =>
{
    var detail = await repository.GetResidentInvoiceDetailAsync(invoiceId, token);
    return detail is null ? Results.NotFound(new { message = $"Không tìm thấy hóa đơn {invoiceId}" }) : Results.Ok(detail);
});

app.MapPost("/api/invoices/{invoiceId}/pay", async (
    string invoiceId,
    SubmitInvoicePaymentRequest request,
    IInvoiceRepository repository,
    CancellationToken token) =>
{
    if (request.Amount <= 0)
    {
        return Results.BadRequest(new { message = "Số tiền thanh toán phải lớn hơn 0!" });
    }

    var result = await repository.SubmitPaymentAsync(invoiceId, request, token);
    if (result is null)
        return Results.NotFound(new { message = "Không tìm thấy hóa đơn để thanh toán." });

    var message = string.Equals(result.Status, "Pending", StringComparison.OrdinalIgnoreCase)
        ? "Đã gửi biên lai chuyển khoản, đang chờ Kế toán xác nhận!"
        : "Thanh toán hóa đơn thành công!";

    return Results.Ok(new
    {
        paymentId = result.PaymentId,
        transactionCode = result.TransactionCode,
        paymentMethod = result.PaymentMethod,
        status = result.Status,
        message
    });
});

app.MapGet("/api/invoices", async (
    string? search,
    string? filterTab,
    int? month,
    int? year,
    string? buildingId,
    IInvoiceRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetInvoicesAsync(search, filterTab, month, year, buildingId, token)));

app.MapGet("/api/invoices/summary", async (
    int? month,
    int? year,
    string? buildingId,
    IInvoiceRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetSummaryMetricsAsync(month, year, buildingId, token)));

app.MapGet("/api/invoices/pending-payments", async (
    IInvoiceRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetPendingPaymentsAsync(token)));

app.MapGet("/api/invoices/penalties", async (
    IInvoiceRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetPenaltiesAsync(token)));

app.MapGet("/api/invoices/revenue-structure", async (
    int? month,
    int? year,
    IInvoiceRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetRevenueStructureAsync(month, year, token)));

app.MapPost("/api/invoices/payments/{paymentId}/approve", async (
    string paymentId,
    IInvoiceRepository repository,
    CancellationToken token) =>
{
    var success = await repository.ApprovePaymentAsync(paymentId, token);
    return success
        ? Results.Ok(new { message = "Xác nhận đối soát thành công! Đã ghi nhận thanh toán vào hóa đơn." })
        : Results.NotFound(new { message = "Không tìm thấy giao dịch đang chờ duyệt hoặc giao dịch đã được xử lý trước đó." });
});

app.MapPost("/api/invoices/payments/{paymentId}/reject", async (
    string paymentId,
    IInvoiceRepository repository,
    CancellationToken token) =>
{
    var success = await repository.RejectPaymentAsync(paymentId, token);
    return success
        ? Results.Ok(new { message = "Đã từ chối chứng từ thanh toán." })
        : Results.NotFound(new { message = "Không tìm thấy giao dịch đang chờ duyệt hoặc giao dịch đã được xử lý trước đó." });
});

app.MapPost("/api/invoices/penalties/{penaltyId}/waive", async (
    string penaltyId,
    IInvoiceRepository repository,
    CancellationToken token) =>
{
    var success = await repository.WaivePenaltyAsync(penaltyId, token);
    return success
        ? Results.Ok(new { message = "Đã duyệt miễn giảm lãi phạt quá hạn thành công!" })
        : Results.NotFound(new { message = "Không tìm thấy bản ghi phạt." });
});

app.MapPost("/api/invoices/reminders/send-batch", async (
    IInvoiceRepository repository,
    CancellationToken token) =>
{
    var count = await repository.SendBatchRemindersAsync(token);
    return Results.Ok(new { count, message = $"Đã gửi thông báo nhắc nợ đồng loạt đến {count} căn hộ qua SMS & App!" });
});

app.MapPost("/api/invoices/generate-monthly", async (
    GenerateMonthlyInvoiceRequest request,
    IInvoiceRepository repository,
    CancellationToken token) =>
{
    var count = await repository.GenerateMonthlyInvoicesAsync(request.Month, request.Year, token);
    return Results.Ok(new { count, message = $"Đã tính và phát hành thành công {count} hóa đơn cho kỳ T{request.Month:00}/{request.Year}!" });
});


// 4. CẤU HÌNH BIỂU PHÍ (SERVICE TARIFFS CONFIGURATION)

app.MapGet("/api/tariffs", async (
    ITariffRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetTariffConfigAsync(token)));

app.MapPut("/api/tariffs/price", async (
    UpdateTariffPriceRequest request,
    ITariffRepository repository,
    CancellationToken token) =>
{
    var success = await repository.UpdateTariffPriceAsync(request, token);
    return success
        ? Results.Ok(new { message = "Đã cập nhật đơn giá dịch vụ thành công!" })
        : Results.NotFound(new { message = "Không tìm thấy biểu phí cần sửa." });
});

app.MapPut("/api/tariffs/rules", async (
    UpdateRulesRequest request,
    ITariffRepository repository,
    CancellationToken token) =>
{
    var success = await repository.UpdateRulesAsync(request, token);
    return Results.Ok(new { success, message = "Đã lưu quy tắc ân hạn và chế tài vận hành thành công!" });
});

app.MapPost("/api/tariffs/approve-draft", async (
    ITariffRepository repository,
    CancellationToken token) =>
{
    var success = await repository.ApproveDraftTariffAsync(token);
    return Results.Ok(new { success, message = "Đã phê duyệt & ký số điện tử ban hành biểu phí mới!" });
});


// 5. KỸ THUẬT VẬN HÀNH MEP & CHỈ SỐ ĐIỆN NƯỚC (LONG - TRANG 3)

app.MapGet("/api/utility-meters", async (
    string? buildingId,
    string? meterType,
    string? search,
    IUtilityRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetMeterListAsync(buildingId, meterType, search, token)));

app.MapGet("/api/utility-usages", async (
    string? buildingId,
    int? floorNumber,
    string? meterType,
    int? month,
    int? year,
    string? search,
    IUtilityRepository repository,
    CancellationToken token) =>
{
    var m = month ?? DateTime.Now.Month;
    var y = year ?? DateTime.Now.Year;
    return Results.Ok(await repository.GetUsageListAsync(buildingId, floorNumber, meterType, m, y, search, token));
});

app.MapGet("/api/utility/summary", async (
    string? buildingId,
    int? month,
    int? year,
    IUtilityRepository repository,
    CancellationToken token) =>
{
    var m = month ?? DateTime.Now.Month;
    var y = year ?? DateTime.Now.Year;
    return Results.Ok(await repository.GetSummaryMetricsAsync(buildingId, m, y, token));
});

app.MapPost("/api/utility/record", async (
    RecordMeterReadingRequest request,
    IUtilityRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.MeterId))
        return Results.BadRequest(new { message = "Vui lòng chọn đồng hồ đo" });

    try
    {
        var usageId = await repository.RecordReadingAsync(request, token);
        return Results.Ok(new { usageId, message = "Ghi nhận chỉ số thành công!" });
    }
    catch (Exception ex)
    {
        return Results.BadRequest(new { message = ex.Message });
    }
});

app.MapPost("/api/utility/meters", async (
    CreateMeterRequest request,
    IUtilityRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.ApartmentId))
        return Results.BadRequest(new { message = "Vui lòng chọn căn hộ" });
    if (string.IsNullOrWhiteSpace(request.MeterSerialNumber))
        return Results.BadRequest(new { message = "Số seri đồng hồ không được để trống" });

    try
    {
        var meterId = await repository.RegisterMeterAsync(request, token);
        return Results.Created($"/api/utility-meters/{meterId}", new { meterId, message = "Đăng ký lắp đặt công tơ mới thành công!" });
    }
    catch (Exception ex)
    {
        return Results.BadRequest(new { message = ex.Message });
    }
});

app.MapPost("/api/utility/lock-cycle", async (
    string buildingId,
    int month,
    int year,
    IUtilityRepository repository,
    CancellationToken token) =>
{
    var success = await repository.LockBillingCycleAsync(buildingId, month, year, token);
    return Results.Ok(new { success, message = success ? "Đã chốt sổ chỉ số MEP toàn tòa nhà thành công!" : "Chưa hoàn tất: Vẫn còn căn hộ chưa ghi đủ số điện/nước." });
});


// 6. PHẢN ÁNH SỰ CỐ & NGHIỆM THU HIỆN TRƯỜNG (WEB & MOBILE COMPLAINTS)

app.MapGet("/api/complaints", async (
    string? buildingId,
    string? residentId,
    string? apartmentId,
    string? category,
    string? status,
    string? search,
    IComplaintRepository repository,
    CancellationToken token) =>
{
    if (!string.IsNullOrWhiteSpace(residentId))
    {
        return Results.Ok(await repository.GetComplaintsAsync(residentId, status, category, token, apartmentId));
    }
    return Results.Ok(await repository.GetListAsync(buildingId, category, status, search, token));
});

app.MapGet("/api/complaints/summary", async (
    string? buildingId,
    IComplaintRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetMetricsAsync(buildingId, token)));

app.MapGet("/api/complaints/{id}", async (
    string id,
    IComplaintRepository repository,
    CancellationToken token) =>
{
    var item = await repository.GetDetailAsync(id, token);
    return item is null ? Results.NotFound(new { message = "Không tìm thấy phiếu khiếu nại" }) : Results.Ok(item);
});

string[] validComplaintCategories = ["Sanitation", "Noise", "Security", "FacilityDamage"];
string[] validComplaintStatuses = ["Pending", "Assigned", "Processing", "Resolved", "Closed"];

app.MapPost("/api/complaints", async (
    CreateComplaintRequest request,
    IComplaintRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.Title) || string.IsNullOrWhiteSpace(request.Content))
        return Results.BadRequest(new { message = "Tiêu đề và nội dung phản ánh không được để trống" });

    var matchedCategory = validComplaintCategories.FirstOrDefault(
        c => string.Equals(c, request.Category?.Trim(), StringComparison.OrdinalIgnoreCase));
    if (matchedCategory is null)
        return Results.BadRequest(new
        {
            message = $"Danh mục phản ánh '{request.Category}' không hợp lệ. Chỉ chấp nhận: {string.Join(", ", validComplaintCategories)}."
        });

    try
    {
        var id = await repository.CreateComplaintAsync(request with { Category = matchedCategory }, token);
        return Results.Created($"/api/complaints/{id}", new { id, complaintId = id, message = "Tiếp nhận phiếu phản ánh sự cố thành công!" });
    }
    catch (InvalidOperationException ex)
    {
        return Results.BadRequest(new { message = ex.Message });
    }
    catch (Exception ex)
    {
        return Results.Problem(detail: ex.Message, statusCode: 500, title: "Lỗi tạo phản ánh");
    }
});

app.MapPost("/api/complaints/create", async (
    CreateComplaintApiRequest request,
    IComplaintRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.Title) || string.IsNullOrWhiteSpace(request.Content))
        return Results.BadRequest(new { message = "Tiêu đề và nội dung phản ánh không được để trống" });

    var matchedCategory = validComplaintCategories.FirstOrDefault(
        c => string.Equals(c, request.Category?.Trim(), StringComparison.OrdinalIgnoreCase));
    if (matchedCategory is null)
        return Results.BadRequest(new
        {
            message = $"Danh mục phản ánh '{request.Category}' không hợp lệ. Chỉ chấp nhận: {string.Join(", ", validComplaintCategories)}."
        });

    request.Category = matchedCategory;

    try
    {
        var id = await repository.CreateComplaintAsync(request, token);
        return Results.Created($"/api/complaints/{id}", new { id, complaintId = id, message = "Tiếp nhận phiếu phản ánh sự cố thành công!" });
    }
    catch (InvalidOperationException ex)
    {
        return Results.BadRequest(new { message = ex.Message });
    }
    catch (Exception ex)
    {
        return Results.Problem(detail: ex.Message, statusCode: 500, title: "Lỗi tạo phản ánh");
    }
});

app.MapPut("/api/complaints/{id}/assign", async (
    string id,
    AssignComplaintRequest request,
    IComplaintRepository repository,
    CancellationToken token) =>
{
    var success = await repository.AssignComplaintAsync(request with { ComplaintId = id }, token);
    return success
        ? Results.Ok(new { message = $"Đã phân công xử lý cho '{request.AssignedToRoleOrName}' thành công!" })
        : Results.NotFound(new { message = "Không tìm thấy phiếu cần phân công" });
});

app.MapPut("/api/complaints/{id}/resolve", async (
    string id,
    ResolveComplaintRequest request,
    IComplaintRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.ResolvedImageUrl))
        return Results.BadRequest(new { message = "Bắt buộc phải tải ảnh nghiệm thu thực tế trước khi hoàn thành" });

    var success = await repository.ResolveComplaintAsync(request with { ComplaintId = id }, token);
    return success
        ? Results.Ok(new { message = "Nghiệm thu sự cố thành công! Đã lưu ảnh minh chứng sau sửa chữa." })
        : Results.NotFound(new { message = "Không tìm thấy phiếu cần nghiệm thu" });
});

app.MapPut("/api/complaints/{id}/status", async (
    string id,
    UpdateComplaintStatusRequest request,
    IComplaintRepository repository,
    CancellationToken token) =>
{
    var matchedStatus = validComplaintStatuses.FirstOrDefault(
        s => string.Equals(s, request.Status?.Trim(), StringComparison.OrdinalIgnoreCase));
    if (matchedStatus is null)
        return Results.BadRequest(new
        {
            message = $"Trạng thái '{request.Status}' không hợp lệ. Chỉ chấp nhận: {string.Join(", ", validComplaintStatuses)}."
        });

    var success = await repository.UpdateStatusAsync(id, matchedStatus, token);
    return success
        ? Results.Ok(new { message = $"Đã cập nhật trạng thái sự cố sang '{matchedStatus}' thành công!" })
        : Results.NotFound(new { message = "Không tìm thấy phiếu khiếu nại" });
});

app.MapGet("/api/notifications", async (
    string? residentId,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);

    const string sql = """
        SELECT
            n.Id,
            n.Title,
            n.Summary,
            n.Content,
            n.Category,
            n.Priority,
            DATE_FORMAT(n.PublishDate, '%d/%m/%Y %H:%i') AS PublishDate
        FROM Notifications n
        WHERE n.BuildingId IS NULL
           OR n.BuildingId IN (
                SELECT f.BuildingId
                FROM ApartmentHistories ah
                JOIN Apartments a ON a.Id = ah.ApartmentId
                JOIN Floors f ON f.Id = a.FloorId
                WHERE ah.ResidentId = @ResidentId
                  AND ah.IsCurrent = 1
           )
        ORDER BY n.PublishDate DESC;
        """;
    await using var cmd = new MySqlConnector.MySqlCommand(sql, conn);
    cmd.Parameters.AddWithValue("@ResidentId", string.IsNullOrWhiteSpace(residentId) ? "Res1" : residentId.Trim());

    var notifications = new List<object>();
    await using var reader = await cmd.ExecuteReaderAsync(token);
    while (await reader.ReadAsync(token))
    {
        notifications.Add(new
        {
            id = reader.GetString("Id"),
            title = reader.GetString("Title"),
            summary = reader.IsDBNull(reader.GetOrdinal("Summary")) ? null : reader.GetString("Summary"),
            content = reader.GetString("Content"),
            category = reader.GetString("Category"),
            priority = reader.GetString("Priority"),
            publishDate = reader.GetString("PublishDate")
        });
    }

    return Results.Ok(notifications);
});

app.MapPost("/api/notifications", async (
    CreateNotificationBody body,
    IConfiguration config,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(body.Title) || string.IsNullOrWhiteSpace(body.Content))
        return Results.BadRequest(new { message = "Tiêu đề và nội dung thông báo không được để trống!" });

    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var conn = new MySqlConnector.MySqlConnection(connStr);
    await conn.OpenAsync(token);

    var id = "NOTI_" + Guid.NewGuid().ToString("N")[..8].ToUpperInvariant();
    const string sql = """
        INSERT INTO Notifications (Id, BuildingId, Title, Summary, Content, Category, Priority, PublishDate)
        VALUES (@Id, @BuildingId, @Title, @Summary, @Content, @Category, @Priority, NOW(6));
        """;
    await using var cmd = new MySqlConnector.MySqlCommand(sql, conn);
    cmd.Parameters.AddWithValue("@Id", id);
    cmd.Parameters.AddWithValue("@BuildingId", string.IsNullOrWhiteSpace(body.BuildingId) || body.BuildingId == "All" ? DBNull.Value : body.BuildingId.Trim());
    cmd.Parameters.AddWithValue("@Title", body.Title.Trim());
    cmd.Parameters.AddWithValue("@Summary", body.Content.Trim().Length > 120 ? body.Content.Trim()[..120] + "..." : body.Content.Trim());
    cmd.Parameters.AddWithValue("@Content", body.Content.Trim());
    cmd.Parameters.AddWithValue("@Category", string.IsNullOrWhiteSpace(body.Category) ? "General" : body.Category.Trim());
    cmd.Parameters.AddWithValue("@Priority", string.IsNullOrWhiteSpace(body.Priority) ? "Normal" : body.Priority.Trim());
    await cmd.ExecuteNonQueryAsync(token);

    return Results.Created($"/api/notifications/{id}", new { id, message = "Đã phát hành thông báo xuống ứng dụng cư dân!" });
});


// 7. MÀN HÌNH TRANG CHỦ (HOME SCREEN - MOBILE)

app.MapGet("/api/home", async (
    string? residentId,
    string? apartmentId,
    IHomeRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetHomeDataAsync(residentId, apartmentId, token)));


// 8. XÁC THỰC & TÀI KHOẢN (AUTH & ACCOUNTS)

app.MapPost("/api/auth/login", async (
    LoginRequest request,
    IAuthRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.UsernameOrEmail) || string.IsNullOrWhiteSpace(request.Password))
    {
        return Results.BadRequest(new { message = "Vui lòng nhập tên đăng nhập/email và mật khẩu!" });
    }

    var result = await repository.LoginAsync(request, token);
    return result is not null
        ? Results.Ok(result)
        : Results.BadRequest(new { message = "Tên đăng nhập hoặc mật khẩu không chính xác!" });
});

app.MapPost("/api/auth/register", async (
    RegisterRequest request,
    IAuthRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.Username) || string.IsNullOrWhiteSpace(request.Password) || string.IsNullOrWhiteSpace(request.FullName))
    {
        return Results.BadRequest(new { message = "Vui lòng điền đầy đủ thông tin bắt buộc!" });
    }

    try
    {
        var result = await repository.RegisterAsync(request, token);
        return Results.Ok(result);
    }
    catch (Exception ex)
    {
        return Results.Problem(detail: ex.Message, statusCode: 400, title: "Lỗi đăng ký");
    }
});

app.MapPost("/api/auth/password-reset/request", async (
    PasswordResetRequest request,
    IAuthRepository repository,
    IPasswordResetDeliveryService delivery,
    ILogger<Program> logger,
    CancellationToken token) =>
{
    if (!PasswordResetValidation.TryNormalizeContact(request.Contact, out var contact, out var isEmail))
    {
        return Results.BadRequest(new { message = "Vui lòng nhập email hoặc số điện thoại hợp lệ." });
    }

    var reset = await repository.CreatePasswordResetOtpAsync(contact, isEmail, token);
    const string genericMessage = "Nếu thông tin thuộc tài khoản cư dân, mã OTP sẽ được gửi đến bạn.";
    if (reset is null)
    {
        return Results.Ok(new { message = genericMessage });
    }

    try
    {
        var sent = await delivery.SendAsync(reset.Destination, reset.Code, reset.IsEmail, token);
        if (!sent)
        {
            logger.LogError("No password reset delivery provider is configured.");
            return Results.Problem(
                title: "Chưa cấu hình dịch vụ gửi OTP.",
                statusCode: StatusCodes.Status503ServiceUnavailable);
        }

        return Results.Ok(new { message = genericMessage });
    }
    catch (Exception exception) when (exception is not OperationCanceledException)
    {
        logger.LogError(exception, "Could not deliver a password reset OTP.");
        return Results.Problem(
            title: "Không thể gửi OTP lúc này. Vui lòng thử lại sau.",
            statusCode: StatusCodes.Status503ServiceUnavailable);
    }
});

app.MapPost("/api/auth/password-reset/confirm", async (
    PasswordResetConfirmRequest request,
    IAuthRepository repository,
    CancellationToken token) =>
{
    if (!PasswordResetValidation.TryNormalizeContact(request.Contact, out var contact, out var isEmail))
    {
        return Results.BadRequest(new { message = "Vui lòng nhập email hoặc số điện thoại hợp lệ." });
    }

    if (!PasswordResetValidation.IsValidOtp(request.Otp))
    {
        return Results.BadRequest(new { message = "Mã OTP phải gồm 6 chữ số." });
    }

    if (!PasswordResetValidation.IsStrongPassword(request.NewPassword))
    {
        return Results.BadRequest(new
        {
            message = "Mật khẩu phải có từ 8 đến 128 ký tự, gồm chữ hoa, chữ thường và chữ số."
        });
    }

    var reset = await repository.ResetPasswordAsync(
        contact,
        isEmail,
        request.Otp,
        request.NewPassword,
        token);

    return reset
        ? Results.Ok(new { message = "Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại." })
        : Results.BadRequest(new { message = "OTP không đúng, đã hết hạn hoặc đã được sử dụng." });
});


// 9. TIỆN ÍCH & ĐẶT LỊCH (AMENITIES - MOBILE)

app.MapGet("/api/amenities", async (
    IAmenityRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetAmenitiesAsync(token)));

app.MapGet("/api/amenities/my-bookings", async (
    string? residentId,
    string? apartmentId,
    IAmenityRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetMyBookingsAsync(residentId ?? "Res1", apartmentId, token)));

app.MapGet("/api/amenities/bookings/latest-detail", async (
    string? residentId,
    IAmenityRepository repository,
    CancellationToken token) =>
    Results.Ok(await repository.GetLatestBookingDetailAsync(residentId ?? "Res1", token)));

app.MapGet("/api/amenities/bookings/{bookingId}/detail", async (
    string bookingId,
    IAmenityRepository repository,
    CancellationToken token) =>
{
    try
    {
        var detail = await repository.GetBookingDetailAsync(bookingId, token);
        return detail is null ? Results.NotFound(new { message = $"Không tìm thấy lịch đặt {bookingId}" }) : Results.Ok(detail);
    }
    catch (Exception ex)
    {
        return Results.Problem(detail: ex.ToString(), statusCode: 500, title: "Lỗi tải chi tiết đặt lịch");
    }
});

app.MapPost("/api/amenities/book", async (
    CreateAmenityBookingRequest request,
    IAmenityRepository repository,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(request.AmenityId) || string.IsNullOrWhiteSpace(request.ResidentId))
    {
        return Results.BadRequest(new { message = "Vui lòng chọn tiện ích và cư dân!" });
    }

    try
    {
        var bookingId = await repository.CreateBookingAsync(request, token);
        return Results.Created($"/api/amenities/bookings/{bookingId}", new { bookingId, message = "Đặt lịch tiện ích thành công!" });
    }
    catch (InvalidOperationException ex)
    {
        var isConflict = ex.Message.Contains("hết chỗ", StringComparison.OrdinalIgnoreCase)
            || ex.Message.Contains("trùng", StringComparison.OrdinalIgnoreCase)
            || ex.Message.Contains("vượt quá sức chứa", StringComparison.OrdinalIgnoreCase);
        var statusCode = isConflict ? StatusCodes.Status409Conflict : StatusCodes.Status400BadRequest;
        return Results.Json(new { message = ex.Message, detail = ex.Message, title = "Lỗi đặt lịch tiện ích" }, statusCode: statusCode);
    }
    catch (Exception ex)
    {
        return Results.Problem(detail: ex.Message, statusCode: 400, title: "Lỗi đặt lịch tiện ích");
    }
});

app.MapPost("/api/amenities/bookings/{bookingId}/cancel", async (
    string bookingId,
    IAmenityRepository repository,
    CancellationToken token) =>
{
    var success = await repository.CancelBookingAsync(bookingId, token);
    return success
        ? Results.Ok(new { message = "Hủy lịch đặt tiện ích thành công!" })
        : Results.NotFound(new { message = "Không tìm thấy lịch đặt." });
});

// BQL: QUẢN LÝ TẤT CẢ LỊCH ĐẶT TIỆN ÍCH TRÊN WEB
app.MapGet("/api/amenities/all-bookings", async (
    string? status,
    string? amenityId,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    const string sql = """
        SELECT
            ab.Id,
            ab.AmenityId,
            am.Name AS AmenityName,
            r.FullName AS ResidentName,
            r.PhoneNumber AS ResidentPhone,
            a.ApartmentNumber,
            DATE_FORMAT(ab.StartTime, '%d/%m/%Y') AS BookingDate,
            DATE_FORMAT(ab.StartTime, '%H:%i') AS StartTime,
            DATE_FORMAT(ab.EndTime, '%H:%i') AS EndTime,
            ab.NumberOfGuests,
            ab.Status,
            DATE_FORMAT(ab.CreatedAt, '%d/%m/%Y %H:%i') AS CreatedAt
        FROM AmenityBookings ab
        JOIN Amenities am ON am.Id = ab.AmenityId
        JOIN Residents r ON r.Id = ab.ResidentId
        JOIN Apartments a ON a.Id = ab.ApartmentId
        WHERE (@status IS NULL OR ab.Status = @status)
          AND (@amenityId IS NULL OR ab.AmenityId = @amenityId)
        ORDER BY ab.StartTime DESC;
        """;

    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    cmd.Parameters.AddWithValue("@status", string.IsNullOrWhiteSpace(status) || status == "All" ? (object)DBNull.Value : status);
    cmd.Parameters.AddWithValue("@amenityId", string.IsNullOrWhiteSpace(amenityId) || amenityId == "All" ? (object)DBNull.Value : amenityId);

    var list = new List<object>();
    await using var reader = await cmd.ExecuteReaderAsync(token);
    while (await reader.ReadAsync(token))
    {
        list.Add(new
        {
            Id = reader.GetString("Id"),
            AmenityId = reader.GetString("AmenityId"),
            AmenityName = reader.GetString("AmenityName"),
            ResidentName = reader.GetString("ResidentName"),
            ResidentPhone = reader.GetString("ResidentPhone"),
            ApartmentNumber = reader.GetString("ApartmentNumber"),
            BookingDate = reader.GetString("BookingDate"),
            StartTime = reader.GetString("StartTime"),
            EndTime = reader.GetString("EndTime"),
            NumberOfGuests = reader.GetInt32("NumberOfGuests"),
            Status = reader.GetString("Status"),
            CreatedAt = reader.GetString("CreatedAt")
        });
    }

    return Results.Ok(list);
});

app.MapPost("/api/amenities/bookings/{bookingId}/status", async (
    string bookingId,
    UpdateBookingStatusRequest req,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    const string sql = "UPDATE AmenityBookings SET Status = @status WHERE Id = @id;";
    await using (var cmd = new MySqlConnector.MySqlCommand(sql, connection))
    {
        cmd.Parameters.AddWithValue("@status", req.Status);
        cmd.Parameters.AddWithValue("@id", bookingId);
        var rows = await cmd.ExecuteNonQueryAsync(token);
        if (rows == 0)
            return Results.NotFound(new { message = "Không tìm thấy lịch đặt" });
    }

    string resName = "", resEmail = "", amenityName = "", timeInfo = "";
    const string infoSql = """
        SELECT r.FullName, COALESCE(NULLIF(r.Email, ''), a.Email) AS Email, am.Name AS AmenityName,
               DATE_FORMAT(ab.StartTime, '%d/%m/%Y %H:%i') AS StartStr, DATE_FORMAT(ab.EndTime, '%H:%i') AS EndStr
        FROM AmenityBookings ab
        INNER JOIN Residents r ON r.Id = ab.ResidentId
        LEFT JOIN Accounts a ON a.ResidentId = r.Id
        INNER JOIN Amenities am ON am.Id = ab.AmenityId
        WHERE ab.Id = @id LIMIT 1;
        """;
    await using (var infoCmd = new MySqlConnector.MySqlCommand(infoSql, connection))
    {
        infoCmd.Parameters.AddWithValue("@id", bookingId);
        await using var reader = await infoCmd.ExecuteReaderAsync(token);
        if (await reader.ReadAsync(token))
        {
            resName = reader.GetString("FullName");
            resEmail = reader.IsDBNull(reader.GetOrdinal("Email")) ? "" : reader.GetString("Email");
            amenityName = reader.GetString("AmenityName");
            timeInfo = $"{reader.GetString("StartStr")} - {reader.GetString("EndStr")}";
        }
    }

    var emailNote = "";
    if ((req.Status == "Confirmed" || req.Status == "Rejected") && !string.IsNullOrWhiteSpace(resEmail))
    {
        var statusLabel = req.Status == "Confirmed" ? "ĐÃ ĐƯỢC XÁC NHẬN" : "ĐÃ BỊ TỪ CHỐI";
        var (sent, note) = await SendSmtpEmailAsync(
            config,
            resEmail,
            $"[SmartBuilding] Lịch đặt tiện ích {amenityName} {statusLabel}",
            $"Xin chào {resName},\n\nBan Quản Lý SmartBuilding thông báo lịch đặt tiện ích của bạn:\n- Tiện ích: {amenityName}\n- Thời gian: {timeInfo}\n- Trạng thái: {statusLabel}\n\nHotline hỗ trợ: 1900 8899.\nTrân trọng!",
            token);
        emailNote = sent ? $" Đã gửi email tới {resEmail}!" : $" ({note})";
    }

    return Results.Ok(new { message = $"Đã cập nhật trạng thái lịch đặt sang '{req.Status}' thành công!{emailNote}" });
});

// BQL: TÀI KHOẢN NHÂN VIÊN & PHÂN QUYỀN
app.MapGet("/api/accounts/staff", async (
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    const string sql = """
        SELECT
            a.Id,
            a.Username,
            a.Email,
            a.IsActive,
            a.ManagedBuildingId,
            b.Name AS ManagedBuildingName,
            r.RoleCode,
            r.RoleName,
            r.Description AS RoleDescription,
            DATE_FORMAT(a.CreatedAt, '%d/%m/%Y %H:%i') AS CreatedAt
        FROM Accounts a
        LEFT JOIN UserRoles ur ON ur.AccountId = a.Id
        LEFT JOIN Roles r ON r.Id = ur.RoleId
        LEFT JOIN Buildings b ON b.Id = a.ManagedBuildingId
        WHERE a.ResidentId IS NULL
        ORDER BY a.CreatedAt;
        """;

    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    var list = new List<object>();
    await using var reader = await cmd.ExecuteReaderAsync(token);
    while (await reader.ReadAsync(token))
    {
        list.Add(new
        {
            Id = reader.GetString("Id"),
            Username = reader.GetString("Username"),
            Email = reader.GetString("Email"),
            IsActive = reader.GetBoolean("IsActive"),
            ManagedBuildingId = reader.IsDBNull(reader.GetOrdinal("ManagedBuildingId")) ? null : reader.GetString("ManagedBuildingId"),
            ManagedBuildingName = reader.IsDBNull(reader.GetOrdinal("ManagedBuildingName")) ? null : reader.GetString("ManagedBuildingName"),
            RoleCode = reader.IsDBNull(reader.GetOrdinal("RoleCode")) ? "Staff" : reader.GetString("RoleCode"),
            RoleName = reader.IsDBNull(reader.GetOrdinal("RoleName")) ? "Nhân viên BQL" : reader.GetString("RoleName"),
            RoleDescription = reader.IsDBNull(reader.GetOrdinal("RoleDescription")) ? "" : reader.GetString("RoleDescription"),
            CreatedAt = reader.GetString("CreatedAt")
        });
    }

    return Results.Ok(list);
});

app.MapGet("/api/accounts/residents", async (
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    const string sql = """
        SELECT
            a.Id,
            a.ResidentId,
            a.Username,
            COALESCE(NULLIF(a.Email, ''), r.Email) AS Email,
            a.IsActive,
            r.FullName,
            r.PhoneNumber AS Phone,
            COALESCE(ah.ContractType, 'Cư dân') AS ResidentType,
            COALESCE(apt.ApartmentNumber, '—') AS ApartmentCode,
            DATE_FORMAT(a.CreatedAt, '%d/%m/%Y %H:%i') AS CreatedAt
        FROM Accounts a
        INNER JOIN Residents r ON r.Id = a.ResidentId
        LEFT JOIN ApartmentHistories ah ON ah.ResidentId = r.Id AND ah.IsCurrent = 1
        LEFT JOIN Apartments apt ON apt.Id = ah.ApartmentId
        WHERE a.ResidentId IS NOT NULL
        ORDER BY apt.ApartmentNumber, r.FullName;
        """;

    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    var list = new List<object>();
    await using var reader = await cmd.ExecuteReaderAsync(token);
    while (await reader.ReadAsync(token))
    {
        list.Add(new
        {
            Id = reader.GetString("Id"),
            ResidentId = reader.GetString("ResidentId"),
            Username = reader.GetString("Username"),
            Email = reader.IsDBNull(reader.GetOrdinal("Email")) ? "" : reader.GetString("Email"),
            IsActive = reader.GetBoolean("IsActive"),
            FullName = reader.IsDBNull(reader.GetOrdinal("FullName")) ? "" : reader.GetString("FullName"),
            Phone = reader.IsDBNull(reader.GetOrdinal("Phone")) ? "" : reader.GetString("Phone"),
            ResidentType = reader.IsDBNull(reader.GetOrdinal("ResidentType")) ? "Cư dân" : reader.GetString("ResidentType"),
            ApartmentCode = reader.IsDBNull(reader.GetOrdinal("ApartmentCode")) ? "—" : reader.GetString("ApartmentCode"),
            CreatedAt = reader.GetString("CreatedAt")
        });
    }

    return Results.Ok(list);
});

app.MapGet("/api/accounts/residents/available", async (
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    const string sql = """
        SELECT
            r.Id AS ResidentId,
            r.FullName,
            r.PhoneNumber,
            COALESCE(r.Email, '') AS Email,
            COALESCE(apt.ApartmentNumber, '—') AS ApartmentNumber
        FROM Residents r
        LEFT JOIN Accounts a ON a.ResidentId = r.Id
        LEFT JOIN ApartmentHistories ah ON ah.ResidentId = r.Id AND ah.IsCurrent = 1
        LEFT JOIN Apartments apt ON apt.Id = ah.ApartmentId
        WHERE a.Id IS NULL
        ORDER BY apt.ApartmentNumber, r.FullName;
        """;

    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    var list = new List<object>();
    await using var reader = await cmd.ExecuteReaderAsync(token);
    while (await reader.ReadAsync(token))
    {
        list.Add(new
        {
            ResidentId = reader.GetString("ResidentId"),
            FullName = reader.GetString("FullName"),
            PhoneNumber = reader.IsDBNull(reader.GetOrdinal("PhoneNumber")) ? "" : reader.GetString("PhoneNumber"),
            Email = reader.GetString("Email"),
            ApartmentNumber = reader.GetString("ApartmentNumber")
        });
    }

    return Results.Ok(list);
});

app.MapPost("/api/accounts/residents", async (
    CreateResidentAccountRequest req,
    IConfiguration config,
    HttpContext httpContext,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(req.ResidentId) || string.IsNullOrWhiteSpace(req.Username) || string.IsNullOrWhiteSpace(req.Password))
    {
        return Results.BadRequest(new { message = "Vui lòng chọn cư dân, nhập Tên đăng nhập và Mật khẩu." });
    }

    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    await using (var dupCmd = new MySqlConnector.MySqlCommand(
        "SELECT COUNT(*) FROM Accounts WHERE Username = @username OR ResidentId = @resId;", connection))
    {
        dupCmd.Parameters.AddWithValue("@username", req.Username.Trim());
        dupCmd.Parameters.AddWithValue("@resId", req.ResidentId.Trim());
        var count = Convert.ToInt32(await dupCmd.ExecuteScalarAsync(token));
        if (count > 0)
        {
            return Results.Conflict(new { message = "Tên đăng nhập đã tồn tại hoặc cư dân này đã có tài khoản." });
        }
    }

    var accId = $"Acc-{Guid.NewGuid().ToString("N")[..6]}";
    var passwordHash = BCrypt.Net.BCrypt.HashPassword(req.Password.Trim());

    const string insertSql = """
        INSERT INTO Accounts (Id, ResidentId, Username, PasswordHash, Email, IsActive)
        VALUES (@id, @resId, @username, @hash, @email, 1);
        """;

    await using (var cmd = new MySqlConnector.MySqlCommand(insertSql, connection))
    {
        cmd.Parameters.AddWithValue("@id", accId);
        cmd.Parameters.AddWithValue("@resId", req.ResidentId.Trim());
        cmd.Parameters.AddWithValue("@username", req.Username.Trim());
        cmd.Parameters.AddWithValue("@hash", passwordHash);
        cmd.Parameters.AddWithValue("@email", (req.Email ?? "").Trim());
        await cmd.ExecuteNonQueryAsync(token);
    }

    const string auditSql = """
        INSERT INTO AuditTrails (Id, AccountId, ActionType, TableName, RecordId, OldValues, NewValues, IpAddress)
        VALUES (@id, @actor, 'INSERT', 'Accounts', @recId, NULL, @newVal, @ip);
        """;
    await using (var auditCmd = new MySqlConnector.MySqlCommand(auditSql, connection))
    {
        auditCmd.Parameters.AddWithValue("@id", $"AT-{Guid.NewGuid().ToString("N")[..8]}");
        auditCmd.Parameters.AddWithValue("@actor", string.IsNullOrWhiteSpace(req.ActorAccountId) ? "Acc1" : req.ActorAccountId);
        auditCmd.Parameters.AddWithValue("@recId", accId);
        auditCmd.Parameters.AddWithValue("@newVal", System.Text.Json.JsonSerializer.Serialize(new { req.ResidentId, req.Username, req.Email }));
        auditCmd.Parameters.AddWithValue("@ip", httpContext.Connection.RemoteIpAddress?.ToString() ?? "127.0.0.1");
        await auditCmd.ExecuteNonQueryAsync(token);
    }

    return Results.Ok(new { accountId = accId, message = $"Đã tạo tài khoản cư dân '{req.Username}' thành công!" });
});

app.MapPut("/api/accounts/residents/{id}", async (
    string id,
    UpdateResidentAccountRequest req,
    IConfiguration config,
    HttpContext httpContext,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(req.Username))
    {
        return Results.BadRequest(new { message = "Tên đăng nhập không được để trống." });
    }

    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    string? residentId = null;
    await using (var findCmd = new MySqlConnector.MySqlCommand("SELECT ResidentId FROM Accounts WHERE Id = @id LIMIT 1;", connection))
    {
        findCmd.Parameters.AddWithValue("@id", id);
        var val = await findCmd.ExecuteScalarAsync(token);
        if (val == null || val == DBNull.Value)
            return Results.NotFound(new { message = "Không tìm thấy tài khoản cư dân." });
        residentId = val.ToString();
    }

    var updateAccSql = string.IsNullOrWhiteSpace(req.NewPassword)
        ? "UPDATE Accounts SET Username = @username, Email = @email WHERE Id = @id;"
        : "UPDATE Accounts SET Username = @username, Email = @email, PasswordHash = @hash WHERE Id = @id;";

    await using (var cmd = new MySqlConnector.MySqlCommand(updateAccSql, connection))
    {
        cmd.Parameters.AddWithValue("@id", id);
        cmd.Parameters.AddWithValue("@username", req.Username.Trim());
        cmd.Parameters.AddWithValue("@email", (req.Email ?? "").Trim());
        if (!string.IsNullOrWhiteSpace(req.NewPassword))
            cmd.Parameters.AddWithValue("@hash", BCrypt.Net.BCrypt.HashPassword(req.NewPassword.Trim()));
        await cmd.ExecuteNonQueryAsync(token);
    }

    if (!string.IsNullOrWhiteSpace(residentId) && (!string.IsNullOrWhiteSpace(req.FullName) || !string.IsNullOrWhiteSpace(req.Phone)))
    {
        const string updateResSql = """
            UPDATE Residents
            SET FullName = COALESCE(NULLIF(@fullName, ''), FullName),
                PhoneNumber = COALESCE(NULLIF(@phone, ''), PhoneNumber),
                Email = COALESCE(NULLIF(@email, ''), Email)
            WHERE Id = @resId;
            """;
        await using var resCmd = new MySqlConnector.MySqlCommand(updateResSql, connection);
        resCmd.Parameters.AddWithValue("@resId", residentId);
        resCmd.Parameters.AddWithValue("@fullName", (req.FullName ?? "").Trim());
        resCmd.Parameters.AddWithValue("@phone", (req.Phone ?? "").Trim());
        resCmd.Parameters.AddWithValue("@email", (req.Email ?? "").Trim());
        await resCmd.ExecuteNonQueryAsync(token);
    }

    const string auditSql = """
        INSERT INTO AuditTrails (Id, AccountId, ActionType, TableName, RecordId, OldValues, NewValues, IpAddress)
        VALUES (@id, @actor, 'UPDATE', 'Accounts', @recId, NULL, @newVal, @ip);
        """;
    await using (var auditCmd = new MySqlConnector.MySqlCommand(auditSql, connection))
    {
        auditCmd.Parameters.AddWithValue("@id", $"AT-{Guid.NewGuid().ToString("N")[..8]}");
        auditCmd.Parameters.AddWithValue("@actor", string.IsNullOrWhiteSpace(req.ActorAccountId) ? "Acc1" : req.ActorAccountId);
        auditCmd.Parameters.AddWithValue("@recId", id);
        auditCmd.Parameters.AddWithValue("@newVal", System.Text.Json.JsonSerializer.Serialize(new { req.Username, req.Email, req.FullName, req.Phone, PasswordChanged = !string.IsNullOrWhiteSpace(req.NewPassword) }));
        auditCmd.Parameters.AddWithValue("@ip", httpContext.Connection.RemoteIpAddress?.ToString() ?? "127.0.0.1");
        await auditCmd.ExecuteNonQueryAsync(token);
    }

    return Results.Ok(new { message = $"Đã cập nhật tài khoản cư dân '{req.Username}' thành công!" });
});

app.MapPost("/api/accounts/staff", async (
    CreateStaffAccountRequest req,
    IConfiguration config,
    HttpContext httpContext,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(req.Username) || string.IsNullOrWhiteSpace(req.Email) || string.IsNullOrWhiteSpace(req.Password))
    {
        return Results.BadRequest(new { message = "Vui lòng nhập đầy đủ Tên đăng nhập, Email và Mật khẩu." });
    }

    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    var accId = $"Acc-{Guid.NewGuid().ToString("N")[..6]}";
    var passwordHash = BCrypt.Net.BCrypt.HashPassword(req.Password.Trim());

    const string insertAccSql = """
        INSERT INTO Accounts (Id, ResidentId, Username, PasswordHash, Email, IsActive, ManagedBuildingId)
        VALUES (@id, NULL, @username, @hash, @email, 1, @buildingId);
        """;

    await using (var cmd = new MySqlConnector.MySqlCommand(insertAccSql, connection))
    {
        cmd.Parameters.AddWithValue("@id", accId);
        cmd.Parameters.AddWithValue("@username", req.Username.Trim());
        cmd.Parameters.AddWithValue("@hash", passwordHash);
        cmd.Parameters.AddWithValue("@email", req.Email.Trim());
        var bId = string.IsNullOrWhiteSpace(req.ManagedBuildingId) || req.ManagedBuildingId == "All" ? (object)DBNull.Value : req.ManagedBuildingId.Trim();
        cmd.Parameters.AddWithValue("@buildingId", bId);
        await cmd.ExecuteNonQueryAsync(token);
    }

    const string assignRoleSql = """
        INSERT INTO UserRoles (AccountId, RoleId)
        SELECT @accId, Id FROM Roles WHERE RoleCode = @roleCode LIMIT 1;
        """;

    await using (var roleCmd = new MySqlConnector.MySqlCommand(assignRoleSql, connection))
    {
        roleCmd.Parameters.AddWithValue("@accId", accId);
        roleCmd.Parameters.AddWithValue("@roleCode", string.IsNullOrWhiteSpace(req.RoleCode) ? "FrontDesk" : req.RoleCode.Trim());
        await roleCmd.ExecuteNonQueryAsync(token);
    }

    const string auditSql = """
        INSERT INTO AuditTrails (Id, AccountId, ActionType, TableName, RecordId, OldValues, NewValues, IpAddress)
        VALUES (@id, @actor, 'INSERT', 'Accounts', @recId, NULL, @newVal, @ip);
        """;
    await using (var auditCmd = new MySqlConnector.MySqlCommand(auditSql, connection))
    {
        auditCmd.Parameters.AddWithValue("@id", $"AT-{Guid.NewGuid().ToString("N")[..8]}");
        auditCmd.Parameters.AddWithValue("@actor", string.IsNullOrWhiteSpace(req.ActorAccountId) ? "Acc1" : req.ActorAccountId);
        auditCmd.Parameters.AddWithValue("@recId", accId);
        auditCmd.Parameters.AddWithValue("@newVal", System.Text.Json.JsonSerializer.Serialize(new { req.Username, req.Email, req.RoleCode }));
        auditCmd.Parameters.AddWithValue("@ip", httpContext.Connection.RemoteIpAddress?.ToString() ?? "127.0.0.1");
        await auditCmd.ExecuteNonQueryAsync(token);
    }

    return Results.Ok(new { accountId = accId, message = $"Đã tạo tài khoản '{req.Username}' thành công!" });
});

app.MapPut("/api/accounts/staff/{id}/building", async (
    string id,
    UpdateStaffBuildingRequest req,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    const string sql = "UPDATE Accounts SET ManagedBuildingId = @bId WHERE Id = @id AND ResidentId IS NULL;";
    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    cmd.Parameters.AddWithValue("@id", id);
    var bId = string.IsNullOrWhiteSpace(req.ManagedBuildingId) || req.ManagedBuildingId == "All" ? (object)DBNull.Value : req.ManagedBuildingId.Trim();
    cmd.Parameters.AddWithValue("@bId", bId);
    var rows = await cmd.ExecuteNonQueryAsync(token);
    return rows > 0
        ? Results.Ok(new { message = "Đã cập nhật tòa nhà phụ trách cho nhân viên!" })
        : Results.NotFound(new { message = "Không tìm thấy tài khoản nhân viên" });
});

// ĐĂNG KÝ XEM NHÀ MẪU (PUBLIC LANDING & BQL)
app.MapGet("/api/viewing-requests", async (
    string? buildingId,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    var hasFilter = !string.IsNullOrWhiteSpace(buildingId) && !string.Equals(buildingId, "All", StringComparison.OrdinalIgnoreCase);
    var sql = """
        SELECT
            v.Id, v.FullName, v.PhoneNumber, v.Email, v.BuildingId,
            COALESCE(b.Name, 'Tất cả / Chưa chọn') AS BuildingName,
            v.ApartmentNumber, v.PreferredDate, v.Note, v.Status,
            DATE_FORMAT(v.CreatedAt, '%d/%m/%Y %H:%i') AS CreatedAt
        FROM ViewingRequests v
        LEFT JOIN Buildings b ON b.Id = v.BuildingId
        WHERE 1=1
        """;
    if (hasFilter) sql += " AND v.BuildingId = @bId";
    sql += " ORDER BY v.CreatedAt DESC;";

    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    if (hasFilter) cmd.Parameters.AddWithValue("@bId", buildingId);

    var list = new List<object>();
    await using var reader = await cmd.ExecuteReaderAsync(token);
    while (await reader.ReadAsync(token))
    {
        list.Add(new
        {
            Id = reader.GetString("Id"),
            FullName = reader.GetString("FullName"),
            PhoneNumber = reader.GetString("PhoneNumber"),
            Email = reader.IsDBNull(reader.GetOrdinal("Email")) ? "" : reader.GetString("Email"),
            BuildingId = reader.IsDBNull(reader.GetOrdinal("BuildingId")) ? null : reader.GetString("BuildingId"),
            BuildingName = reader.GetString("BuildingName"),
            ApartmentNumber = reader.IsDBNull(reader.GetOrdinal("ApartmentNumber")) ? "" : reader.GetString("ApartmentNumber"),
            PreferredDate = reader.IsDBNull(reader.GetOrdinal("PreferredDate")) ? "" : reader.GetString("PreferredDate"),
            Note = reader.IsDBNull(reader.GetOrdinal("Note")) ? "" : reader.GetString("Note"),
            Status = reader.GetString("Status"),
            CreatedAt = reader.GetString("CreatedAt")
        });
    }
    return Results.Ok(list);
});

app.MapPost("/api/viewing-requests", async (
    CreateViewingRequest req,
    IConfiguration config,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(req.FullName) || string.IsNullOrWhiteSpace(req.PhoneNumber))
        return Results.BadRequest(new { message = "Vui lòng nhập Họ tên và Số điện thoại để BQL liên hệ!" });

    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    var id = $"VR-{Guid.NewGuid().ToString("N")[..8]}";
    const string sql = """
        INSERT INTO ViewingRequests (Id, FullName, PhoneNumber, Email, BuildingId, ApartmentNumber, PreferredDate, Note, Status)
        VALUES (@id, @name, @phone, @email, @bId, @apt, @date, @note, 'Pending');
        """;
    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    cmd.Parameters.AddWithValue("@id", id);
    cmd.Parameters.AddWithValue("@name", req.FullName.Trim());
    cmd.Parameters.AddWithValue("@phone", req.PhoneNumber.Trim());
    cmd.Parameters.AddWithValue("@email", (req.Email ?? "").Trim());
    cmd.Parameters.AddWithValue("@bId", string.IsNullOrWhiteSpace(req.BuildingId) || req.BuildingId == "All" ? (object)DBNull.Value : req.BuildingId.Trim());
    cmd.Parameters.AddWithValue("@apt", (req.ApartmentNumber ?? "").Trim());
    cmd.Parameters.AddWithValue("@date", (req.PreferredDate ?? "").Trim());
    cmd.Parameters.AddWithValue("@note", (req.Note ?? "").Trim());
    await cmd.ExecuteNonQueryAsync(token);

    var hasContactEmail = !string.IsNullOrWhiteSpace(req.Email);
    var emailSent = false;
    if (hasContactEmail)
    {
        var preferredDateText = string.IsNullOrWhiteSpace(req.PreferredDate)
            ? "Chưa chọn ngày xem"
            : req.PreferredDate.Trim();
        var apartmentText = string.IsNullOrWhiteSpace(req.ApartmentNumber)
            ? "Chưa chọn căn hộ cụ thể"
            : req.ApartmentNumber.Trim();
        var buildingText = string.IsNullOrWhiteSpace(req.BuildingId) || req.BuildingId == "All"
            ? "SmartBuilding"
            : req.BuildingId.Trim();
        var (sent, note) = await SendSmtpEmailAsync(
            config,
            req.Email.Trim(),
            "SmartBuilding đã nhận đăng ký tham quan nhà mẫu",
            $"Xin chào {req.FullName.Trim()},\n\nSmartBuilding đã nhận được yêu cầu đăng ký tham quan của bạn.\n- Mã yêu cầu: {id}\n- Tòa nhà: {buildingText}\n- Căn hộ: {apartmentText}\n- Ngày dự kiến: {preferredDateText}\n\nTư vấn viên sẽ liên hệ với bạn để xác nhận lịch hẹn.\n\nBan quản lý SmartBuilding",
            token);
        emailSent = sent;
        if (!sent)
        {
            Console.Error.WriteLine($"Không gửi được email xác nhận yêu cầu xem nhà {id}: {note}");
        }
    }

    var message = emailSent
        ? "Đăng ký tham quan thành công! Email xác nhận đã được gửi; tư vấn viên sẽ liên hệ để chốt lịch."
        : hasContactEmail
            ? "Đăng ký tham quan đã được lưu nhưng email xác nhận chưa gửi được. Tư vấn viên vẫn sẽ liên hệ với bạn."
            : "Đăng ký tham quan thành công! Tư vấn viên sẽ liên hệ với bạn sớm nhất.";
    return Results.Ok(new { id, message, emailSent });
});

app.MapPut("/api/viewing-requests/{id}/status", async (
    string id,
    UpdateViewingStatusRequest req,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    var nextStatus = string.IsNullOrWhiteSpace(req.Status) ? "Confirmed" : req.Status.Trim();
    const string sql = "UPDATE ViewingRequests SET Status = @status WHERE Id = @id;";
    await using (var cmd = new MySqlConnector.MySqlCommand(sql, connection))
    {
        cmd.Parameters.AddWithValue("@id", id);
        cmd.Parameters.AddWithValue("@status", nextStatus);
        var rows = await cmd.ExecuteNonQueryAsync(token);
        if (rows == 0)
            return Results.NotFound(new { message = "Không tìm thấy yêu cầu xem nhà" });
    }

    string fullName = "", email = "", phone = "", buildingName = "SmartBuilding", aptNum = "", prefDate = "";
    const string infoSql = """
        SELECT v.FullName, v.Email, v.PhoneNumber, COALESCE(b.Name, 'SmartBuilding') AS BuildingName, v.ApartmentNumber, v.PreferredDate
        FROM ViewingRequests v
        LEFT JOIN Buildings b ON b.Id = v.BuildingId
        WHERE v.Id = @id LIMIT 1;
        """;
    await using (var infoCmd = new MySqlConnector.MySqlCommand(infoSql, connection))
    {
        infoCmd.Parameters.AddWithValue("@id", id);
        await using var reader = await infoCmd.ExecuteReaderAsync(token);
        if (await reader.ReadAsync(token))
        {
            fullName = reader.GetString("FullName");
            email = reader.IsDBNull(reader.GetOrdinal("Email")) ? "" : reader.GetString("Email");
            phone = reader.IsDBNull(reader.GetOrdinal("PhoneNumber")) ? "" : reader.GetString("PhoneNumber");
            buildingName = reader.GetString("BuildingName");
            aptNum = reader.IsDBNull(reader.GetOrdinal("ApartmentNumber")) ? "" : reader.GetString("ApartmentNumber");
            prefDate = reader.IsDBNull(reader.GetOrdinal("PreferredDate")) ? "" : reader.GetString("PreferredDate");
        }
    }

    bool emailSent = false;
    string notifyNote = "";
    if (nextStatus == "Confirmed" && !string.IsNullOrWhiteSpace(email))
    {
        var (sent, note) = await SendSmtpEmailAsync(
            config,
            email,
            $"[SmartBuilding] Xác nhận lịch tham quan nhà mẫu - {buildingName}",
            $"Xin chào {fullName},\n\nBan Quản Lý SmartBuilding xác nhận lịch hẹn tham quan căn hộ của bạn:\n- Tòa nhà: {buildingName} {(string.IsNullOrWhiteSpace(aptNum) ? "" : $"({aptNum})")}\n- Thời gian dự kiến: {(string.IsNullOrWhiteSpace(prefDate) ? "Theo lịch hẹn với tư vấn viên" : prefDate)}\n- Số điện thoại liên hệ: {phone}\n\nHotline hỗ trợ: 1900 8899.\nTrân trọng!",
            token);
        emailSent = sent;
        notifyNote = sent ? $" Đã gửi email xác nhận tới {email}!" : $" ({note})";
    }

    return Results.Ok(new
    {
        message = $"Đã cập nhật trạng thái lịch xem nhà sang '{nextStatus}'!{notifyNote}",
        emailSent,
        contactEmail = email,
        contactPhone = phone
    });
});

app.MapPost("/api/accounts/{id}/toggle-status", async (
    string id,
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    const string sql = "UPDATE Accounts SET IsActive = NOT IsActive WHERE Id = @id;";
    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    cmd.Parameters.AddWithValue("@id", id);

    var rows = await cmd.ExecuteNonQueryAsync(token);
    return rows > 0
        ? Results.Ok(new { message = "Đã cập nhật trạng thái tài khoản thành công!" })
        : Results.NotFound(new { message = "Không tìm thấy tài khoản" });
});

// BQL: NHẬT KÝ KIỂM TOÁN HỆ THỐNG (AUDIT TRAILS)
app.MapGet("/api/audit-trails", async (
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    const string sql = """
        SELECT
            at.Id,
            at.AccountId,
            IFNULL(a.Username, 'System') AS Username,
            at.ActionType,
            at.TableName,
            at.RecordId,
            at.OldValues,
            at.NewValues,
            at.IpAddress,
            DATE_FORMAT(at.Timestamp, '%d/%m/%Y %H:%i:%s') AS Timestamp
        FROM AuditTrails at
        LEFT JOIN Accounts a ON a.Id = at.AccountId
        ORDER BY at.Timestamp DESC
        LIMIT 50;
        """;

    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    var list = new List<object>();
    await using var reader = await cmd.ExecuteReaderAsync(token);
    while (await reader.ReadAsync(token))
    {
        list.Add(new
        {
            Id = reader.GetString("Id"),
            AccountId = reader.IsDBNull(reader.GetOrdinal("AccountId")) ? null : reader.GetString("AccountId"),
            Username = reader.GetString("Username"),
            ActionType = reader.GetString("ActionType"),
            TableName = reader.GetString("TableName"),
            RecordId = reader.GetString("RecordId"),
            OldValues = reader.IsDBNull(reader.GetOrdinal("OldValues")) ? null : reader.GetString("OldValues"),
            NewValues = reader.IsDBNull(reader.GetOrdinal("NewValues")) ? null : reader.GetString("NewValues"),
            IpAddress = reader.IsDBNull(reader.GetOrdinal("IpAddress")) ? null : reader.GetString("IpAddress"),
            Timestamp = reader.GetString("Timestamp")
        });
    }

    return Results.Ok(list);
});


// BQL: PHÂN QUYỀN ĐỘNG (DYNAMIC RBAC MATRIX + IN-MEMORY CACHE INVALIDATION)
var rbacFilePath = Path.Combine(AppContext.BaseDirectory, "rbac_matrix.json");
var rbacLock = new object();
Dictionary<string, Dictionary<string, bool>> LoadRbacMatrix()
{
    var defaults = new Dictionary<string, Dictionary<string, bool>>
    {
        ["dashboard"]      = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = true,  ["Technician"] = true,  ["SecurityChief"] = true,  ["FrontDesk"] = true,  ["SanitationLead"] = true  },
        ["residents"]      = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = false, ["Technician"] = false, ["SecurityChief"] = true,  ["FrontDesk"] = true,  ["SanitationLead"] = false },
        ["invoices"]       = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = true,  ["Technician"] = false, ["SecurityChief"] = false, ["FrontDesk"] = false, ["SanitationLead"] = false },
        ["mep"]            = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = true,  ["Technician"] = true,  ["SecurityChief"] = false, ["FrontDesk"] = false, ["SanitationLead"] = false },
        ["parking"]        = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = false, ["Technician"] = false, ["SecurityChief"] = true,  ["FrontDesk"] = false, ["SanitationLead"] = false },
        ["amenities"]      = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = false, ["Technician"] = false, ["SecurityChief"] = false, ["FrontDesk"] = true,  ["SanitationLead"] = false },
        ["complaints"]     = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = false, ["Technician"] = true,  ["SecurityChief"] = true,  ["FrontDesk"] = true,  ["SanitationLead"] = true  },
        ["pricing"]        = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = true,  ["Technician"] = false, ["SecurityChief"] = false, ["FrontDesk"] = false, ["SanitationLead"] = false },
        ["roles"]          = new() { ["SuperAdmin"] = true, ["BuildingManager"] = false, ["Accountant"] = false, ["Technician"] = false, ["SecurityChief"] = false, ["FrontDesk"] = false, ["SanitationLead"] = false },
        ["action:create"]  = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = true,  ["Technician"] = true,  ["SecurityChief"] = true,  ["FrontDesk"] = true,  ["SanitationLead"] = false },
        ["action:update"]  = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = true,  ["Technician"] = true,  ["SecurityChief"] = true,  ["FrontDesk"] = true,  ["SanitationLead"] = true  },
        ["action:delete"]  = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = false, ["Technician"] = false, ["SecurityChief"] = false, ["FrontDesk"] = false, ["SanitationLead"] = false },
        ["action:approve"] = new() { ["SuperAdmin"] = true, ["BuildingManager"] = true,  ["Accountant"] = true,  ["Technician"] = false, ["SecurityChief"] = true,  ["FrontDesk"] = false, ["SanitationLead"] = false },
    };

    lock (rbacLock)
    {
        if (File.Exists(rbacFilePath))
        {
            try
            {
                var json = File.ReadAllText(rbacFilePath);
                var parsed = System.Text.Json.JsonSerializer.Deserialize<Dictionary<string, Dictionary<string, bool>>>(json);
                if (parsed is not null && parsed.Count > 0)
                {
                    foreach (var kvp in defaults)
                    {
                        if (!parsed.ContainsKey(kvp.Key))
                        {
                            parsed[kvp.Key] = kvp.Value;
                        }
                    }
                    return parsed;
                }
            }
            catch { }
        }

        return defaults;
    }
}

var rbacCache = LoadRbacMatrix();
var rbacCustomPermsPath = Path.Combine(AppContext.BaseDirectory, "rbac_custom_perms.json");

List<CustomPermMeta> LoadCustomPerms()
{
    lock (rbacLock)
    {
        if (File.Exists(rbacCustomPermsPath))
        {
            try
            {
                var json = File.ReadAllText(rbacCustomPermsPath);
                var list = System.Text.Json.JsonSerializer.Deserialize<List<CustomPermMeta>>(json);
                if (list is not null) return list;
            }
            catch { }
        }
        return new List<CustomPermMeta>();
    }
}

var customPermsCache = LoadCustomPerms();

app.MapGet("/api/rbac/actions", () =>
{
    lock (rbacLock)
    {
        return Results.Ok(customPermsCache);
    }
});

app.MapPost("/api/rbac/actions", async (
    CreateCustomPermRequest req,
    IConfiguration config,
    HttpContext httpContext,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(req.PermName))
    {
        return Results.BadRequest(new { message = "Vui lòng nhập Tên quyền thao tác!" });
    }

    var normalized = req.PermName.Trim().Normalize(System.Text.NormalizationForm.FormD);
    var sb = new System.Text.StringBuilder();
    foreach (var ch in normalized)
    {
        var cat = System.Globalization.CharUnicodeInfo.GetUnicodeCategory(ch);
        if (cat == System.Globalization.UnicodeCategory.NonSpacingMark) continue;
        var c = ch == 'đ' ? 'd' : ch == 'Đ' ? 'D' : ch;
        if (char.IsLetterOrDigit(c)) sb.Append(c);
    }
    var slug = sb.ToString();
    if (string.IsNullOrWhiteSpace(slug)) slug = Guid.NewGuid().ToString("N")[..6];

    var prefix = req.IsAction ? "action:" : "custom:";
    var permId = $"{prefix}{slug}";

    lock (rbacLock)
    {
        if (rbacCache.ContainsKey(permId))
        {
            permId = $"{prefix}{slug}_{Guid.NewGuid().ToString("N")[..4]}";
        }

        var existingRoles = rbacCache.Values.SelectMany(d => d.Keys).Distinct().ToList();
        var rowDict = new Dictionary<string, bool>();
        foreach (var r in existingRoles)
        {
            rowDict[r] = string.Equals(r, "SuperAdmin", StringComparison.OrdinalIgnoreCase);
        }
        rbacCache[permId] = rowDict;
        File.WriteAllText(rbacFilePath, System.Text.Json.JsonSerializer.Serialize(rbacCache));

        customPermsCache.Add(new CustomPermMeta(permId, req.PermName.Trim(), req.IsAction));
        File.WriteAllText(rbacCustomPermsPath, System.Text.Json.JsonSerializer.Serialize(customPermsCache));
    }

    try
    {
        var connStr = config.GetConnectionString("SmartBuilding")!;
        await using var connection = new MySqlConnector.MySqlConnection(connStr);
        await connection.OpenAsync(token);

        const string auditSql = """
            INSERT INTO AuditTrails (Id, AccountId, ActionType, TableName, RecordId, OldValues, NewValues, IpAddress)
            VALUES (@id, @actor, 'INSERT', 'Permissions', @recId, NULL, @newVal, @ip);
            """;
        await using var cmd = new MySqlConnector.MySqlCommand(auditSql, connection);
        cmd.Parameters.AddWithValue("@id", $"AT-{Guid.NewGuid().ToString("N")[..8]}");
        cmd.Parameters.AddWithValue("@actor", string.IsNullOrWhiteSpace(req.ActorAccountId) ? "Acc1" : req.ActorAccountId);
        cmd.Parameters.AddWithValue("@recId", permId);
        cmd.Parameters.AddWithValue("@newVal", System.Text.Json.JsonSerializer.Serialize(new { permId, req.PermName, req.IsAction }));
        cmd.Parameters.AddWithValue("@ip", httpContext.Connection.RemoteIpAddress?.ToString() ?? "127.0.0.1");
        await cmd.ExecuteNonQueryAsync(token);
    }
    catch { }

    return Results.Ok(new { id = permId, name = req.PermName.Trim(), isAction = req.IsAction, message = $"Đã thêm quyền '{req.PermName.Trim()}' vào Ma trận!" });
});

app.MapDelete("/api/rbac/actions/{id}", async (
    string id,
    string? actorAccountId,
    IConfiguration config,
    HttpContext httpContext,
    CancellationToken token) =>
{
    var decodedId = Uri.UnescapeDataString(id);
    CustomPermMeta? removedMeta = null;

    lock (rbacLock)
    {
        removedMeta = customPermsCache.FirstOrDefault(p => string.Equals(p.Id, decodedId, StringComparison.OrdinalIgnoreCase));
        if (removedMeta == null)
        {
            return Results.NotFound(new { message = "Không tìm thấy quyền tùy chỉnh để xóa (không thể xóa quyền mặc định của hệ thống)." });
        }

        customPermsCache.RemoveAll(p => string.Equals(p.Id, decodedId, StringComparison.OrdinalIgnoreCase));
        File.WriteAllText(rbacCustomPermsPath, System.Text.Json.JsonSerializer.Serialize(customPermsCache));

        rbacCache.Remove(decodedId);
        File.WriteAllText(rbacFilePath, System.Text.Json.JsonSerializer.Serialize(rbacCache));
    }

    try
    {
        var connStr = config.GetConnectionString("SmartBuilding")!;
        await using var connection = new MySqlConnector.MySqlConnection(connStr);
        await connection.OpenAsync(token);

        const string auditSql = """
            INSERT INTO AuditTrails (Id, AccountId, ActionType, TableName, RecordId, OldValues, NewValues, IpAddress)
            VALUES (@id, @actor, 'DELETE', 'Permissions', @recId, @oldVal, NULL, @ip);
            """;
        await using var cmd = new MySqlConnector.MySqlCommand(auditSql, connection);
        cmd.Parameters.AddWithValue("@id", $"AT-{Guid.NewGuid().ToString("N")[..8]}");
        cmd.Parameters.AddWithValue("@actor", string.IsNullOrWhiteSpace(actorAccountId) ? "Acc1" : actorAccountId);
        cmd.Parameters.AddWithValue("@recId", decodedId);
        cmd.Parameters.AddWithValue("@oldVal", System.Text.Json.JsonSerializer.Serialize(removedMeta));
        cmd.Parameters.AddWithValue("@ip", httpContext.Connection.RemoteIpAddress?.ToString() ?? "127.0.0.1");
        await cmd.ExecuteNonQueryAsync(token);
    }
    catch { }

    return Results.Ok(new { message = $"Đã xóa quyền '{removedMeta.Name}' khỏi Ma trận phân quyền!" });
});

app.MapPut("/api/rbac/actions/{id}", async (
    string id,
    CreateCustomPermRequest req,
    IConfiguration config,
    HttpContext httpContext,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(req.PermName))
    {
        return Results.BadRequest(new { message = "Vui lòng nhập Tên quyền mới!" });
    }

    var decodedId = Uri.UnescapeDataString(id);
    CustomPermMeta? oldMeta = null;
    CustomPermMeta? updatedMeta = null;

    lock (rbacLock)
    {
        var idx = customPermsCache.FindIndex(p => string.Equals(p.Id, decodedId, StringComparison.OrdinalIgnoreCase));
        if (idx < 0)
        {
            return Results.NotFound(new { message = "Không tìm thấy quyền tùy chỉnh để sửa (không thể sửa quyền mặc định của hệ thống)." });
        }

        oldMeta = customPermsCache[idx];
        updatedMeta = new CustomPermMeta(oldMeta.Id, req.PermName.Trim(), req.IsAction);
        customPermsCache[idx] = updatedMeta;
        File.WriteAllText(rbacCustomPermsPath, System.Text.Json.JsonSerializer.Serialize(customPermsCache));
    }

    try
    {
        var connStr = config.GetConnectionString("SmartBuilding")!;
        await using var connection = new MySqlConnector.MySqlConnection(connStr);
        await connection.OpenAsync(token);

        const string auditSql = """
            INSERT INTO AuditTrails (Id, AccountId, ActionType, TableName, RecordId, OldValues, NewValues, IpAddress)
            VALUES (@id, @actor, 'UPDATE', 'Permissions', @recId, @oldVal, @newVal, @ip);
            """;
        await using var cmd = new MySqlConnector.MySqlCommand(auditSql, connection);
        cmd.Parameters.AddWithValue("@id", $"AT-{Guid.NewGuid().ToString("N")[..8]}");
        cmd.Parameters.AddWithValue("@actor", string.IsNullOrWhiteSpace(req.ActorAccountId) ? "Acc1" : req.ActorAccountId);
        cmd.Parameters.AddWithValue("@recId", decodedId);
        cmd.Parameters.AddWithValue("@oldVal", System.Text.Json.JsonSerializer.Serialize(oldMeta));
        cmd.Parameters.AddWithValue("@newVal", System.Text.Json.JsonSerializer.Serialize(updatedMeta));
        cmd.Parameters.AddWithValue("@ip", httpContext.Connection.RemoteIpAddress?.ToString() ?? "127.0.0.1");
        await cmd.ExecuteNonQueryAsync(token);
    }
    catch { }

    return Results.Ok(new { id = updatedMeta.Id, name = updatedMeta.Name, isAction = updatedMeta.IsAction, message = $"Đã cập nhật quyền thành '{updatedMeta.Name}'!" });
});

app.MapGet("/api/rbac/roles", async (
    IConfiguration config,
    CancellationToken token) =>
{
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    const string sql = """
        SELECT Id, RoleCode, RoleName, IFNULL(Description, '') AS Description
        FROM Roles
        WHERE RoleCode <> 'Resident'
        ORDER BY Id ASC;
        """;

    await using var cmd = new MySqlConnector.MySqlCommand(sql, connection);
    var list = new List<object>();
    await using var reader = await cmd.ExecuteReaderAsync(token);
    while (await reader.ReadAsync(token))
    {
        list.Add(new
        {
            Id = reader.GetString("Id"),
            RoleCode = reader.GetString("RoleCode"),
            RoleName = reader.GetString("RoleName"),
            Description = reader.GetString("Description")
        });
    }

    return Results.Ok(list);
});

app.MapPost("/api/rbac/roles", async (
    CreateRoleRequest req,
    IConfiguration config,
    HttpContext httpContext,
    CancellationToken token) =>
{
    if (string.IsNullOrWhiteSpace(req.RoleName))
    {
        return Results.BadRequest(new { message = "Vui lòng nhập Tên vai trò!" });
    }

    string GenerateRoleCode(string name)
    {
        var normalized = name.Normalize(System.Text.NormalizationForm.FormD);
        var sb = new System.Text.StringBuilder();
        foreach (var ch in normalized)
        {
            var cat = System.Globalization.CharUnicodeInfo.GetUnicodeCategory(ch);
            if (cat == System.Globalization.UnicodeCategory.NonSpacingMark) continue;
            var c = ch == 'đ' ? 'd' : ch == 'Đ' ? 'D' : ch;
            if (char.IsLetterOrDigit(c)) sb.Append(c);
        }
        var code = sb.ToString();
        return string.IsNullOrWhiteSpace(code) ? $"Role_{Guid.NewGuid().ToString("N")[..6]}" : code;
    }

    var cleanCode = string.IsNullOrWhiteSpace(req.RoleCode) ? GenerateRoleCode(req.RoleName.Trim()) : req.RoleCode.Trim();
    var connStr = config.GetConnectionString("SmartBuilding")!;
    await using var connection = new MySqlConnector.MySqlConnection(connStr);
    await connection.OpenAsync(token);

    var roleId = $"R-{Guid.NewGuid().ToString("N")[..6]}";
    const string sql = """
        INSERT INTO Roles (Id, RoleCode, RoleName, Description)
        VALUES (@id, @code, @name, @desc);
        """;

    await using (var cmd = new MySqlConnector.MySqlCommand(sql, connection))
    {
        cmd.Parameters.AddWithValue("@id", roleId);
        cmd.Parameters.AddWithValue("@code", cleanCode);
        cmd.Parameters.AddWithValue("@name", req.RoleName.Trim());
        cmd.Parameters.AddWithValue("@desc", req.Description?.Trim() ?? "");
        await cmd.ExecuteNonQueryAsync(token);
    }

    if (req.AssignedAccountIds is { Count: > 0 })
    {
        foreach (var accId in req.AssignedAccountIds.Distinct())
        {
            const string delSql = "DELETE FROM UserRoles WHERE AccountId = @accId;";
            await using (var delCmd = new MySqlConnector.MySqlCommand(delSql, connection))
            {
                delCmd.Parameters.AddWithValue("@accId", accId);
                await delCmd.ExecuteNonQueryAsync(token);
            }

            const string insSql = "INSERT INTO UserRoles (AccountId, RoleId) VALUES (@accId, @roleId);";
            await using (var insCmd = new MySqlConnector.MySqlCommand(insSql, connection))
            {
                insCmd.Parameters.AddWithValue("@accId", accId);
                insCmd.Parameters.AddWithValue("@roleId", roleId);
                await insCmd.ExecuteNonQueryAsync(token);
            }
        }
    }

    lock (rbacLock)
    {
        var initialSet = req.InitialPermissions is { Count: > 0 }
            ? new HashSet<string>(req.InitialPermissions, StringComparer.OrdinalIgnoreCase)
            : new HashSet<string>(StringComparer.OrdinalIgnoreCase) { "dashboard" };

        foreach (var kvp in rbacCache)
        {
            kvp.Value[cleanCode] = initialSet.Contains(kvp.Key);
        }
        File.WriteAllText(rbacFilePath, System.Text.Json.JsonSerializer.Serialize(rbacCache));
    }

    const string auditSql = """
        INSERT INTO AuditTrails (Id, AccountId, ActionType, TableName, RecordId, OldValues, NewValues, IpAddress)
        VALUES (@id, @actor, 'INSERT', 'Roles', @recId, NULL, @newVal, @ip);
        """;
    await using (var auditCmd = new MySqlConnector.MySqlCommand(auditSql, connection))
    {
        auditCmd.Parameters.AddWithValue("@id", $"AT-{Guid.NewGuid().ToString("N")[..8]}");
        auditCmd.Parameters.AddWithValue("@actor", string.IsNullOrWhiteSpace(req.ActorAccountId) ? "Acc1" : req.ActorAccountId);
        auditCmd.Parameters.AddWithValue("@recId", roleId);
        auditCmd.Parameters.AddWithValue("@newVal", System.Text.Json.JsonSerializer.Serialize(new { RoleCode = cleanCode, req.RoleName, req.Description, req.AssignedAccountIds }));
        auditCmd.Parameters.AddWithValue("@ip", httpContext.Connection.RemoteIpAddress?.ToString() ?? "127.0.0.1");
        await auditCmd.ExecuteNonQueryAsync(token);
    }

    return Results.Ok(new { id = roleId, roleCode = cleanCode, roleName = req.RoleName.Trim(), message = $"Đã thêm vai trò '{req.RoleName}' thành công!" });
});

app.MapGet("/api/rbac/matrix", () =>
{
    lock (rbacLock)
    {
        return Results.Ok(rbacCache);
    }
});

app.MapGet("/api/rbac/permissions", (string? role) =>
{
    var r = string.IsNullOrWhiteSpace(role) ? "SuperAdmin" : role.Trim();
    lock (rbacLock)
    {
        if (string.Equals(r, "SuperAdmin", StringComparison.OrdinalIgnoreCase))
        {
            return Results.Ok(new { roleCode = "SuperAdmin", allowedModules = rbacCache.Keys.ToList() });
        }

        var allowed = rbacCache
            .Where(kvp => kvp.Value.TryGetValue(r, out var ok) && ok)
            .Select(kvp => kvp.Key)
            .ToList();

        return Results.Ok(new { roleCode = r, allowedModules = allowed });
    }
});

app.MapPost("/api/rbac/toggle", async (
    RbacToggleRequest req,
    IConfiguration config,
    HttpContext httpContext,
    CancellationToken token) =>
{
    if (string.Equals(req.RoleCode, "SuperAdmin", StringComparison.OrdinalIgnoreCase))
    {
        return Results.BadRequest(new { message = "Không thể tắt quyền của SuperAdmin!" });
    }

    bool oldValue;
    lock (rbacLock)
    {
        if (!rbacCache.TryGetValue(req.ModuleId, out var roleMap))
        {
            return Results.NotFound(new { message = $"Không tìm thấy phân hệ '{req.ModuleId}'." });
        }

        roleMap.TryGetValue(req.RoleCode, out oldValue);
        roleMap[req.RoleCode] = req.Allowed;

        File.WriteAllText(rbacFilePath, System.Text.Json.JsonSerializer.Serialize(rbacCache));
    }

    // Ghi vết vào AuditTrails trong MySQL
    try
    {
        var connStr = config.GetConnectionString("SmartBuilding")!;
        await using var connection = new MySqlConnector.MySqlConnection(connStr);
        await connection.OpenAsync(token);

        const string auditSql = """
            INSERT INTO AuditTrails (Id, AccountId, ActionType, TableName, RecordId, OldValues, NewValues, IpAddress)
            VALUES (@id, @accId, 'UPDATE', 'RolePermissions', @recId, @oldVal, @newVal, @ip);
            """;
        await using var cmd = new MySqlConnector.MySqlCommand(auditSql, connection);
        cmd.Parameters.AddWithValue("@id", $"AT-{Guid.NewGuid().ToString("N")[..8]}");
        cmd.Parameters.AddWithValue("@accId", string.IsNullOrWhiteSpace(req.ActorAccountId) ? "Acc1" : req.ActorAccountId);
        cmd.Parameters.AddWithValue("@recId", $"{req.RoleCode}:{req.ModuleId}");
        cmd.Parameters.AddWithValue("@oldVal", System.Text.Json.JsonSerializer.Serialize(new { Allowed = oldValue }));
        cmd.Parameters.AddWithValue("@newVal", System.Text.Json.JsonSerializer.Serialize(new { Allowed = req.Allowed }));
        cmd.Parameters.AddWithValue("@ip", httpContext.Connection.RemoteIpAddress?.ToString() ?? "127.0.0.1");
        await cmd.ExecuteNonQueryAsync(token);
    }
    catch
    {
        // Do not block permission update if audit insert fails
    }

    return Results.Ok(new
    {
        message = $"Đã cập nhật quyền '{req.RoleCode}' cho phân hệ '{req.ModuleId}' thành {(req.Allowed ? "Cho phép" : "Từ chối")}!",
        moduleId = req.ModuleId,
        roleCode = req.RoleCode,
        allowed = req.Allowed
    });
});


// SYSTEM

app.MapGet("/api/health", () => Results.Ok(new { status = "ok" }));

app.MapPost("/api/upload", async (
    string? folder,
    IWebHostEnvironment env,
    HttpRequest request,
    CancellationToken token) =>
{
    if (!request.HasFormContentType)
        return Results.BadRequest(new { message = "Yêu cầu phải là multipart/form-data." });

    var form = await request.ReadFormAsync(token);
    var file = form.Files.GetFile("file") ?? form.Files.FirstOrDefault();
    if (file == null || file.Length == 0)
        return Results.BadRequest(new { message = "Vui lòng chọn tệp ảnh hợp lệ." });

    var safeFolder = (folder ?? "uploads").Trim().ToLowerInvariant();
    if (safeFolder is not ("uploads" or "complaints" or "meters" or "docs" or "vehicles"))
        safeFolder = "uploads";

    var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
    var contentType = (file.ContentType ?? string.Empty).Trim().ToLowerInvariant();
    var allowedImages = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
    {
        [".jpg"] = "image/jpeg",
        [".jpeg"] = "image/jpeg",
        [".png"] = "image/png",
        [".webp"] = "image/webp"
    };

    if (safeFolder == "vehicles")
    {
        if (file.Length > 10 * 1024 * 1024 ||
            !allowedImages.TryGetValue(extension, out var expectedContentType) ||
            contentType != expectedContentType)
        {
            return Results.BadRequest(new { message = "Ảnh phương tiện phải là JPG, PNG hoặc WebP và nhỏ hơn 10 MB" });
        }
    }
    else
    {
        var allowPdf = safeFolder is "docs" or "uploads";
        var maxBytes = safeFolder == "docs" ? 10 * 1024 * 1024 : 5 * 1024 * 1024;
        var allowedMap = new Dictionary<string, string>(allowedImages, StringComparer.OrdinalIgnoreCase);
        if (allowPdf)
            allowedMap[".pdf"] = "application/pdf";

        if (file.Length > maxBytes)
        {
            var maxMb = maxBytes / (1024 * 1024);
            return Results.BadRequest(new { message = $"Dung lượng tệp vượt quá giới hạn tối đa {maxMb} MB." });
        }

        if (string.IsNullOrWhiteSpace(extension) || !allowedMap.TryGetValue(extension, out var expectedMime))
        {
            var allowedLabel = allowPdf ? "JPG, PNG, WebP hoặc PDF" : "JPG, PNG hoặc WebP";
            return Results.BadRequest(new { message = $"Định dạng tệp không hợp lệ. Chỉ chấp nhận {allowedLabel}." });
        }

        if (!string.IsNullOrWhiteSpace(contentType) &&
            contentType != "application/octet-stream" &&
            contentType != expectedMime)
        {
            return Results.BadRequest(new { message = $"Loại nội dung tệp ({contentType}) không khớp với phần mở rộng {extension}." });
        }
    }

    var webRoot = string.IsNullOrWhiteSpace(env.WebRootPath)
        ? Path.Combine(env.ContentRootPath, "wwwroot")
        : env.WebRootPath;

    var targetDir = Path.Combine(webRoot, "storage", safeFolder);
    Directory.CreateDirectory(targetDir);

    var fileName = $"{Guid.NewGuid():N}{extension}";
    var fullPath = Path.Combine(targetDir, fileName);

    await using (var stream = File.Create(fullPath))
    {
        await file.CopyToAsync(stream, token);
    }

    var url = $"{request.Scheme}://{request.Host}/storage/{safeFolder}/{fileName}";
    return Results.Ok(new { url });
}).DisableAntiforgery();

app.Run();

static bool IsVehicleImageUrl(string? value)
{
    if (!Uri.TryCreate(value, UriKind.Absolute, out var uri) ||
        uri.Scheme is not ("http" or "https") ||
        !uri.AbsolutePath.StartsWith("/storage/vehicles/", StringComparison.OrdinalIgnoreCase))
    {
        return false;
    }

    return Path.GetExtension(uri.AbsolutePath).ToLowerInvariant() is ".jpg" or ".jpeg" or ".png" or ".webp";
}

static async Task<(bool Sent, string Note)> SendSmtpEmailAsync(
    IConfiguration config,
    string toEmail,
    string subject,
    string body,
    CancellationToken token)
{
    var smtpUser = config["Smtp:Username"];
    var smtpPass = config["Smtp:Password"];
    var smtpHost = config["Smtp:Host"] ?? "smtp.gmail.com";
    var smtpPort = int.TryParse(config["Smtp:Port"], out var p) ? p : 587;
    var fromName = config["Smtp:FromName"] ?? "SmartBuilding BQL";

    if (string.IsNullOrWhiteSpace(smtpUser) || string.IsNullOrWhiteSpace(smtpPass))
    {
        return (false, "Chưa điền Smtp:Username và Smtp:Password (App Password 16 ký tự) trong appsettings.json");
    }

    try
    {
        using var mail = new System.Net.Mail.MailMessage
        {
            From = new System.Net.Mail.MailAddress(smtpUser, fromName),
            Subject = subject,
            Body = body,
            IsBodyHtml = false
        };
        mail.To.Add(toEmail);
        using var smtp = new System.Net.Mail.SmtpClient(smtpHost, smtpPort)
        {
            Credentials = new System.Net.NetworkCredential(smtpUser, smtpPass),
            EnableSsl = true
        };
        await smtp.SendMailAsync(mail, token);
        return (true, "OK");
    }
    catch (Exception ex)
    {
        return (false, $"Lỗi gửi SMTP: {ex.Message}");
    }
}

public record RbacToggleRequest(string ModuleId, string RoleCode, bool Allowed, string? ActorAccountId = null);
public record CreateStaffAccountRequest(string Username, string Email, string Password, string RoleCode, string? ManagedBuildingId = null, string? ActorAccountId = null);
public record UpdateStaffBuildingRequest(string? ManagedBuildingId);
public record CreateViewingRequest(string FullName, string PhoneNumber, string? Email = null, string? BuildingId = null, string? ApartmentNumber = null, string? PreferredDate = null, string? Note = null);
public record UpdateViewingStatusRequest(string Status);
public record CreateResidentAccountRequest(string ResidentId, string Username, string Email, string Password, string? ActorAccountId = null);
public record UpdateResidentAccountRequest(string Username, string? Email = null, string? FullName = null, string? Phone = null, string? NewPassword = null, string? ActorAccountId = null);
public record CreateRoleRequest(string? RoleCode, string RoleName, string? Description = null, List<string>? AssignedAccountIds = null, List<string>? InitialPermissions = null, string? ActorAccountId = null);
public record CreateCustomPermRequest(string PermName, bool IsAction = true, string? ActorAccountId = null);
public record CustomPermMeta(string Id, string Name, bool IsAction);
public record ForgotPasswordRequest(string Identifier);
public record ResetPasswordRequest(string Identifier, string Otp, string NewPassword);
public record UpdateContractFileBody(string ContractFileUrl);
public record SaveBuildingBody(string BuildingCode, string Name, int TotalFloors, int TotalBasements, string? Address);
public record SaveApartmentBody(string? FloorId, string ApartmentNumber, decimal Area, int RoomsCount, int BathroomsCount, string? Status);
public record CreateNotificationBody(string Title, string Content, string? BuildingId = null, string? Category = "General", string? Priority = "Normal");
public record CheckoutApartmentBody(bool SettleDebt = false, string? PaymentMethod = "Cash", bool OverrideAntiSpeculationWithPenalty = false, string? Note = null);

public class NotificationDto
{
    public string Id { get; set; } = "";
    public string Title { get; set; } = "";
    public string Summary { get; set; } = "";
    public string Content { get; set; } = "";
    public string Category { get; set; } = "";
    public string Priority { get; set; } = "";
    public string PublishDate { get; set; } = "";
    public bool IsRead { get; set; } = false;
}
