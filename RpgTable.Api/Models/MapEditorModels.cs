namespace RpgTable.Api.Models;

public sealed record MapEditorPointDto(double X, double Y);

public sealed record MapEditorRoadDto(
    string Id,
    IReadOnlyList<MapEditorPointDto> Points,
    double Width,
    string Color,
    string Type = "");

public sealed record MapEditorElementDto(
    string Id,
    string Kind,
    string Name,
    string? AssetId,
    double X,
    double Y,
    double Scale,
    bool IsOpen,
    bool IsOn,
    double Rotation = 0);

public sealed record MapEditorProjectDto(
    string Id,
    string Name,
    string? BackgroundAssetId,
    IReadOnlyList<MapEditorElementDto> Elements,
    IReadOnlyList<MapEditorRoadDto> Roads,
    DateTime UpdatedAt,
    bool FogEnabled = false,
    double FogOpacity = .82,
    double VisionRadius = .16,
    string CampaignId = "demo",
    double WorldWidth = 0,
    double WorldHeight = 0,
    int SchemaVersion = 0);

public sealed record SaveMapEditorProjectRequest(
    string Id,
    string Name,
    string? BackgroundAssetId,
    IReadOnlyList<MapEditorElementDto> Elements,
    IReadOnlyList<MapEditorRoadDto> Roads,
    bool FogEnabled = false,
    double FogOpacity = .82,
    double VisionRadius = .16,
    string CampaignId = "demo",
    double WorldWidth = 0,
    double WorldHeight = 0,
    int SchemaVersion = 0);

public sealed record MapEditorAssetDto(
    string Id,
    string Name,
    string Extension,
    long SizeBytes,
    DateTime UploadedAt,
    string CampaignId = "demo");

public sealed record MapScenarioDto(
    string Id,
    string Name,
    string AssetId,
    int GridCellSize,
    long SizeBytes,
    DateTime ImportedAt,
    string CampaignId = "demo");

public sealed record MapScenarioLibraryDto(
    IReadOnlyList<MapScenarioDto> Scenarios,
    string? ActiveScenarioId,
    IReadOnlyDictionary<string, string>? PlayerScenarioIds = null);

public sealed record ScenarioCommandRequest(string Role);
public sealed record AssignScenarioRequest(IReadOnlyList<string>? ParticipantIds = null);

public sealed record MapElementInteractionRequest(string Role, string Action);
