using System.Net;
using System.Net.Mail;
using System.Net.Http.Json;

namespace SmartBuilding.API.Services;

public interface IPasswordResetDeliveryService
{
    Task<bool> SendAsync(string destination, string code, bool isEmail, CancellationToken cancellationToken);
}

public sealed class PasswordResetDeliveryService(
    HttpClient httpClient,
    IConfiguration configuration) : IPasswordResetDeliveryService
{
    public async Task<bool> SendAsync(
        string destination,
        string code,
        bool isEmail,
        CancellationToken cancellationToken)
    {
        if (isEmail)
        {
            return await SendEmailAsync(destination, code, cancellationToken);
        }

        return await SendSmsAsync(destination, code, cancellationToken);
    }

    private async Task<bool> SendEmailAsync(string destination, string code, CancellationToken cancellationToken)
    {
        var settings = configuration.GetSection("PasswordReset:Email");
        var host = settings["SmtpHost"];
        var sender = settings["From"];
        if (string.IsNullOrWhiteSpace(host) || string.IsNullOrWhiteSpace(sender))
        {
            return false;
        }

        var port = settings.GetValue<int?>("Port") ?? 587;
        using var message = new MailMessage(sender, destination)
        {
            Subject = "Mã OTP đặt lại mật khẩu Smart Building",
            Body = $"Mã OTP của bạn là {code}. Mã có hiệu lực trong 5 phút. Không chia sẻ mã này với bất kỳ ai.",
            IsBodyHtml = false
        };
        using var client = new SmtpClient(host, port)
        {
            EnableSsl = settings.GetValue("EnableSsl", true)
        };

        var username = settings["Username"];
        var password = settings["Password"];
        if (!string.IsNullOrWhiteSpace(username))
        {
            client.Credentials = new NetworkCredential(username, password);
        }

        await client.SendMailAsync(message, cancellationToken);
        return true;
    }

    private async Task<bool> SendSmsAsync(string destination, string code, CancellationToken cancellationToken)
    {
        var settings = configuration.GetSection("PasswordReset:Sms");
        var endpoint = settings["Endpoint"];
        if (string.IsNullOrWhiteSpace(endpoint) ||
            !Uri.TryCreate(endpoint, UriKind.Absolute, out var endpointUri) ||
            endpointUri.Scheme != Uri.UriSchemeHttps)
        {
            return false;
        }

        using var request = new HttpRequestMessage(HttpMethod.Post, endpointUri)
        {
            Content = JsonContent.Create(new
            {
                to = destination,
                message = $"Smart Building: ma OTP dat lai mat khau cua ban la {code}. Ma co hieu luc trong 5 phut."
            })
        };
        var apiKey = settings["ApiKey"];
        if (!string.IsNullOrWhiteSpace(apiKey))
        {
            request.Headers.Authorization = new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", apiKey);
        }

        using var response = await httpClient.SendAsync(request, cancellationToken);
        response.EnsureSuccessStatusCode();
        return true;
    }
}
