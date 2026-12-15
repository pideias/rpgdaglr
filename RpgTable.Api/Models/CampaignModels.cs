namespace RpgTable.Api.Models;

public sealed record CreateCampaignRequest(
    string Name,
    string MasterName,
    string Password,
    string GameSystem = "D&D 5e",
    string? SystemDefinition = null);

public sealed record JoinCampaignRequest(string InviteCode, string PlayerName);

public sealed record MasterCampaignLoginRequest(string InviteCode, string Password);

public sealed record CreateHomeDiceAccountRequest(string Email, string DisplayName, string Password);

public sealed record HomeDiceAccountLoginRequest(string Email, string Password);

public sealed record HomeDiceAccountSessionDto(
    string Token,
    string AccountId,
    string Email,
    string DisplayName,
    string? AvatarBase64 = null,
    string? AvatarContentType = null);

public sealed record HomeDiceAccountDto(
    string AccountId,
    string Email,
    string DisplayName,
    string? AvatarBase64 = null,
    string? AvatarContentType = null);

public sealed record UpdateHomeDiceAvatarRequest(string Base64, string ContentType);

public sealed record CampaignAccessDto(
    string Token,
    string CampaignId,
    string CampaignName,
    string InviteCode,
    string ParticipantId,
    string DisplayName,
    string Role,
    int Members,
    long PlayedSeconds = 0);

public sealed record CampaignPlaytimeDto(string CampaignId, long PlayedSeconds);

public sealed record CampaignSummaryDto(
    string Id,
    string Name,
    string InviteCode,
    string ParticipantId,
    string DisplayName,
    string Role,
    int Members);

public sealed record CampaignMemberDto(string Id, string DisplayName, string Role);

public sealed record CampaignDocumentDto(
    string Id,
    string Title,
    string FileName,
    string AssignedTo,
    string AssignedToName,
    string CreatedBy,
    DateTimeOffset CreatedAt,
    long SizeBytes);

public sealed record VoiceTicketDto(string Ticket, string CampaignId, string DisplayName, string Role);

public sealed record AddamHistoryMessage(string Role, string Content);

public sealed record AddamChatRequest(string Message, IReadOnlyList<AddamHistoryMessage>? History = null);

public sealed record AddamCharacterDraftRequest(string Description);

public sealed record AddamImageRequest(string Prompt, int? Width = null, int? Height = null, int? Seed = null);

public sealed record AddamImageDto(
    string Id,
    string Prompt,
    string CreatedBy,
    string CreatedByName,
    DateTimeOffset CreatedAt,
    string ContentType,
    long SizeBytes,
    int Width,
    int Height,
    int Seed);

public sealed record CampaignIdentity(
    string CampaignId,
    string CampaignName,
    string InviteCode,
    string ParticipantId,
    string DisplayName,
    string Role,
    string? AccountId = null);
