using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class AddamImagesStore(IWebHostEnvironment environment, IConfiguration configuration)
{
    public const long MaxImageBytes = 8 * 1024 * 1024;

    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private readonly object _gate = new();
    private readonly string _root = string.IsNullOrWhiteSpace(configuration["Addam:ImageStorageDirectory"])
        ? Path.Combine(environment.ContentRootPath, "App_Data", "addam-images")
        : Path.GetFullPath(configuration["Addam:ImageStorageDirectory"]!);

    public IReadOnlyList<AddamImageDto> List(string campaignId)
    {
        lock (_gate) return Read(campaignId).OrderByDescending(item => item.CreatedAt).ToArray();
    }

    public AddamImageDto? Find(string campaignId, string imageId)
    {
        if (!IsId(imageId)) return null;
        lock (_gate) return Read(campaignId).FirstOrDefault(item => item.Id == imageId);
    }

    public AddamImageDto Add(
        string campaignId, CampaignIdentity identity, string prompt,
        int width, int height, int seed, string contentType, byte[] bytes)
    {
        if (!IsId(campaignId)) throw new ArgumentException("Identificador de campanha inválido.", nameof(campaignId));
        if (bytes.Length == 0 || bytes.LongLength > MaxImageBytes)
            throw new ArgumentException("A imagem gerada está vazia ou é grande demais.", nameof(bytes));

        var id = Guid.NewGuid().ToString("N");
        var image = new AddamImageDto(id, prompt, identity.ParticipantId, identity.DisplayName,
            DateTimeOffset.UtcNow, contentType, bytes.LongLength, width, height, seed);
        var directory = CampaignDirectory(campaignId);
        Directory.CreateDirectory(directory);
        File.WriteAllBytes(FilePath(campaignId, id, contentType), bytes);

        lock (_gate)
        {
            var images = Read(campaignId).ToList();
            images.Add(image);
            Persist(campaignId, images);
        }
        return image;
    }

    public string? GetFilePath(string campaignId, string imageId)
    {
        if (!IsId(campaignId) || !IsId(imageId)) return null;
        lock (_gate)
        {
            var image = Read(campaignId).FirstOrDefault(item => item.Id == imageId);
            if (image is null) return null;
            var path = FilePath(campaignId, imageId, image.ContentType);
            return File.Exists(path) ? path : null;
        }
    }

    public bool Delete(string campaignId, string imageId)
    {
        if (!IsId(campaignId) || !IsId(imageId)) return false;
        lock (_gate)
        {
            var images = Read(campaignId).ToList();
            var image = images.FirstOrDefault(item => item.Id == imageId);
            if (image is null) return false;
            images.Remove(image);
            var path = FilePath(campaignId, imageId, image.ContentType);
            if (File.Exists(path)) File.Delete(path);
            Persist(campaignId, images);
            return true;
        }
    }

    private IReadOnlyList<AddamImageDto> Read(string campaignId)
    {
        var path = MetadataPath(campaignId);
        if (!File.Exists(path)) return [];
        try { return JsonSerializer.Deserialize<List<AddamImageDto>>(File.ReadAllText(path), JsonOptions) ?? []; }
        catch (JsonException) { return []; }
    }

    private void Persist(string campaignId, IReadOnlyList<AddamImageDto> images)
    {
        var path = MetadataPath(campaignId);
        var temporary = path + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(images, JsonOptions));
        File.Move(temporary, path, overwrite: true);
    }

    private static string ExtensionFor(string contentType) => contentType switch
    {
        "image/jpeg" => ".jpg",
        "image/webp" => ".webp",
        _ => ".png",
    };

    private string CampaignDirectory(string campaignId) => Path.Combine(_root, campaignId);
    private string MetadataPath(string campaignId) => Path.Combine(CampaignDirectory(campaignId), "images.json");
    private string FilePath(string campaignId, string imageId, string contentType) =>
        Path.Combine(CampaignDirectory(campaignId), imageId + ExtensionFor(contentType));

    private static bool IsId(string value) => Guid.TryParseExact(value, "N", out _);
}
