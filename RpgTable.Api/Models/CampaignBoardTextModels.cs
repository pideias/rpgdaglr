namespace RpgTable.Api.Models;

public sealed record CampaignBoardTextDto(
    string Id,
    string AuthorId,
    string AuthorName,
    string AuthorRole,
    string Content,
    double X,
    double Y,
    string Color,
    double Width,
    bool IsHidden,
    double FontSize = 16,
    string FontFamily = "Arial",
    string BackgroundColor = "transparent");

public sealed record CreateCampaignBoardTextRequest(double X, double Y);

public sealed record UpdateCampaignBoardTextRequest(
    string? Content = null,
    double? X = null,
    double? Y = null,
    string? Color = null,
    double? Width = null,
    bool? IsHidden = null,
    double? FontSize = null,
    string? FontFamily = null,
    string? BackgroundColor = null);
