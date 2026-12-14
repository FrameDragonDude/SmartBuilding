namespace SmartBuilding.Application.Models;

public sealed record CreateResidentRequest(
    string FullName,
    string IdentityCardNumber,
    string PhoneNumber,
    string? Email,
    DateTime DateOfBirth,
    string Gender,
    string ApartmentId,
    string ContractType,
    DateTime StartDate,
    bool AntiSpeculationCommitted = false,
    int HoldingMonths = 24,
    string? ContractNote = null,
    string? ContractFileUrl = null,
    string? ResidentId = null);
