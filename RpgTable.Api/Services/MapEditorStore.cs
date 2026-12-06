using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class MapEditorStore
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly HashSet<string> BuiltInMapAssetIds = new(StringComparer.Ordinal)
    {
        "builtin:rpgTile003.png",
        "builtin:rpgTile008.png",
        "builtin:rpgTile013.png",
        "builtin:rpgTile023.png",
        "builtin:rpgTile039.png",
        "builtin:rpgTile040.png",
        "builtin:rpgTile047.png",
        "builtin:rpgTile056.png",
        "builtin:rpgTile065.png",
        "builtin:rpgTile074.png",
        "builtin:rpgTile083.png",
        "builtin:props/kenney_tree_green.png",
        "builtin:props/kenney_tree_orange.png",
        "builtin:props/kenney_tree_teal.png",
        "builtin:props/kenney_pine_green.png",
        "builtin:props/kenney_pine_orange.png",
        "builtin:props/kenney_pine_teal.png",
        "builtin:props/kenney_bush_green.png",
        "builtin:props/kenney_bush_orange.png",
        "builtin:props/kenney_hedge_green.png",
        "builtin:props/kenney_campfire.png",
        "builtin:props/kenney_cauldron.png",
        "builtin:props/kenney_table_wood.png",
        "builtin:props/kenney_chest_green.png",
        "builtin:props/kenney_barrel.png",
        "builtin:props/kenney_tombstone.png",
        "builtin:props/kenney_tombstone_cross.png",
        "builtin:props/kenney_rocks.png",
        "builtin:props/kenney_coins.png",
        "builtin:props/rl_bush_green.png",
        "builtin:props/rl_bush_orange.png",
        "builtin:props/rl_shelf.png",
        "builtin:props/rl_dresser.png",
        "builtin:props/rl_cabinet.png",
        "builtin:props/nature_tree.png",
        "builtin:props/nature_bush.png",
        "builtin:props/nature_rocks.png",
        "builtin:props/nature_fern.png",
        "builtin:props/nature_pebbles.png",
        "builtin:props/modern_sofa.png",
        "builtin:props/modern_armchair.png",
        "builtin:props/modern_office_chair.png",
        "builtin:props/modern_table.png",
        "builtin:props/modern_car.png",
        "builtin:props/modern_bed.png",
        "builtin:props/paranormal_chair.png",
        "builtin:props/paranormal_desk.png",
        "builtin:props/paranormal_plant.png",
    };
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
        if (scenarioLibrary?.ActiveScenarioId is { Length: > 0 } legacyScenarioId)
            _activeScenarioIds.TryAdd("demo", legacyScenarioId);
        foreach (var campaignId in _activeScenarioIds.Keys.ToArray())
        {
            if (!_scenarios.Any(scenario => scenario.Id == _activeScenarioIds[campaignId] && scenario.CampaignId == campaignId))
                _activeScenarioIds.Remove(campaignId);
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

    public MapScenarioLibraryDto GetScenarioLibrary(string campaignId = "demo")
    {
        lock (_gate)
            return new MapScenarioLibraryDto(
                _scenarios.Where(scenario => scenario.CampaignId == campaignId)
                    .OrderByDescending(scenario => scenario.ImportedAt).ToArray(),
                _activeScenarioIds.GetValueOrDefault(campaignId));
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
            PersistScenarioLibrary();
            RemoveUnusedAsset(scenario.AssetId);
            return (true, null, wasActive);
        }
    }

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
            _activeScenarioIds.GetValueOrDefault("demo")));

    public MapEditorProjectDto SaveProject(SaveMapEditorProjectRequest request, string campaignId = "demo")
    {
        var name = request.Name.Trim();
        if (string.IsNullOrWhiteSpace(request.Id)) throw new ArgumentException("O mapa precisa de um identificador.");
        if (string.IsNullOrWhiteSpace(name)) throw new ArgumentException("Dê um nome ao mapa.");
        if (request.Elements.Count > 500) throw new ArgumentException("O mapa pode ter até 500 objetos.");
        if (request.Roads.Count > 300) throw new ArgumentException("O mapa pode ter até 300 estradas.");

        var project = new MapEditorProjectDto(
            request.Id.Trim(), name[..Math.Min(name.Length, 100)], request.BackgroundAssetId,
            request.Elements.Take(500).Select(element => element with
            {
                X = Math.Clamp(element.X, 0, 1),
                Y = Math.Clamp(element.Y, 0, 1),
                Scale = Math.Clamp(element.Scale, .2, 4),
                Rotation = ((element.Rotation % 360) + 360) % 360,
            }).ToArray(),
            request.Roads.Take(300).Select(road => road with
            {
                Points = road.Points.Take(5000).Select(point => new MapEditorPointDto(Math.Clamp(point.X, 0, 1), Math.Clamp(point.Y, 0, 1))).ToArray(),
                Width = Math.Clamp(road.Width, .001, .2),
            }).ToArray(),
            DateTime.UtcNow,
            request.FogEnabled,
            Math.Clamp(request.FogOpacity, .2, .95),
            Math.Clamp(request.VisionRadius, .05, .5),
            campaignId);

        lock (_gate)
        {
            if (project.BackgroundAssetId is not null &&
                !BuiltInMapAssetIds.Contains(project.BackgroundAssetId) &&
                !_assets.Any(asset => asset.Id == project.BackgroundAssetId && asset.CampaignId == campaignId))
                throw new ArgumentException("A imagem de fundo não pertence a esta campanha.");
            if (project.Elements.Any(element =>
                    element.AssetId is not null &&
                    !BuiltInMapAssetIds.Contains(element.AssetId) &&
                    !_assets.Any(asset => asset.Id == element.AssetId && asset.CampaignId == campaignId)))
                throw new ArgumentException("Um dos arquivos do mapa não pertence a esta campanha.");
            var index = _projects.FindIndex(item => item.Id == project.Id && item.CampaignId == campaignId);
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
        string? ActiveScenarioId = null);
}
