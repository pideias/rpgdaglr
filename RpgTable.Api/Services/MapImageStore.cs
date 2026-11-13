using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class MapImageStore
{
    private readonly object _gate = new();
    private readonly string _folder;
    private readonly string _metadataPath;
    private MapImageDto? _current;

    public MapImageStore(IWebHostEnvironment environment)
    {
        _folder = Path.Combine(environment.ContentRootPath, "App_Data", "maps");
        _metadataPath = Path.Combine(_folder, "current.json");
        Directory.CreateDirectory(_folder);
        try
        {
            if (File.Exists(_metadataPath))
            {
                _current = JsonSerializer.Deserialize<MapImageDto>(File.ReadAllText(_metadataPath));
                if (_current is not null && !File.Exists(GetPath(_current))) _current = null;
            }
        }
        catch (JsonException)
        {
            _current = null;
        }
    }

    public MapImageDto? GetCurrent()
    {
        lock (_gate) return _current;
    }

    public async Task<MapImageDto> SaveAsync(string name, string extension, long sizeBytes, Stream source, CancellationToken cancellationToken)
    {
        var id = Guid.NewGuid().ToString("N");
        var map = new MapImageDto(id, name, extension, sizeBytes, DateTime.UtcNow);
        var path = GetPath(map);
        await using (var output = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None, 81920, useAsync: true))
            await source.CopyToAsync(output, cancellationToken);

        lock (_gate)
        {
            var previous = _current;
            _current = map;
            File.WriteAllText(_metadataPath, JsonSerializer.Serialize(map));
            if (previous is not null)
            {
                try { File.Delete(GetPath(previous)); } catch (IOException) { }
            }
        }
        return map;
    }

    public (string? Path, string ContentType) GetCurrentFile()
    {
        lock (_gate)
        {
            if (_current is null) return (null, "application/octet-stream");
            var path = GetPath(_current);
            return File.Exists(path) ? (path, GetContentType(_current.Extension)) : (null, "application/octet-stream");
        }
    }

    private string GetPath(MapImageDto map) => Path.Combine(_folder, $"{map.Id}{map.Extension}");

    private static string GetContentType(string extension) => extension.ToLowerInvariant() switch
    {
        ".png" => "image/png",
        ".jpg" or ".jpeg" => "image/jpeg",
        ".webp" => "image/webp",
        _ => "application/octet-stream",
    };
}
