namespace RpgTable.Api.Models;

public sealed record MapEditorPointDto(double X, double Y);

public sealed record MapEditorRoadDto(
    string Id,
    IReadOnlyList<MapEditorPointDto> Points,
    double Width,
    string Color);

public sealed record MapEditorElementDto(
    string Id,
    string Kind,
    string Name,
    string? AssetId,
    double X,
    double Y,
    double Scale,
    bool IsOpen,
    bool IsOn);

public sealed record MapEditorProjectDto(
    string Id,
    string Name,
    string? BackgroundAssetId,
    IReadOnlyList<MapEditorElementDto> Elements,
    IReadOnlyList<MapEditorRoadDto> Roads,
    DateTime UpdatedAt);

public sealed record SaveMapEditorProjectRequest(
    string Id,
    string Name,
    string? BackgroundAssetId,
    IReadOnlyList<MapEditorElementDto> Elements,
    IReadOnlyList<MapEditorRoadDto> Roads);

public sealed record MapEditorAssetDto(
    string Id,
    string Name,
    string Extension,
    long SizeBytes,
    DateTime UploadedAt);

public sealed record MapScenarioDto(
    string Id,
    string Name,
    string AssetId,
    int GridCellSize,
    long SizeBytes,
    DateTime ImportedAt);

public sealed record MapScenarioLibraryDto(
    IReadOnlyList<MapScenarioDto> Scenarios,
    string? ActiveScenarioId);

public sealed record ScenarioCommandRequest(string Role);

public sealed record MapElementInteractionRequest(string Role, string Action);
