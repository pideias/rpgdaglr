namespace RpgTable.Api.Models;

public sealed record MapImageDto(string Id, string Name, string Extension, long SizeBytes, DateTime UploadedAt);
