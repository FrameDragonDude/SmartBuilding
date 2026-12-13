using MySqlConnector;

namespace SmartBuilding.Infrastructure.Data;

public static class PasswordResetSchema
{
    public static async Task EnsureAsync(string connectionString, CancellationToken cancellationToken = default)
    {
        await using var connection = new MySqlConnection(connectionString);
        await connection.OpenAsync(cancellationToken);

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
