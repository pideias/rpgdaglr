namespace RpgTable.Api.Models;

public sealed record CampaignNotebookCommentDto(
    string Id,
    string AuthorId,
    string AuthorName,
    string Content,
    DateTimeOffset CreatedAt,
    bool IsPrivate);

public sealed record CampaignNotebookDocumentDto(
    string Id,
    string Title,
    string Content,
    string ThemeTemplate,
    string OwnerId,
    string OwnerName,
    IReadOnlyList<string> SharedWith,
    bool IsReadOnly,
    IReadOnlyList<string> Tags,
    IReadOnlyList<CampaignNotebookCommentDto> Comments,
    DateTimeOffset CreatedAt,
    DateTimeOffset UpdatedAt);

public sealed record CreateCampaignNotebookDocumentRequest(
    string Title,
    string Content = "",
    string ThemeTemplate = "journal",
    IReadOnlyList<string>? Tags = null);

public sealed record UpdateCampaignNotebookDocumentRequest(
    string Title,
    string Content,
    string ThemeTemplate,
    IReadOnlyList<string>? Tags = null);

public sealed record DeliverCampaignNotebookDocumentRequest(
    IReadOnlyList<string> Recipients,
    bool IsReadOnly = true);

public sealed record AddCampaignNotebookCommentRequest(
    string Content,
    bool IsPrivate = true);

public sealed record CampaignNotebookNotificationDto(
    string Type,
    string DocumentId,
    string Title,
    string ThemeTemplate,
    string CreatedBy,
    bool IsReadOnly);
