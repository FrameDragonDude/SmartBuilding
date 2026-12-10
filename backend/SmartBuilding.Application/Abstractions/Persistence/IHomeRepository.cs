using SmartBuilding.Application.Models;

namespace SmartBuilding.Application.Abstractions.Persistence;

public interface IHomeRepository
{
    Task<HomeDataDto> GetHomeDataAsync(string? residentId, string? apartmentId = null, CancellationToken cancellationToken = default);
}
