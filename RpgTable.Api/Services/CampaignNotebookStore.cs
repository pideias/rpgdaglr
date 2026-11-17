using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class CampaignNotebookStore(IWebHostEnvironment environment, IConfiguration configuration)
{
    private const int MaxContentLength = 1_500_000;
    private const int MaxCommentsPerDocument = 500;
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly HashSet<string> Themes = new(StringComparer.OrdinalIgnoreCase)
    {
        "parchment", "journal", "archive", "cyberpunk",
    };
    private readonly object _gate = new();
    private readonly string _root = string.IsNullOrWhiteSpace(configuration["CampaignNotebook:StorageDirectory"])
        ? Path.Combine(environment.ContentRootPath, "App_Data", "campaign-notebook")
        : Path.GetFullPath(configuration["CampaignNotebook:StorageDirectory"]!);

    public IReadOnlyList<CampaignNotebookDocumentDto> List(
        string campaignId,
        CampaignIdentity identity,
        string folder)
    {
        lock (_gate)
        {
            return Read(campaignId)
                .Where(document => CanView(document, identity))
                .Where(document => folder.ToLowerInvariant() switch
                {
                    "mine" => document.OwnerId == identity.ParticipantId,
                    "received" => document.OwnerId != identity.ParticipantId && IsSharedWith(document, identity.ParticipantId),
                    "drafts" => identity.Role == "Mestre" && document.OwnerId == identity.ParticipantId && document.SharedWith.Count == 0,
                    _ => true,
                })
                .OrderByDescending(document => document.UpdatedAt)
                .Select(document => ToDto(document, identity))
                .ToArray();
        }
    }

    public (bool Success, string? Error, CampaignNotebookDocumentDto? Document) Create(
        string campaignId,
        CampaignIdentity identity,
        CreateCampaignNotebookDocumentRequest request)
    {
        var title = Clean(request.Title, 120);
        var content = CleanContent(request.Content);
        if (title.Length == 0) return (false, "Dê um título ao documento.", null);
        if (content is null) return (false, "O documento excede o limite de conteúdo.", null);
        if (!Guid.TryParseExact(campaignId, "N", out _)) return (false, "Campanha inválida.", null);

        var now = DateTimeOffset.UtcNow;
        var document = new NotebookRecord
        {
            Id = Guid.NewGuid().ToString("N"),
            Title = title,
            Content = content,
            ThemeTemplate = CleanTheme(request.ThemeTemplate),
            OwnerId = identity.ParticipantId,
            OwnerName = identity.DisplayName,
            SharedWith = [],
            IsReadOnly = false,
            Tags = CleanTags(request.Tags),
            Comments = [],
            CreatedAt = now,
            UpdatedAt = now,
        };

        lock (_gate)
        {
            var documents = Read(campaignId).ToList();
            documents.Add(document);
            Persist(campaignId, documents);
            return (true, null, ToDto(document, identity));
        }
    }

    public CampaignNotebookDocumentDto? Get(string campaignId, string documentId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var document = Read(campaignId).FirstOrDefault(item => item.Id == documentId);
            return document is not null && CanView(document, identity) ? ToDto(document, identity) : null;
        }
    }

    public (bool Success, string? Error, CampaignNotebookDocumentDto? Document) Update(
        string campaignId,
        string documentId,
        CampaignIdentity identity,
        UpdateCampaignNotebookDocumentRequest request)
    {
        var title = Clean(request.Title, 120);
        var content = CleanContent(request.Content);
        if (title.Length == 0) return (false, "Dê um título ao documento.", null);
        if (content is null) return (false, "O documento excede o limite de conteúdo.", null);

        lock (_gate)
        {
            var documents = Read(campaignId).ToList();
            var index = documents.FindIndex(item => item.Id == documentId);
            if (index < 0) return (false, "Documento não encontrado.", null);
            var current = documents[index];
            if (!CanEdit(current, identity)) return (false, "Este documento está em modo somente leitura.", null);

            var updated = current with
            {
                Title = title,
                Content = content,
                ThemeTemplate = CleanTheme(request.ThemeTemplate),
                Tags = CleanTags(request.Tags),
                UpdatedAt = DateTimeOffset.UtcNow,
            };
            documents[index] = updated;
            Persist(campaignId, documents);
            return (true, null, ToDto(updated, identity));
        }
    }

    public (bool Success, string? Error, CampaignNotebookDocumentDto? Document) Deliver(
        string campaignId,
        string documentId,
        CampaignIdentity master,
        IReadOnlyList<string> recipients,
        bool isReadOnly,
        IReadOnlyList<CampaignMemberDto> members)
    {
        if (master.Role != "Mestre") return (false, "Somente o mestre pode entregar documentos.", null);
        var cleanRecipients = recipients
            .Where(value => !string.IsNullOrWhiteSpace(value))
            .Select(value => value.Trim())
            .Distinct(StringComparer.Ordinal)
            .ToArray();
        if (cleanRecipients.Length == 0) return (false, "Selecione pelo menos um destinatário.", null);
        if (cleanRecipients.Contains("all", StringComparer.Ordinal) && cleanRecipients.Length != 1)
            return (false, "Use “all” sozinho para selecionar toda a mesa.", null);
        if (!cleanRecipients.Contains("all", StringComparer.Ordinal) &&
            cleanRecipients.Any(id => !members.Any(member => member.Id == id && member.Role == "Jogador")))
            return (false, "Um dos destinatários não pertence à campanha.", null);

        lock (_gate)
        {
            var documents = Read(campaignId).ToList();
            var index = documents.FindIndex(item => item.Id == documentId);
            if (index < 0) return (false, "Documento não encontrado.", null);
            var current = documents[index];
            if (current.OwnerId != master.ParticipantId)
                return (false, "Você só pode entregar documentos criados por você.", null);
            var updated = current with
            {
                SharedWith = cleanRecipients,
                IsReadOnly = isReadOnly,
                UpdatedAt = DateTimeOffset.UtcNow,
            };
            documents[index] = updated;
            Persist(campaignId, documents);
            return (true, null, ToDto(updated, master));
        }
    }

    public (bool Success, string? Error, CampaignNotebookCommentDto? Comment) AddComment(
        string campaignId,
        string documentId,
        CampaignIdentity identity,
        AddCampaignNotebookCommentRequest request)
    {
        var text = Clean(request.Content, 4000);
        if (text.Length == 0) return (false, "Escreva um comentário antes de salvar.", null);

        lock (_gate)
        {
            var documents = Read(campaignId).ToList();
            var index = documents.FindIndex(item => item.Id == documentId);
            if (index < 0 || !CanView(documents[index], identity))
                return (false, "Documento não encontrado.", null);
            var current = documents[index];
            if (current.Comments.Count >= MaxCommentsPerDocument)
                return (false, "Este documento atingiu o limite de comentários.", null);
            var comment = new CampaignNotebookCommentDto(
                Guid.NewGuid().ToString("N"), identity.ParticipantId, identity.DisplayName,
                text, DateTimeOffset.UtcNow,
                current.IsReadOnly && current.OwnerId != identity.ParticipantId || request.IsPrivate);
            var updated = current with
            {
                Comments = current.Comments.Append(comment).ToList(),
                UpdatedAt = DateTimeOffset.UtcNow,
            };
            documents[index] = updated;
            Persist(campaignId, documents);
            return (true, null, comment);
        }
    }

    public bool Delete(string campaignId, string documentId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var documents = Read(campaignId).ToList();
            var index = documents.FindIndex(item => item.Id == documentId);
            if (index < 0) return false;
            var current = documents[index];
            if (identity.Role != "Mestre" && current.OwnerId != identity.ParticipantId) return false;
            documents.RemoveAt(index);
            Persist(campaignId, documents);
            return true;
        }
    }

    private static bool CanView(NotebookRecord document, CampaignIdentity identity) =>
        identity.Role == "Mestre" || document.OwnerId == identity.ParticipantId || IsSharedWith(document, identity.ParticipantId);

    private static bool CanEdit(NotebookRecord document, CampaignIdentity identity) =>
        identity.Role == "Mestre" || document.OwnerId == identity.ParticipantId ||
        (!document.IsReadOnly && IsSharedWith(document, identity.ParticipantId));

    private static bool IsSharedWith(NotebookRecord document, string participantId) =>
        document.SharedWith.Contains("all", StringComparer.Ordinal) ||
        document.SharedWith.Contains(participantId, StringComparer.Ordinal);

    private static CampaignNotebookDocumentDto ToDto(NotebookRecord document, CampaignIdentity identity)
    {
        var comments = document.Comments.Where(comment =>
            !comment.IsPrivate || comment.AuthorId == identity.ParticipantId).ToArray();
        return new CampaignNotebookDocumentDto(
            document.Id, document.Title, document.Content, document.ThemeTemplate,
            document.OwnerId, document.OwnerName, document.SharedWith, document.IsReadOnly,
            document.Tags, comments, document.CreatedAt, document.UpdatedAt);
    }

    private IReadOnlyList<NotebookRecord> Read(string campaignId)
    {
        var path = MetadataPath(campaignId);
        if (!File.Exists(path)) return [];
        try { return JsonSerializer.Deserialize<List<NotebookRecord>>(File.ReadAllText(path), JsonOptions) ?? []; }
        catch (JsonException) { return []; }
    }

    private void Persist(string campaignId, IReadOnlyList<NotebookRecord> documents)
    {
        var directory = CampaignDirectory(campaignId);
        Directory.CreateDirectory(directory);
        var path = MetadataPath(campaignId);
        var temporary = path + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(documents, JsonOptions));
        File.Move(temporary, path, overwrite: true);
    }

    private string CampaignDirectory(string campaignId) => Path.Combine(_root, campaignId);
    private string MetadataPath(string campaignId) => Path.Combine(CampaignDirectory(campaignId), "notes.json");
    private static string Clean(string? value, int max) => string.IsNullOrWhiteSpace(value)
        ? string.Empty
        : value.Trim()[..Math.Min(value.Trim().Length, max)];
    private static string? CleanContent(string? value) => value is { Length: <= MaxContentLength } ? value : null;
    private static string CleanTheme(string? value) => Themes.Contains(value ?? "") ? value!.ToLowerInvariant() : "journal";
    private static IReadOnlyList<string> CleanTags(IReadOnlyList<string>? tags) => (tags ?? [])
        .Where(tag => !string.IsNullOrWhiteSpace(tag))
        .Select(tag => Clean(tag.TrimStart('#'), 32))
        .Where(tag => tag.Length > 0)
        .Distinct(StringComparer.OrdinalIgnoreCase)
        .Take(20)
        .ToArray();

    private sealed record NotebookRecord
    {
        public required string Id { get; init; }
        public required string Title { get; init; }
        public required string Content { get; init; }
        public required string ThemeTemplate { get; init; }
        public required string OwnerId { get; init; }
        public required string OwnerName { get; init; }
        public required IReadOnlyList<string> SharedWith { get; init; }
        public required bool IsReadOnly { get; init; }
        public required IReadOnlyList<string> Tags { get; init; }
        public required IReadOnlyList<CampaignNotebookCommentDto> Comments { get; init; }
        public required DateTimeOffset CreatedAt { get; init; }
        public required DateTimeOffset UpdatedAt { get; init; }
    }
}
