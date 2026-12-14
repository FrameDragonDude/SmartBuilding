using MySqlConnector;

namespace SmartBuilding.Infrastructure.Data;

public static class PasswordResetSchema
{
    public static async Task EnsureAsync(string connectionString, CancellationToken cancellationToken = default)
    {
        await using var connection = new MySqlConnection(connectionString);
        await connection.OpenAsync(cancellationToken);

        const string columnCheckSql = """
            SELECT COUNT(*)
            FROM information_schema.COLUMNS
            WHERE TABLE_SCHEMA = DATABASE()
              AND TABLE_NAME = 'Accounts'
              AND COLUMN_NAME = 'ManagedBuildingId';
            """;
        await using (var columnCheck = new MySqlCommand(columnCheckSql, connection))
        {
            var columnExists = Convert.ToInt32(await columnCheck.ExecuteScalarAsync(cancellationToken)) > 0;
            if (!columnExists)
            {
                const string addColumnSql = "ALTER TABLE Accounts ADD COLUMN ManagedBuildingId VARCHAR(36) NULL;";
                await using var addColumn = new MySqlCommand(addColumnSql, connection);
                await addColumn.ExecuteNonQueryAsync(cancellationToken);
            }
        }

        const string sql = """
            CREATE TABLE IF NOT EXISTS PasswordResetOtps (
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
            """;

        await using var command = new MySqlCommand(sql, connection);
        await command.ExecuteNonQueryAsync(cancellationToken);
    }
}
