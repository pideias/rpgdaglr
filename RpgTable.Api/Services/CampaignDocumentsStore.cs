using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class CampaignDocumentsStore(IWebHostEnvironment environment, IConfiguration configuration)
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private readonly object _gate = new();
    private readonly string _root = string.IsNullOrWhiteSpace(configuration["CampaignDocuments:StorageDirectory"])
        ? Path.Combine(environment.ContentRootPath, "App_Data", "campaign-documents")
        : Path.GetFullPath(configuration["CampaignDocuments:StorageDirectory"]!);

    public IReadOnlyList<CampaignDocumentDto> List(string campaignId, CampaignIdentity identity)
    {
        var documents = Read(campaignId);
        return identity.Role == "Mestre"
            ? documents.OrderByDescending(item => item.CreatedAt).ToArray()
            : documents.Where(item => item.AssignedTo == identity.ParticipantId || item.AssignedTo == "all")
                .OrderByDescending(item => item.CreatedAt).ToArray();
    }

    public (bool Success, string? Error, CampaignDocumentDto? Document) Add(
        string campaignId, CampaignIdentity identity, CampaignMemberDto recipient,
        string title, string fileName, long sizeBytes, Stream content)
    {
        if (!Guid.TryParseExact(campaignId, "N", out _))
            return (false, "Identificador de campanha inválido.", null);
        var cleanTitle = Clean(title, 100);
        var cleanFileName = Path.GetFileName(fileName);
        if (cleanTitle.Length == 0) cleanTitle = Path.GetFileNameWithoutExtension(cleanFileName);
        if (cleanTitle.Length == 0) return (false, "Dê um nome ao documento.", null);
        if (sizeBytes is <= 0 or > 25 * 1024 * 1024)
            return (false, "O PDF precisa ter até 25 MB.", null);

        var id = Guid.NewGuid().ToString("N");
        var document = new CampaignDocumentDto(id, cleanTitle, cleanFileName, recipient.Id,
            recipient.DisplayName, identity.DisplayName, DateTimeOffset.UtcNow, sizeBytes);
        var directory = CampaignDirectory(campaignId);
        Directory.CreateDirectory(directory);
        var path = FilePath(campaignId, id);
        try
        {
            using (var output = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None,
                       81920, useAsync: true))
                content.CopyTo(output);

            lock (_gate)
            {
                var documents = Read(campaignId).ToList();
                documents.Add(document);
                Persist(campaignId, documents);
            }
            return (true, null, document);
        }
        catch
        {
            if (File.Exists(path)) File.Delete(path);
            throw;
        }
    }

    public string? GetFilePath(string campaignId, string documentId)
    {
        if (!Guid.TryParseExact(campaignId, "N", out _) || !Guid.TryParseExact(documentId, "N", out _))
            return null;
        lock (_gate)
        {
            var exists = Read(campaignId).Any(item => item.Id == documentId);
            var path = FilePath(campaignId, documentId);
            return exists && File.Exists(path) ? path : null;
        }
    }

    public CampaignDocumentDto? Find(string campaignId, string documentId)
    {
        lock (_gate) return Read(campaignId).FirstOrDefault(item => item.Id == documentId);
    }

    public bool Delete(string campaignId, string documentId)
    {
        lock (_gate)
        {
            var documents = Read(campaignId).ToList();
            var removed = documents.RemoveAll(item => item.Id == documentId) > 0;
            if (!removed) return false;
            var path = FilePath(campaignId, documentId);
            if (File.Exists(path)) File.Delete(path);
            Persist(campaignId, documents);
            return true;
        }
    }

    private IReadOnlyList<CampaignDocumentDto> Read(string campaignId)
    {
        var path = MetadataPath(campaignId);
        if (!File.Exists(path)) return [];
        try { return JsonSerializer.Deserialize<List<CampaignDocumentDto>>(File.ReadAllText(path), JsonOptions) ?? []; }
        catch (JsonException) { return []; }
    }

    private void Persist(string campaignId, IReadOnlyList<CampaignDocumentDto> documents)
    {
        var path = MetadataPath(campaignId);
        var temporary = path + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(documents, JsonOptions));
        File.Move(temporary, path, overwrite: true);
    }

    private string CampaignDirectory(string campaignId) => Path.Combine(_root, campaignId);
    private string MetadataPath(string campaignId) => Path.Combine(CampaignDirectory(campaignId), "documents.json");
    private string FilePath(string campaignId, string documentId) => Path.Combine(CampaignDirectory(campaignId), $"{documentId}.pdf");
    private static string Clean(string? value, int maxLength) =>
        string.IsNullOrWhiteSpace(value) ? string.Empty : value.Trim()[..Math.Min(value.Trim().Length, maxLength)];
}
