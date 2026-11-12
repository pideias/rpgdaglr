namespace RpgTable.Api.Models;

public sealed record MusicTrackDto(string Id, string Name, string FileName, long SizeBytes, DateTime AddedAt);

public sealed record MusicPlaybackDto(string? TrackId, string Status, long PositionMs, long Revision, DateTime UpdatedAt);

public sealed record MusicCommandRequest(string Action, string Role, string? TrackId, long PositionMs);
