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
            var position = Math.Max(0, _playback.PositionMs + elapsed);
            if (_playback.Loop && _playback.DurationMs > 0) position %= _playback.DurationMs;
            return _playback with { PositionMs = position };
        }
    }

    public (bool Success, string? Error, MusicPlaybackDto? State) Execute(MusicCommandRequest request)
    {
        lock (_gate)
        {
            var action = request.Action.Trim().ToLowerInvariant();
            if (action is not ("play" or "pause" or "resume" or "stop" or "seek" or "loop"))
                return (false, "Comando de música inválido.", null);

            var current = GetPlayback();
            var trackId = string.IsNullOrWhiteSpace(request.TrackId) ? current.TrackId : request.TrackId;
            if ((action is "play" or "seek") && (trackId is null || !_tracks.Any(track => track.Id == trackId)))
                return (false, "Escolha uma música válida antes de tocar.", null);

            var position = action == "loop"
                ? current.PositionMs
                : Math.Clamp(request.PositionMs, 0, 86_400_000);
            if (action == "play") position = 0;
            if (action == "stop") position = 0;
            var status = action is "seek" or "loop" ? current.Status : action switch
            {
                "play" or "resume" => "playing",
                "pause" => "paused",
                _ => "stopped",
            };
            var loop = action == "loop" ? request.Loop ?? current.Loop : current.Loop;
            var durationMs = request.DurationMs > 0
                ? Math.Clamp(request.DurationMs, 0, 86_400_000)
                : action == "play" && trackId != current.TrackId
                    ? 0
                    : current.DurationMs;
            _playback = new MusicPlaybackDto(
                trackId,
                status,
                position,
                current.Revision + 1,
                DateTime.UtcNow,
                loop,
                durationMs);
            return (true, null, _playback);
        }
    }
}
