namespace RpgTable.Api.Models;

public sealed record CharacterDto(
    string Id, string Name, string Player, string ClassName, int Level,
    int Hp, int MaxHp, int X, int Y, string Color,
    IReadOnlyDictionary<string, string>? SheetFields = null,
    string System = "D&D 5e", string Kind = "character", bool VisibleToPlayers = false,
    bool CanViewSheet = true, string? TokenImage = null,
    double TokenScale = 1, double TokenRotation = 0,
    bool VisibleOnBoard = true,
    IReadOnlyDictionary<string, CharacterBoardPlacementDto>? BoardPlacements = null,
    string? AccountCharacterId = null);

public sealed record CharacterBoardPlacementDto(double X, double Y, bool IsVisible = true);

public sealed record CharacterImportRequest(
    string Name, string Player, string ClassName, int Level, int Hp, int MaxHp,
    IReadOnlyDictionary<string, string>? SheetFields = null,
    string System = "D&D 5e", string Kind = "character", bool VisibleToPlayers = false,
    string? TokenImage = null, int? X = null, int? Y = null,
    bool VisibleOnBoard = true);

public sealed record CharacterAppearanceRequest(double TokenScale, double TokenRotation);

public sealed record SetCharacterHpRequest(int Hp);

public sealed record ActivityDto(string Id, string Text, string Time, string Type);

public sealed record SessionDto(
    string Id, string Name, string Code, string GameSystem,
    int Members, IReadOnlyList<CharacterDto> Characters,
    IReadOnlyList<ActivityDto> Activity,
    IReadOnlyList<MapPingDto> Pings,
    bool GridActive,
    int GridCellSize,
    IReadOnlyList<FogRevealDto>? FogReveals = null,
    string? SystemDefinition = null,
    DateTime? ServerTimeUtc = null,
    IReadOnlyList<CampaignBoardTextDto>? BoardTexts = null,
    CombatEncounterDto? CombatEncounter = null,
    bool? FogEnabled = null,
    double? FogOpacity = null,
    double? VisionRadius = null,
    bool? FogStartsCovered = null);

public sealed record FogRevealDto(
    string ParticipantId,
    double X,
    double Y,
    string SceneId = "default",
    bool? IsRevealed = null,
    string? BrushShape = null,
    double? BrushSize = null);

public sealed record FogRevealMutationRequest(
    string SceneId,
    double X,
    double Y,
    bool IsRevealed,
    string? ParticipantId = null,
    IReadOnlyList<FogRevealPointDto>? Points = null,
    bool? StartsCovered = null,
    string? BrushShape = null,
    double? BrushSize = null);

public sealed record FogRevealPointDto(double X, double Y);

public sealed record FogSettingsMutationRequest(
    bool Enabled,
    double? Opacity = null,
    double? VisionRadius = null);

public sealed record CombatantDto(string CharacterId, int Initiative);

public sealed record CombatEncounterDto(
    string Id,
    string SceneId,
    int Round,
    int ActiveIndex,
    IReadOnlyList<CombatantDto> Combatants,
    DateTimeOffset UpdatedAtUtc)
{
    public string? ActiveCharacterId =>
        Combatants.Count == 0 ? null : Combatants[Math.Clamp(ActiveIndex, 0, Combatants.Count - 1)].CharacterId;
}

public sealed record StartCombatRequest(
    string SceneId,
    IReadOnlyList<CombatantDto> Combatants);

public sealed record SetCombatInitiativeRequest(string CharacterId, int Initiative);

public sealed record MoveCharacterRequest(
    string Role, string PlayerName, int X, int Y,
    string? SceneId = null, bool? IsVisible = null);

public sealed record SetGridActiveRequest(string Role, bool Active, int GridCellSize);

public sealed record MapPingDto(
    string Id, string CharacterName, double X, double Y,
    bool IsPermanent, DateTime CreatedAtUtc, DateTime? ExpiresAtUtc);

public sealed record CreateMapPingRequest(
    string Role, string CharacterName, double X, double Y, bool Permanent);

public sealed record RemoveMapPingRequest(string Role, string CharacterName);

public sealed record MapPingMutationDto(MapPingDto? Ping, bool Removed);

public sealed record RollRequest(string Notation, string PlayerName);

public sealed record RollResult(
    string Notation, IReadOnlyList<int> Dice, int Modifier, int Total,
    string PlayerName, string Time);
