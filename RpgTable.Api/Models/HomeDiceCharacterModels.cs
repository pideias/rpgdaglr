namespace RpgTable.Api.Models;

public sealed record HomeDiceCharacterDto(
    string Id,
    string ClientId,
    string Name,
    string Player,
    string ClassName,
    int Level,
    int Hp,
    int MaxHp,
    IReadOnlyDictionary<string, string> SheetFields,
    string System,
    string? TokenImage,
    DateTimeOffset UpdatedAt,
    string? ParentCharacterId = null,
    string? TimelineCampaignId = null,
    string? TimelineCampaignName = null);

public sealed record SaveHomeDiceCharacterRequest(
    string ClientId,
    string Name,
    string Player,
    string ClassName,
    int Level,
    int Hp,
    int MaxHp,
    IReadOnlyDictionary<string, string>? SheetFields = null,
    string System = "D&D 5e",
    string? TokenImage = null);
