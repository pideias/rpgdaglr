using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class MusicLibraryStore
{
    private readonly object _gate = new();
    private readonly string _folder;
    private readonly string _catalogPath;
    private readonly List<MusicTrackDto> _tracks;
    private MusicPlaybackDto _playback = new(null, "stopped", 0, 0, DateTime.UtcNow);

    public MusicLibraryStore(IWebHostEnvironment environment)
    {
        _folder = Path.Combine(environment.ContentRootPath, "App_Data", "music");
        _catalogPath = Path.Combine(_folder, "library.json");
        Directory.CreateDirectory(_folder);
        try
        {
            _tracks = File.Exists(_catalogPath)
                ? JsonSerializer.Deserialize<List<MusicTrackDto>>(File.ReadAllText(_catalogPath)) ?? []
                : [];
        }
        catch (JsonException)
        {
            _tracks = [];
        }
    }

    public IReadOnlyList<MusicTrackDto> GetTracks()
    {
        lock (_gate) return _tracks.OrderByDescending(track => track.AddedAt).ToArray();
    }

    public async Task<MusicTrackDto> AddTrackAsync(string name, long size, Stream content, CancellationToken cancellationToken)
    {
        var id = Guid.NewGuid().ToString("N");
        var fileName = $"{id}.mp3";
        var path = Path.Combine(_folder, fileName);
        await using (var output = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None, 81920, useAsync: true))
            await content.CopyToAsync(output, cancellationToken);

        var track = new MusicTrackDto(id, name, fileName, size, DateTime.UtcNow);
        lock (_gate)
        {
            _tracks.Add(track);
            File.WriteAllText(_catalogPath, JsonSerializer.Serialize(_tracks));
        }
        return track;
    }

    public string? GetFilePath(string id)
    {
        lock (_gate)
        {
            var track = _tracks.FirstOrDefault(item => item.Id == id);
            if (track is null) return null;
            var path = Path.Combine(_folder, track.FileName);
            return File.Exists(path) ? path : null;
        }
    }

    public MusicPlaybackDto GetPlayback()
    {
        lock (_gate)
        {
            if (_playback.Status != "playing") return _playback;
            var elapsed = (long)(DateTime.UtcNow - _playback.UpdatedAt).TotalMilliseconds;
            return _playback with { PositionMs = Math.Max(0, _playback.PositionMs + elapsed) };
        }
    }

    public (bool Success, string? Error, MusicPlaybackDto? State) Execute(MusicCommandRequest request)
    {
        lock (_gate)
        {
            var action = request.Action.Trim().ToLowerInvariant();
            if (action is not ("play" or "pause" or "resume" or "stop" or "seek"))
                return (false, "Comando de música inválido.", null);

            var trackId = string.IsNullOrWhiteSpace(request.TrackId) ? _playback.TrackId : request.TrackId;
            if ((action is "play" or "seek") && (trackId is null || !_tracks.Any(track => track.Id == trackId)))
                return (false, "Escolha uma música válida antes de tocar.", null);

            var position = Math.Clamp(request.PositionMs, 0, 86_400_000);
            if (action == "play") position = 0;
            if (action == "stop") position = 0;
            var status = action == "seek" ? _playback.Status : action switch
            {
                "play" or "resume" => "playing",
                "pause" => "paused",
                _ => "stopped",
            };
            _playback = new MusicPlaybackDto(trackId, status, position, _playback.Revision + 1, DateTime.UtcNow);
            return (true, null, _playback);
        }
    }
}
