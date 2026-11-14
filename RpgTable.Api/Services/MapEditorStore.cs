using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class MapEditorStore
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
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
    private string? _publishedProjectId;
    private string? _activeScenarioId;

    public MapEditorStore(IWebHostEnvironment environment)
    {
        _directory = Path.Combine(environment.ContentRootPath, "App_Data", "map-editor");
        _assetDirectory = Path.Combine(_directory, "assets");
        _projectsFile = Path.Combine(_directory, "projects.json");
        _assetsFile = Path.Combine(_directory, "assets.json");
        _publishedFile = Path.Combine(_directory, "published.json");
        _scenariosFile = Path.Combine(_directory, "scenarios.json");
        Directory.CreateDirectory(_assetDirectory);
        _projects = Read<List<MapEditorProjectDto>>(_projectsFile) ?? [];
        _assets = Read<List<MapEditorAssetDto>>(_assetsFile) ?? [];
        _publishedProjectId = Read<PublishedProject>(_publishedFile)?.ProjectId;
        var scenarioLibrary = Read<StoredScenarioLibrary>(_scenariosFile);
        _scenarios = scenarioLibrary?.Scenarios.ToList() ?? [];
        _activeScenarioId = _scenarios.Any(scenario => scenario.Id == scenarioLibrary?.ActiveScenarioId)
            ? scenarioLibrary?.ActiveScenarioId
            : null;
    }

    public IReadOnlyList<MapEditorProjectDto> GetProjects()
    {
        lock (_gate) return _projects.OrderByDescending(project => project.UpdatedAt).ToArray();
    }

    public MapEditorProjectDto? GetProject(string id)
    {
        lock (_gate) return _projects.FirstOrDefault(project => project.Id == id);
    }

    public MapEditorProjectDto? GetPublishedProject()
    {
        lock (_gate) return _projects.FirstOrDefault(project => project.Id == _publishedProjectId);
    }

    public IReadOnlyList<MapEditorAssetDto> GetAssets()
    {
        lock (_gate) return _assets.OrderByDescending(asset => asset.UploadedAt).ToArray();
    }

    public MapScenarioLibraryDto GetScenarioLibrary()
    {
        lock (_gate)
            return new MapScenarioLibraryDto(
                _scenarios.OrderByDescending(scenario => scenario.ImportedAt).ToArray(),
                _activeScenarioId);
    }

    public MapScenarioDto AddScenario(string name, string assetId, int gridCellSize)
    {
        var cleanName = name.Trim();
        if (string.IsNullOrWhiteSpace(cleanName)) throw new ArgumentException("Dê um nome ao cenário.");

        lock (_gate)
        {
            var asset = _assets.FirstOrDefault(item => item.Id == assetId);
            if (asset is null) throw new ArgumentException("A imagem do cenário não foi encontrada.");

            var scenario = new MapScenarioDto(
                Guid.NewGuid().ToString("N"), cleanName[..Math.Min(cleanName.Length, 100)],
                asset.Id, Math.Clamp(gridCellSize, 12, 128), asset.SizeBytes, DateTime.UtcNow);
            _scenarios.Add(scenario);
            PersistScenarioLibrary();
            return scenario;
        }
    }

    public (bool Success, string? Error, MapScenarioDto? Scenario) UseScenario(string id, string role)
    {
        if (!string.Equals(role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return (false, "Somente o mestre pode escolher o cenário da sessão.", null);

        lock (_gate)
        {
            var scenario = _scenarios.FirstOrDefault(item => item.Id == id);
            if (scenario is null) return (false, "Cenário não encontrado.", null);
            _activeScenarioId = scenario.Id;
            PersistScenarioLibrary();
            return (true, null, scenario);
        }
    }

    public (bool Success, string? Error, bool WasActive) DeleteScenario(string id, string role)
    {
        if (!string.Equals(role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return (false, "Somente o mestre pode excluir cenários.", false);

        lock (_gate)
        {
            var scenario = _scenarios.FirstOrDefault(item => item.Id == id);
            if (scenario is null) return (false, "Cenário não encontrado.", false);

            var wasActive = _activeScenarioId == scenario.Id;
            _scenarios.Remove(scenario);
            if (wasActive) _activeScenarioId = null;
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
        Persist(_scenariosFile, new StoredScenarioLibrary(_scenarios.ToArray(), _activeScenarioId));

    public MapEditorProjectDto SaveProject(SaveMapEditorProjectRequest request)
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
            }).ToArray(),
            request.Roads.Take(300).Select(road => road with
            {
                Points = road.Points.Take(5000).Select(point => new MapEditorPointDto(Math.Clamp(point.X, 0, 1), Math.Clamp(point.Y, 0, 1))).ToArray(),
                Width = Math.Clamp(road.Width, .001, .2),
            }).ToArray(),
            DateTime.UtcNow);

        lock (_gate)
        {
            var index = _projects.FindIndex(item => item.Id == project.Id);
            if (index < 0) _projects.Add(project);
            else _projects[index] = project;
            Persist(_projectsFile, _projects);
        }
        return project;
    }

    public async Task<MapEditorAssetDto> AddAssetAsync(string name, string extension, long size, Stream source, CancellationToken cancellationToken)
    {
        var asset = new MapEditorAssetDto(Guid.NewGuid().ToString("N"), name, extension, size, DateTime.UtcNow);
        await using (var output = new FileStream(AssetPath(asset), FileMode.CreateNew, FileAccess.Write, FileShare.None, 81920, useAsync: true))
            await source.CopyToAsync(output, cancellationToken);
        lock (_gate)
        {
            _assets.Add(asset);
            Persist(_assetsFile, _assets);
        }
        return asset;
    }

    public string? GetAssetPath(string id)
    {
        lock (_gate)
        {
            var asset = _assets.FirstOrDefault(item => item.Id == id);
            if (asset is null) return null;
            var path = AssetPath(asset);
            return File.Exists(path) ? path : null;
        }
    }

    public (bool Success, string? Error, MapEditorProjectDto? Project) Publish(string id)
    {
        lock (_gate)
        {
            if (!_projects.Any(project => project.Id == id)) return (false, "Mapa não encontrado.", null);
            _publishedProjectId = id;
            Persist(_publishedFile, new PublishedProject(id));
            return (true, null, _projects.First(project => project.Id == id));
        }
    }

    public (bool Success, string? Error, MapEditorProjectDto? Project) Interact(string elementId, MapElementInteractionRequest request)
    {
        lock (_gate)
        {
            var projectIndex = _projects.FindIndex(project => project.Id == _publishedProjectId);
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

    private sealed record PublishedProject(string ProjectId);
    private sealed record StoredScenarioLibrary(MapScenarioDto[] Scenarios, string? ActiveScenarioId);
}
