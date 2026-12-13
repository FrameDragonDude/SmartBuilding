using SmartBuilding.Application.Models;

namespace SmartBuilding.Application.Abstractions.Persistence;

public interface IAuthRepository
{
    Task<AuthResponse?> LoginAsync(LoginRequest request, CancellationToken cancellationToken = default);
    Task<AuthResponse> RegisterAsync(RegisterRequest request, CancellationToken cancellationToken = default);
    Task<PasswordResetOtp?> CreatePasswordResetOtpAsync(string contact, bool isEmail, CancellationToken cancellationToken = default);
    Task<bool> ResetPasswordAsync(string contact, bool isEmail, string otp, string newPassword, CancellationToken cancellationToken = default);
}
