using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class CampaignMusicStore(IWebHostEnvironment environment, IConfiguration configuration)
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private readonly object _gate = new();
    private readonly string _root = string.IsNullOrWhiteSpace(configuration["CampaignMusic:StorageDirectory"])
        ? Path.Combine(environment.ContentRootPath, "App_Data", "campaign-music")
        : Path.GetFullPath(configuration["CampaignMusic:StorageDirectory"]!);
    private readonly Dictionary<string, MusicPlaybackDto> _playback = new();

    public IReadOnlyList<MusicTrackDto> GetTracks(string campaignId)
    {
        lock (_gate) return ReadTracks(campaignId).OrderByDescending(item => item.AddedAt).ToArray();
    }

    public async Task<MusicTrackDto> AddTrackAsync(
        string campaignId, string name, long size, Stream content, CancellationToken cancellationToken)
    {
        EnsureCampaignId(campaignId);
        var directory = CampaignDirectory(campaignId);
        Directory.CreateDirectory(directory);
        var id = Guid.NewGuid().ToString("N");
        var track = new MusicTrackDto(id, name, $"{id}.mp3", size, DateTime.UtcNow);
        var path = Path.Combine(directory, track.FileName);
        await using (var output = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None, 81920, useAsync: true))
            await content.CopyToAsync(output, cancellationToken);
        lock (_gate)
        {
            var tracks = ReadTracks(campaignId).ToList();
            tracks.Add(track);
            Persist(TracksPath(campaignId), tracks);
        }
        return track;
    }

    public string? GetFilePath(string campaignId, string id)
    {
        if (!Guid.TryParseExact(campaignId, "N", out _) || !Guid.TryParseExact(id, "N", out _)) return null;
        lock (_gate)
        {
            var track = ReadTracks(campaignId).FirstOrDefault(item => item.Id == id);
            if (track is null) return null;
            var path = Path.Combine(CampaignDirectory(campaignId), track.FileName);
            return File.Exists(path) ? path : null;
        }
    }

    public MusicPlaybackDto GetPlayback(string campaignId)
    {
        lock (_gate)
        {
            var state = _playback.TryGetValue(campaignId, out var inMemory)
                ? inMemory
                : Read<MusicPlaybackDto>(PlaybackPath(campaignId)) ?? new MusicPlaybackDto(null, "stopped", 0, 0, DateTime.UtcNow);
            if (state.Status != "playing") return state;
            var elapsed = (long)(DateTime.UtcNow - state.UpdatedAt).TotalMilliseconds;
            var position = Math.Max(0, state.PositionMs + elapsed);
            if (state.Loop && state.DurationMs > 0) position %= state.DurationMs;
            return state with { PositionMs = position };
        }
    }

    public (bool Success, string? Error, MusicPlaybackDto? State) Execute(string campaignId, MusicCommandRequest request)
    {
        lock (_gate)
        {
            var tracks = ReadTracks(campaignId);
            var current = GetPlayback(campaignId);
            var action = request.Action.Trim().ToLowerInvariant();
            if (action is not ("play" or "pause" or "resume" or "stop" or "seek" or "loop"))
                return (false, "Comando de música inválido.", null);
            var trackId = string.IsNullOrWhiteSpace(request.TrackId) ? current.TrackId : request.TrackId;
            if ((action is "play" or "seek") && (trackId is null || !tracks.Any(track => track.Id == trackId)))
                return (false, "Escolha uma música válida antes de tocar.", null);
            var position = action == "loop"
                ? current.PositionMs
                : Math.Clamp(request.PositionMs, 0, 86_400_000);
            if (action is "play" or "stop") position = 0;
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
            var state = new MusicPlaybackDto(
                trackId,
                status,
                position,
                current.Revision + 1,
                DateTime.UtcNow,
                loop,
                durationMs);
            _playback[campaignId] = state;
            Persist(PlaybackPath(campaignId), state);
            return (true, null, state);
        }
    }

    private List<MusicTrackDto> ReadTracks(string campaignId) =>
        Read<List<MusicTrackDto>>(TracksPath(campaignId)) ?? [];

    private string CampaignDirectory(string campaignId)
    {
        EnsureCampaignId(campaignId);
        return Path.Combine(_root, campaignId);
    }

    private string TracksPath(string campaignId) => Path.Combine(CampaignDirectory(campaignId), "library.json");
    private string PlaybackPath(string campaignId) => Path.Combine(CampaignDirectory(campaignId), "playback.json");

    private static void EnsureCampaignId(string campaignId)
    {
        if (!Guid.TryParseExact(campaignId, "N", out _)) throw new ArgumentException("Identificador de campanha inválido.");
    }

    private static T? Read<T>(string path) where T : class =>
        File.Exists(path) ? JsonSerializer.Deserialize<T>(File.ReadAllText(path), JsonOptions) : null;

    private static void Persist<T>(string path, T value)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        var temporary = path + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(value, JsonOptions));
        File.Move(temporary, path, overwrite: true);
    }
}
