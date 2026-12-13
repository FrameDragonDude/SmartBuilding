using System.Text.RegularExpressions;

namespace SmartBuilding.API.Services;

public static partial class PasswordResetValidation
{
    public static bool TryNormalizeContact(string? input, out string contact, out bool isEmail)
    {
        contact = input?.Trim() ?? string.Empty;
        isEmail = contact.Contains('@');
        if (isEmail)
        {
            contact = contact.ToLowerInvariant();
            return contact.Length <= 254 &&
                Regex.IsMatch(contact, @"^[^@\s]+@[^@\s]+\.[^@\s]+$");
        }

        contact = Regex.Replace(contact, @"[\s\-().]", string.Empty);
        if (contact.StartsWith("+84", StringComparison.Ordinal))
        {
            contact = "0" + contact[3..];
        }

        return Regex.IsMatch(contact, @"^0\d{9}$");
    }

    public static bool IsValidOtp(string? otp) =>
        otp is not null && Regex.IsMatch(otp, @"^\d{6}$");

    public static bool IsStrongPassword(string? password) =>
        password is { Length: >= 8 and <= 128 } &&
        password.Any(char.IsUpper) &&
        password.Any(char.IsLower) &&
        password.Any(char.IsDigit);
}
