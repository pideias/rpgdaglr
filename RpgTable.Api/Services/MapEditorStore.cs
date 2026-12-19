using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class MapEditorStore
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly HashSet<string> BuiltInMapAssetIds =
        LoadMapAssetIds(available: true);
    private static readonly HashSet<string> UnavailableLegacyMapAssetIds =
        LoadMapAssetIds(available: false);
    private readonly object _gate = new();
    private readonly string _directory;
    private readonly string _assetDirectory;
    private readonly string _projectsFile;
    private readonly string _assetsFile;
    private readonly string _publishedFile;
    private readonly string _scenariosFile;
    private readonly List<MapEditorProjectDto> _projects;
    private readonly List<MapEditorAssetDto> _assets;
    private readonly List<MapScenarioDto> _scenarios;
    private readonly Dictionary<string, string> _publishedProjectIds;
    private readonly Dictionary<string, string> _activeScenarioIds;
    private readonly Dictionary<string, Dictionary<string, string>> _playerScenarioIds;

    private static HashSet<string> LoadMapAssetIds(bool available)
    {
        var path = Path.Combine(
            AppContext.BaseDirectory,
            "assets",
            "map_asset_registry.json");
        using var document = JsonDocument.Parse(File.ReadAllText(path));
        return document.RootElement
            .GetProperty("assets")
            .EnumerateArray()
            .Where(asset =>
            {
                var isAvailable = !asset.TryGetProperty("available", out var value) ||
                    value.GetBoolean();
                return isAvailable == available;
            })
            .Select(asset => asset.GetProperty("id").GetString()!)
            .ToHashSet(StringComparer.Ordinal);
    }

    public MapEditorStore(IWebHostEnvironment environment, IConfiguration configuration)
    {
        _directory = string.IsNullOrWhiteSpace(configuration["MapEditor:StorageDirectory"])
            ? Path.Combine(environment.ContentRootPath, "App_Data", "map-editor")
            : Path.GetFullPath(configuration["MapEditor:StorageDirectory"]!);
        _assetDirectory = Path.Combine(_directory, "assets");
        _projectsFile = Path.Combine(_directory, "projects.json");
        _assetsFile = Path.Combine(_directory, "assets.json");
        _publishedFile = Path.Combine(_directory, "published.json");
        _scenariosFile = Path.Combine(_directory, "scenarios.json");
        Directory.CreateDirectory(_assetDirectory);
        _projects = Read<List<MapEditorProjectDto>>(_projectsFile) ?? [];
        _assets = Read<List<MapEditorAssetDto>>(_assetsFile) ?? [];
        _publishedProjectIds = Read<Dictionary<string, string>>(_publishedFile) ?? new Dictionary<string, string>();
        if (_publishedProjectIds.Count == 1 && _publishedProjectIds.Remove("projectId", out var legacyProjectId))
            _publishedProjectIds["demo"] = legacyProjectId;
        var scenarioLibrary = Read<StoredScenarioLibrary>(_scenariosFile);
        _scenarios = scenarioLibrary?.Scenarios.ToList() ?? [];
        _activeScenarioIds = scenarioLibrary?.ActiveScenarioIds ?? new Dictionary<string, string>();
        _playerScenarioIds =
            scenarioLibrary?.PlayerScenarioIds ??
            new Dictionary<string, Dictionary<string, string>>();
        if (scenarioLibrary?.ActiveScenarioId is { Length: > 0 } legacyScenarioId)
            _activeScenarioIds.TryAdd("demo", legacyScenarioId);
        foreach (var campaignId in _activeScenarioIds.Keys.ToArray())
        {
            if (!_scenarios.Any(scenario => scenario.Id == _activeScenarioIds[campaignId] && scenario.CampaignId == campaignId))
                _activeScenarioIds.Remove(campaignId);
        }
        foreach (var campaignId in _playerScenarioIds.Keys.ToArray())
        {
            var assignments = _playerScenarioIds[campaignId];
            foreach (var participantId in assignments.Keys.ToArray())
            {
                if (string.IsNullOrWhiteSpace(participantId) ||
                    !_scenarios.Any(scenario =>
                        scenario.Id == assignments[participantId] &&
                        scenario.CampaignId == campaignId))
                {
                    assignments.Remove(participantId);
                }
            }
            if (assignments.Count == 0) _playerScenarioIds.Remove(campaignId);
        }
    }

    public IReadOnlyList<MapEditorProjectDto> GetProjects(string campaignId = "demo")
    {
        lock (_gate) return _projects.Where(project => project.CampaignId == campaignId)
            .OrderByDescending(project => project.UpdatedAt).ToArray();
    }

    public MapEditorProjectDto? GetProject(string id, string campaignId = "demo")
    {
        lock (_gate) return _projects.FirstOrDefault(project => project.Id == id && project.CampaignId == campaignId);
    }

    public MapEditorProjectDto? GetPublishedProject(string campaignId = "demo")
    {
        lock (_gate)
        {
            return _publishedProjectIds.TryGetValue(campaignId, out var id)
                ? _projects.FirstOrDefault(project => project.Id == id && project.CampaignId == campaignId)
                : null;
        }
    }

    public IReadOnlyList<MapEditorAssetDto> GetAssets(string campaignId = "demo")
    {
        lock (_gate) return _assets.Where(asset => asset.CampaignId == campaignId)
            .OrderByDescending(asset => asset.UploadedAt).ToArray();
    }

    public MapScenarioLibraryDto GetScenarioLibrary(
        string campaignId = "demo",
        string? participantId = null,
        bool includeAll = false)
    {
        lock (_gate)
        {
            var activeScenarioId = participantId is null
                ? _activeScenarioIds.GetValueOrDefault(campaignId)
                : ActiveScenarioFor(campaignId, participantId);
            var scenarios = _scenarios
                .Where(scenario =>
                    scenario.CampaignId == campaignId &&
                    (includeAll || scenario.Id == activeScenarioId))
                .OrderByDescending(scenario => scenario.ImportedAt)
                .ToArray();
            return new MapScenarioLibraryDto(
                scenarios,
                activeScenarioId,
                includeAll
                    ? _playerScenarioIds.GetValueOrDefault(campaignId)
                        ?? new Dictionary<string, string>()
                    : null);
        }
    }

    public HashSet<string> GetVisibleSceneIds(string campaignId, string participantId)
    {
        lock (_gate)
        {
            var sceneId = ActiveScenarioFor(campaignId, participantId) is { } scenarioId
                ? $"scenario:{scenarioId}"
                : _publishedProjectIds.TryGetValue(campaignId, out var projectId)
                    ? $"project:{projectId}"
                    : "default";
            return [sceneId];
        }
    }

    public bool CanViewScene(string campaignId, string participantId, string sceneId) =>
        GetVisibleSceneIds(campaignId, participantId).Contains(sceneId);

    public bool CanViewAsset(string campaignId, string participantId, string assetId)
    {
        lock (_gate)
        {
            var activeScenarioId = ActiveScenarioFor(campaignId, participantId);
            if (activeScenarioId is not null &&
                _scenarios.Any(scenario =>
                    scenario.CampaignId == campaignId &&
                    scenario.Id == activeScenarioId &&
                    scenario.AssetId == assetId))
            {
                return true;
            }

            if (!_publishedProjectIds.TryGetValue(campaignId, out var projectId)) return false;
            var project = _projects.FirstOrDefault(item =>
                item.CampaignId == campaignId && item.Id == projectId);
            return project is not null &&
                (project.BackgroundAssetId == assetId ||
                 project.Elements.Any(element => element.AssetId == assetId));
        }
    }

    public MapScenarioDto AddScenario(string name, string assetId, int gridCellSize, string campaignId = "demo")
    {
        var cleanName = name.Trim();
        if (string.IsNullOrWhiteSpace(cleanName)) throw new ArgumentException("Dê um nome ao cenário.");

        lock (_gate)
        {
            var asset = _assets.FirstOrDefault(item => item.Id == assetId && item.CampaignId == campaignId);
            if (asset is null) throw new ArgumentException("A imagem do cenário não foi encontrada.");

            var scenario = new MapScenarioDto(
                Guid.NewGuid().ToString("N"), cleanName[..Math.Min(cleanName.Length, 100)],
                asset.Id, Math.Clamp(gridCellSize, 12, 128), asset.SizeBytes, DateTime.UtcNow, campaignId);
            _scenarios.Add(scenario);
            PersistScenarioLibrary();
            return scenario;
        }
    }

    public (bool Success, string? Error, MapScenarioDto? Scenario) UseScenario(string id, string role, string campaignId = "demo")
    {
        if (!string.Equals(role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return (false, "Somente o mestre pode escolher o cenário da sessão.", null);

        lock (_gate)
        {
            var scenario = _scenarios.FirstOrDefault(item => item.Id == id && item.CampaignId == campaignId);
            if (scenario is null) return (false, "Cenário não encontrado.", null);
            _activeScenarioIds[campaignId] = scenario.Id;
            _playerScenarioIds.Remove(campaignId);
            PersistScenarioLibrary();
            return (true, null, scenario);
        }
    }

    public (bool Success, string? Error, MapScenarioDto? Scenario) AssignScenario(
        string id,
        IReadOnlyCollection<string> participantIds,
        string role,
        string campaignId = "demo")
    {
        if (!string.Equals(role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return (false, "Somente o mestre pode atribuir cenários.", null);
        var selectedParticipants = participantIds
            .Where(participantId => !string.IsNullOrWhiteSpace(participantId))
            .ToHashSet(StringComparer.Ordinal);
        if (selectedParticipants.Count == 0)
            return (false, "Escolha um jogador para atribuir o cenário.", null);

        lock (_gate)
        {
            var scenario = _scenarios.FirstOrDefault(item =>
                item.Id == id && item.CampaignId == campaignId);
            if (scenario is null) return (false, "Cenário não encontrado.", null);
            if (_activeScenarioIds.GetValueOrDefault(campaignId) == scenario.Id)
                _activeScenarioIds.Remove(campaignId);
            if (!_playerScenarioIds.TryGetValue(campaignId, out var assignments))
            {
                assignments = new Dictionary<string, string>();
                _playerScenarioIds[campaignId] = assignments;
            }
            foreach (var oldAssignment in assignments
                .Where(item =>
                    item.Value == scenario.Id &&
                    !selectedParticipants.Contains(item.Key))
                .Select(item => item.Key)
                .ToArray())
            {
                assignments.Remove(oldAssignment);
            }
            foreach (var participantId in selectedParticipants)
            {
                assignments[participantId] = scenario.Id;
            }
            PersistScenarioLibrary();
            return (true, null, scenario);
        }
    }

    public (bool Success, string? Error, bool WasActive) DeleteScenario(string id, string role, string campaignId = "demo")
    {
        if (!string.Equals(role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return (false, "Somente o mestre pode excluir cenários.", false);

        lock (_gate)
        {
            var scenario = _scenarios.FirstOrDefault(item => item.Id == id && item.CampaignId == campaignId);
            if (scenario is null) return (false, "Cenário não encontrado.", false);

            var wasActive = _activeScenarioIds.GetValueOrDefault(campaignId) == scenario.Id;
            _scenarios.Remove(scenario);
            if (wasActive) _activeScenarioIds.Remove(campaignId);
            var removedAssignments = false;
            if (_playerScenarioIds.TryGetValue(campaignId, out var assignments))
            {
                foreach (var participantId in assignments
                    .Where(item => item.Value == scenario.Id)
                    .Select(item => item.Key)
                    .ToArray())
                {
                    assignments.Remove(participantId);
                    removedAssignments = true;
                }
                if (assignments.Count == 0) _playerScenarioIds.Remove(campaignId);
            }
            PersistScenarioLibrary();
            RemoveUnusedAsset(scenario.AssetId);
            return (true, null, wasActive || removedAssignments);
        }
    }

    private string? ActiveScenarioFor(string campaignId, string participantId) =>
        _playerScenarioIds.TryGetValue(campaignId, out var assignments) &&
            assignments.TryGetValue(participantId, out var assignedScenarioId)
                ? assignedScenarioId
                : _activeScenarioIds.GetValueOrDefault(campaignId);

    private void RemoveUnusedAsset(string assetId)
    {
        var referencedByProject = _projects.Any(project =>
            project.BackgroundAssetId == assetId ||
            project.Elements.Any(element => element.AssetId == assetId));
        if (referencedByProject || _scenarios.Any(scenario => scenario.AssetId == assetId)) return;

        var asset = _assets.FirstOrDefault(item => item.Id == assetId);
        if (asset is null) return;
        try
        {
            var path = AssetPath(asset);
            if (File.Exists(path)) File.Delete(path);
            _assets.Remove(asset);
            Persist(_assetsFile, _assets);
        }
        catch (IOException)
        {
            // The scenario is removed from the library even if the asset is temporarily locked.
        }
    }

    private void PersistScenarioLibrary() =>
        Persist(_scenariosFile, new StoredScenarioLibrary(
            _scenarios.ToArray(),
            _activeScenarioIds,
            _activeScenarioIds.GetValueOrDefault("demo"),
            _playerScenarioIds));

    public MapEditorProjectDto SaveProject(SaveMapEditorProjectRequest request, string campaignId = "demo")
    {
        var name = request.Name.Trim();
        if (string.IsNullOrWhiteSpace(request.Id)) throw new ArgumentException("O mapa precisa de um identificador.");
        if (string.IsNullOrWhiteSpace(name)) throw new ArgumentException("Dê um nome ao mapa.");
        if (request.Elements.Count > 500) throw new ArgumentException("O mapa pode ter até 500 objetos.");
        if (request.Roads.Count > 300) throw new ArgumentException("O mapa pode ter até 300 estradas.");
        if (request.Roads.Any(road => road.Points.Count > 5000))
            throw new ArgumentException("Cada traço do mapa pode ter até 5.000 pontos.");
        var roadTypes = new HashSet<string>(
            ["wall", "room", "road", "path", "freehand", "shape"],
            StringComparer.Ordinal);
        if (request.Roads.Any(road =>
                !string.IsNullOrEmpty(road.Type) && !roadTypes.Contains(road.Type)))
            throw new ArgumentException("Um traço do mapa tem um tipo desconhecido.");
        if (request.SchemaVersion < 0 || request.SchemaVersion > 1)
            throw new ArgumentException("A versão do formato do mapa não é compatível com esta API.");

        const double defaultWorldWidth = 1000;
        const double defaultWorldHeight = 1000;
        var hasWorldCoordinates =
            double.IsFinite(request.WorldWidth) &&
            request.WorldWidth > 0 &&
            double.IsFinite(request.WorldHeight) &&
            request.WorldHeight > 0;
        if (request.SchemaVersion > 0 && !hasWorldCoordinates)
            throw new ArgumentException("O mapa está incompleto: faltam dimensões válidas do mundo.");
        var worldWidth = hasWorldCoordinates
            ? Math.Clamp(request.WorldWidth, 100, 100000)
            : defaultWorldWidth;
        var worldHeight = hasWorldCoordinates
            ? Math.Clamp(request.WorldHeight, 100, 100000)
            : defaultWorldHeight;
        double Coordinate(double value, double extent)
        {
            if (!double.IsFinite(value)) return 0;
            return Math.Clamp(hasWorldCoordinates ? value : value * extent, 0, extent);
        }

        var project = new MapEditorProjectDto(
            request.Id.Trim(), name[..Math.Min(name.Length, 100)], request.BackgroundAssetId,
            request.Elements.Take(500).Select(element => element with
            {
                X = Coordinate(element.X, worldWidth),
                Y = Coordinate(element.Y, worldHeight),
                Scale = Math.Clamp(element.Scale, .2, 4),
                Rotation = ((element.Rotation % 360) + 360) % 360,
            }).ToArray(),
            request.Roads.Take(300).Select(road => road with
            {
                Points = road.Points.Select(point => new MapEditorPointDto(
                    Coordinate(point.X, worldWidth),
                    Coordinate(point.Y, worldHeight))).ToArray(),
                Width = Math.Clamp(road.Width, .001, .2),
                Type = string.IsNullOrEmpty(road.Type)
                    ? road.Color == "#343434" ? "wall" : "road"
                    : road.Type,
            }).ToArray(),
            DateTime.UtcNow,
            request.FogEnabled,
            Math.Clamp(request.FogOpacity, .2, .95),
            Math.Clamp(request.VisionRadius, .05, .5),
            campaignId,
            worldWidth,
            worldHeight,
            1);

        lock (_gate)
        {
            var existing = _projects.FirstOrDefault(item =>
                item.Id == project.Id && item.CampaignId == campaignId);
            bool IsAllowedAsset(string assetId)
            {
                if (BuiltInMapAssetIds.Contains(assetId) ||
                    _assets.Any(asset =>
                        asset.Id == assetId && asset.CampaignId == campaignId))
                    return true;
                if (!UnavailableLegacyMapAssetIds.Contains(assetId) || existing is null)
                    return false;
                return existing.BackgroundAssetId == assetId ||
                    existing.Elements.Any(element => element.AssetId == assetId);
            }

            if (project.BackgroundAssetId is not null &&
                !IsAllowedAsset(project.BackgroundAssetId))
                throw new ArgumentException("A imagem de fundo não pertence a esta campanha.");
            if (project.Elements.Any(element =>
                    element.AssetId is not null &&
                    !IsAllowedAsset(element.AssetId)))
                throw new ArgumentException("Um dos arquivos do mapa não pertence a esta campanha.");
            var index = _projects.FindIndex(item =>
                item.Id == project.Id && item.CampaignId == campaignId);
            if (index < 0) _projects.Add(project);
            else _projects[index] = project;
            Persist(_projectsFile, _projects);
        }
        return project;
    }

    public async Task<MapEditorAssetDto> AddAssetAsync(string name, string extension, long size, Stream source, CancellationToken cancellationToken, string campaignId = "demo")
    {
        var asset = new MapEditorAssetDto(Guid.NewGuid().ToString("N"), name, extension, size, DateTime.UtcNow, campaignId);
        await using (var output = new FileStream(AssetPath(asset), FileMode.CreateNew, FileAccess.Write, FileShare.None, 81920, useAsync: true))
            await source.CopyToAsync(output, cancellationToken);
        lock (_gate)
        {
            _assets.Add(asset);
            Persist(_assetsFile, _assets);
        }
        return asset;
    }

    public string? GetAssetPath(string id, string campaignId = "demo")
    {
        lock (_gate)
        {
            var asset = _assets.FirstOrDefault(item => item.Id == id && item.CampaignId == campaignId);
            if (asset is null) return null;
            var path = AssetPath(asset);
            return File.Exists(path) ? path : null;
        }
    }

    public (bool Success, string? Error, MapEditorProjectDto? Project) Publish(string id, string campaignId = "demo")
    {
        lock (_gate)
        {
            if (!_projects.Any(project => project.Id == id && project.CampaignId == campaignId)) return (false, "Mapa não encontrado.", null);
            _publishedProjectIds[campaignId] = id;
            Persist(_publishedFile, _publishedProjectIds);
            return (true, null, _projects.First(project => project.Id == id && project.CampaignId == campaignId));
        }
    }

    public (bool Success, string? Error, MapEditorProjectDto? Project) Interact(string elementId, MapElementInteractionRequest request, string campaignId = "demo")
    {
        lock (_gate)
        {
            if (!_publishedProjectIds.TryGetValue(campaignId, out var publishedProjectId))
                return (false, "Ainda não há um mapa publicado na campanha.", null);
            var projectIndex = _projects.FindIndex(project => project.Id == publishedProjectId && project.CampaignId == campaignId);
            if (projectIndex < 0) return (false, "Ainda não há um mapa publicado na sessão.", null);
            var project = _projects[projectIndex];
            var elements = project.Elements.ToArray();
            var index = Array.FindIndex(elements, element => element.Id == elementId);
            if (index < 0) return (false, "Objeto do mapa não encontrado.", null);

            var element = elements[index];
            var action = request.Action.Trim().ToLowerInvariant();
            var isMaster = string.Equals(request.Role, "Mestre", StringComparison.OrdinalIgnoreCase);
            if (element.Kind == "door" && action == "toggle-door")
                elements[index] = element with { IsOpen = !element.IsOpen };
            else if (element.Kind == "light" && action == "toggle-light" && isMaster)
                elements[index] = element with { IsOn = !element.IsOn };
            else
                return (false, "Essa ação não é permitida para esse objeto.", null);

            project = project with { Elements = elements, UpdatedAt = DateTime.UtcNow };
            _projects[projectIndex] = project;
            Persist(_projectsFile, _projects);
            return (true, null, project);
        }
    }

    private string AssetPath(MapEditorAssetDto asset) => Path.Combine(_assetDirectory, $"{asset.Id}{asset.Extension}");

    private T? Read<T>(string path) where T : class =>
        File.Exists(path) ? JsonSerializer.Deserialize<T>(File.ReadAllText(path), JsonOptions) : null;

    private static void Persist<T>(string path, T value)
    {
        var temporary = path + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(value, JsonOptions));
        File.Move(temporary, path, overwrite: true);
    }

    private sealed record StoredScenarioLibrary(
        MapScenarioDto[] Scenarios,
        Dictionary<string, string>? ActiveScenarioIds = null,
        string? ActiveScenarioId = null,
        Dictionary<string, Dictionary<string, string>>? PlayerScenarioIds = null);
}
