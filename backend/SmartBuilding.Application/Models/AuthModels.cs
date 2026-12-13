namespace SmartBuilding.Application.Models;

public class LoginRequest
{
    public string UsernameOrEmail { get; set; } = string.Empty;
    public string Password { get; set; } = string.Empty;
}

public class RegisterRequest
{
    public string FullName { get; set; } = string.Empty;
    public string? IdentityCardNumber { get; set; }
    public string PhoneNumber { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;
    public string Username { get; set; } = string.Empty;
    public string Password { get; set; } = string.Empty;
}

public class AuthResponse
{
    public string AccountId { get; set; } = string.Empty;
    public string? ResidentId { get; set; }
    public string Username { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;
    public string FullName { get; set; } = string.Empty;
    public string RoleCode { get; set; } = string.Empty;
    public string RoleName { get; set; } = string.Empty;
    public string? ManagedBuildingId { get; set; }
    public string? ManagedBuildingName { get; set; }
    public string Message { get; set; } = string.Empty;
}

public class PasswordResetRequest
{
    public string Contact { get; set; } = string.Empty;
}

public class PasswordResetConfirmRequest
{
    public string Contact { get; set; } = string.Empty;
    public string Otp { get; set; } = string.Empty;
    public string NewPassword { get; set; } = string.Empty;
}

public sealed record PasswordResetOtp(string AccountId, string Destination, string Code, bool IsEmail);
