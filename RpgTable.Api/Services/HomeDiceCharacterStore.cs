using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class HomeDiceCharacterStore
{
    private const int MaxCharactersPerAccount = 500;
    private const int MaxSheetFieldsPerCharacter = 1_000;
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private readonly object _gate = new();
    private readonly string _storagePath;
    private readonly List<HomeDiceCharacterRecord> _characters;

    public HomeDiceCharacterStore(IWebHostEnvironment environment, IConfiguration configuration)
    {
        var configuredDirectory = configuration["Accounts:StorageDirectory"];
        var directory = string.IsNullOrWhiteSpace(configuredDirectory)
            ? Path.Combine(environment.ContentRootPath, "App_Data", "accounts")
            : Path.GetFullPath(configuredDirectory);
        Directory.CreateDirectory(directory);
        _storagePath = Path.Combine(directory, "characters.json");
        _characters = ReadCharacters();
    }

    public IReadOnlyList<HomeDiceCharacterDto> GetForAccount(string accountId)
    {
        lock (_gate)
        {
            return _characters
                .Where(character => character.AccountId == accountId)
                .OrderByDescending(character => character.UpdatedAt)
                .Select(ToDto)
                .ToArray();
        }
    }

    public HomeDiceCharacterDto? Get(string accountId, string characterId)
    {
        lock (_gate)
        {
            var character = _characters.FirstOrDefault(item =>
                item.AccountId == accountId && item.Id == characterId);
            return character is null ? null : ToDto(character);
        }
    }

    public (bool Success, string? Error, HomeDiceCharacterDto? Character) Save(
        string accountId,
        SaveHomeDiceCharacterRequest request)
    {
        var clientId = Clean(request.ClientId, 100);
        var name = Clean(request.Name, 100);
        if (clientId.Length == 0) return (false, "Identificador da ficha inválido.", null);
        if (name.Length == 0) return (false, "A ficha precisa ter um nome.", null);
        if (!IsValidTokenImage(request.TokenImage))
            return (false, "A imagem do token deve ser PNG e ter no máximo 2 MB.", null);

        var fields = (request.SheetFields ?? new Dictionary<string, string>())
            .Where(field => !string.IsNullOrWhiteSpace(field.Key))
            .Take(MaxSheetFieldsPerCharacter)
            .ToDictionary(
                field => Clean(field.Key, 80),
                field => Clean(field.Value, 16_000));
        if (fields.Keys.Any(string.IsNullOrWhiteSpace))
            return (false, "A ficha contém um campo sem nome.", null);

        lock (_gate)
        {
            var existing = _characters.FirstOrDefault(character =>
                character.AccountId == accountId && character.ClientId == clientId);
            if (existing is null &&
                _characters.Count(character => character.AccountId == accountId) >= MaxCharactersPerAccount)
                return (false, "A conta atingiu o limite de personagens salvos.", null);

            var updated = new HomeDiceCharacterRecord(
                existing?.Id ?? Guid.NewGuid().ToString("N"),
                accountId,
                clientId,
                name,
                Clean(request.Player, 60),
                Clean(request.ClassName, 80),
                Math.Clamp(request.Level, 1, 100),
                Math.Clamp(request.Hp, 0, 100_000),
                Math.Clamp(request.MaxHp, 1, 100_000),
                fields,
                Clean(request.System, 80) is { Length: > 0 } system ? system : "D&D 5e",
                request.TokenImage ?? existing?.TokenImage,
                DateTimeOffset.UtcNow,
                existing?.ParentCharacterId,
                existing?.TimelineCampaignId,
                existing?.TimelineCampaignName);

            if (existing is null)
                _characters.Add(updated);
            else
                _characters[_characters.IndexOf(existing)] = updated;
            Persist();
            return (true, null, ToDto(updated));
        }
    }

    public bool Delete(string accountId, string characterId)
    {
        lock (_gate)
        {
            var index = _characters.FindIndex(character =>
                character.AccountId == accountId && character.Id == characterId);
            if (index < 0) return false;
            _characters.RemoveAt(index);
            Persist();
            return true;
        }
    }

    public (HomeDiceCharacterDto? Character, string? Error) PrepareForCampaign(
        string accountId,
        string characterId,
        string campaignId,
        string campaignName)
    {
        lock (_gate)
        {
            var source = _characters.FirstOrDefault(character =>
                character.AccountId == accountId && character.Id == characterId);
            if (source is null) return (null, "Esse personagem não está salvo na sua conta HomeDice.");

            if (source.TimelineCampaignId is null)
            {
                var linked = source with
                {
                    TimelineCampaignId = campaignId,
                    TimelineCampaignName = Clean(campaignName, 100),
                    UpdatedAt = DateTimeOffset.UtcNow,
                };
                _characters[_characters.IndexOf(source)] = linked;
                Persist();
                return (ToDto(linked), null);
            }

            if (source.TimelineCampaignId == campaignId)
                return (ToDto(source), null);

            var existingBranch = _characters.FirstOrDefault(character =>
                character.AccountId == accountId &&
                character.ParentCharacterId == source.Id &&
                character.TimelineCampaignId == campaignId);
            if (existingBranch is not null) return (ToDto(existingBranch), null);

            var branch = source with
            {
                Id = Guid.NewGuid().ToString("N"),
                ClientId = Guid.NewGuid().ToString("N"),
                ParentCharacterId = source.Id,
                TimelineCampaignId = campaignId,
                TimelineCampaignName = Clean(campaignName, 100),
                UpdatedAt = DateTimeOffset.UtcNow,
            };
            _characters.Add(branch);
            Persist();
            return (ToDto(branch), null);
        }
    }

    public void SyncFromCampaign(string? characterId, CharacterDto campaignCharacter)
    {
        if (string.IsNullOrWhiteSpace(characterId)) return;
        lock (_gate)
        {
            var index = _characters.FindIndex(character => character.Id == characterId);
            if (index < 0) return;
            var current = _characters[index];
            _characters[index] = current with
            {
                Name = Clean(campaignCharacter.Name, 100),
                Player = Clean(campaignCharacter.Player, 60),
                ClassName = Clean(campaignCharacter.ClassName, 80),
                Level = Math.Clamp(campaignCharacter.Level, 1, 100),
                Hp = Math.Clamp(campaignCharacter.Hp, 0, 100_000),
                MaxHp = Math.Clamp(campaignCharacter.MaxHp, 1, 100_000),
                SheetFields = campaignCharacter.SheetFields is null
                    ? current.SheetFields
                    : campaignCharacter.SheetFields
                        .Where(field => !string.IsNullOrWhiteSpace(field.Key))
                        .Take(MaxSheetFieldsPerCharacter)
                        .ToDictionary(
                            field => Clean(field.Key, 80),
                            field => Clean(field.Value, 16_000)),
                System = Clean(campaignCharacter.System, 80),
                TokenImage = campaignCharacter.TokenImage ?? current.TokenImage,
                UpdatedAt = DateTimeOffset.UtcNow,
            };
            Persist();
        }
    }

    private List<HomeDiceCharacterRecord> ReadCharacters()
    {
        if (!File.Exists(_storagePath)) return [];
        try
        {
            return JsonSerializer.Deserialize<List<HomeDiceCharacterRecord>>(
                File.ReadAllText(_storagePath),
                JsonOptions) ?? [];
        }
        catch (JsonException)
        {
            return [];
        }
    }

    private void Persist()
    {
        var temporary = _storagePath + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(_characters, JsonOptions));
        File.Move(temporary, _storagePath, overwrite: true);
    }

    private static HomeDiceCharacterDto ToDto(HomeDiceCharacterRecord character) =>
        new(
            character.Id,
            character.ClientId,
            character.Name,
            character.Player,
            character.ClassName,
            character.Level,
            character.Hp,
            character.MaxHp,
            character.SheetFields,
            character.System,
            character.TokenImage,
            character.UpdatedAt,
            character.ParentCharacterId,
            character.TimelineCampaignId,
            character.TimelineCampaignName);

    private static bool IsValidTokenImage(string? image)
    {
        if (string.IsNullOrWhiteSpace(image)) return true;
        if (image.Length > 2_800_000) return false;
        try
        {
            var bytes = Convert.FromBase64String(image);
            return bytes.Length <= 2 * 1024 * 1024 &&
                bytes.AsSpan().StartsWith(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 });
        }
        catch (FormatException)
        {
            return false;
        }
    }

    private static string Clean(string? value, int maxLength) =>
        string.IsNullOrWhiteSpace(value)
            ? string.Empty
            : value.Trim()[..Math.Min(value.Trim().Length, maxLength)];

    private sealed record HomeDiceCharacterRecord(
        string Id,
        string AccountId,
        string ClientId,
        string Name,
        string Player,
        string ClassName,
        int Level,
        int Hp,
        int MaxHp,
        Dictionary<string, string> SheetFields,
        string System,
        string? TokenImage,
        DateTimeOffset UpdatedAt,
        string? ParentCharacterId = null,
        string? TimelineCampaignId = null,
        string? TimelineCampaignName = null);
}
