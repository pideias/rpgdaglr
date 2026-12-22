using System.Globalization;
using System.Text.Json;
using System.Text.RegularExpressions;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class CrisAgentImportService(HttpClient client)
{
    private const int MaxSheetFields = 1_000;
    private const string SiteHost = "crisordemparanormal.com";
    private const string ProjectId = "cris-ordem-paranormal";
    private static readonly Regex AgentPath = new(@"^/agente/(?<id>[A-Za-z0-9_-]{8,80})/?$", RegexOptions.IgnoreCase | RegexOptions.Compiled);
    private static readonly Regex BundlePath = new(@"<script[^>]+src=""(?<src>/assets/index-[A-Za-z0-9_-]+\.js)""", RegexOptions.IgnoreCase | RegexOptions.Compiled);
    private static readonly Regex FirebaseKey = new(@"AIza[A-Za-z0-9_-]{30,}", RegexOptions.Compiled);
    private static readonly Regex NumberPattern = new(@"-?\d+", RegexOptions.Compiled);

    public async Task<CharacterImportRequest> PreviewAsync(string link, CancellationToken cancellationToken)
    {
        if (!Uri.TryCreate(link, UriKind.Absolute, out var pageUri) ||
            pageUri.Scheme != Uri.UriSchemeHttps ||
            !pageUri.IsDefaultPort ||
            !(pageUri.Host.Equals(SiteHost, StringComparison.OrdinalIgnoreCase) ||
              pageUri.Host.Equals($"www.{SiteHost}", StringComparison.OrdinalIgnoreCase)))
            throw new ArgumentException("Este link não tem importação direta. Exporte a ficha em JSON/CSV para importá-la.");

        var match = AgentPath.Match(pageUri.AbsolutePath);
        if (!match.Success) throw new ArgumentException("Esse link não parece ser uma ficha pública compatível. Tente importar um arquivo JSON/CSV.");
        var agentId = match.Groups["id"].Value;

        var pageHtml = await GetTextAsync(pageUri, 2_000_000, cancellationToken);
        var bundleMatch = BundlePath.Match(pageHtml);
        if (!bundleMatch.Success) throw new InvalidOperationException("Não consegui localizar os dados públicos do C.R.I.S.");

        var bundleUri = new Uri(pageUri.GetLeftPart(UriPartial.Authority) + bundleMatch.Groups["src"].Value);
        var bundle = await GetTextAsync(bundleUri, 12_000_000, cancellationToken);
        var apiKeyMatch = FirebaseKey.Match(bundle);
        if (!apiKeyMatch.Success) throw new InvalidOperationException("O site mudou o formato de seus dados; importação indisponível por enquanto.");

        var firestoreUri = new Uri(
            $"https://firestore.googleapis.com/v1/projects/{ProjectId}/databases/(default)/documents/characters/{agentId}?key={Uri.EscapeDataString(apiKeyMatch.Value)}");
        var documentText = await GetTextAsync(firestoreUri, 4_000_000, cancellationToken);
        using var document = JsonDocument.Parse(documentText);
        if (!document.RootElement.TryGetProperty("fields", out var firestoreFields))
            throw new InvalidOperationException("A ficha não contém dados públicos para importar.");

        var fields = firestoreFields.EnumerateObject()
            .ToDictionary(property => property.Name, property => DecodeFirestoreValue(property.Value));
        var name = ReadString(fields, "name");
        if (string.IsNullOrWhiteSpace(name)) throw new InvalidOperationException("Não encontrei o nome do personagem nessa ficha.");

        var extraFields = new Dictionary<string, string>
        {
            ["cris.source"] = "C.R.I.S.",
            ["cris.agentId"] = agentId,
            ["cris.url"] = pageUri.AbsoluteUri,
        };
        foreach (var (key, value) in fields)
        {
            if (value is null) continue;
            if (value is Dictionary<string, object?> nested)
                Flatten(nested, key, extraFields);
            else if (value is List<object?> items)
                FlattenArray(items, key, extraFields);
            else
                extraFields[key] = ToText(value);
            if (extraFields.Count >= MaxSheetFields) break;
        }
        var tokenImage = await ReadAgentImageAsync(fields, cancellationToken);
        return new CharacterImportRequest(
            name,
            ReadString(fields, "player"),
            FirstNonEmpty(ReadString(fields, "className"), ReadString(fields, "statsClass")),
            ReadNumber(fields, "nex", "nexString", fallback: 1),
            ReadNumber(fields, "currentPv", fallback: 10),
            ReadNumber(fields, "maxPv", fallback: 10),
            extraFields,
            "Ordem Paranormal",
            "character",
            TokenImage: tokenImage);
    }

    private async Task<string?> ReadAgentImageAsync(
        Dictionary<string, object?> fields,
        CancellationToken cancellationToken)
    {
        var imageKeys = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
        {
            "image", "imageUrl", "avatar", "avatarUrl", "photo", "photoUrl",
            "picture", "pictureUrl", "portrait", "portraitUrl", "characterImage",
        };
        var imageUrl = fields
            .Where(entry => imageKeys.Contains(entry.Key))
            .Select(entry => entry.Value as string)
            .FirstOrDefault(value => !string.IsNullOrWhiteSpace(value));
        if (!Uri.TryCreate(imageUrl, UriKind.Absolute, out var uri) ||
            uri.Scheme != Uri.UriSchemeHttps ||
            !IsCrisImageHost(uri.Host))
            return null;

        using var response = await client.GetAsync(
            uri,
            HttpCompletionOption.ResponseHeadersRead,
            cancellationToken);
        if (!response.IsSuccessStatusCode) return null;
        if (response.Content.Headers.ContentType?.MediaType?.StartsWith(
                "image/",
                StringComparison.OrdinalIgnoreCase) != true)
            return null;
        if (response.Content.Headers.ContentLength is > 12 * 1024 * 1024) return null;

        await using var stream = await response.Content.ReadAsStreamAsync(cancellationToken);
        using var image = new MemoryStream();
        var buffer = new byte[81920];
        while (true)
        {
            var read = await stream.ReadAsync(buffer, cancellationToken);
            if (read == 0) break;
            if (image.Length + read > 12 * 1024 * 1024) return null;
            await image.WriteAsync(buffer.AsMemory(0, read), cancellationToken);
        }

        return image.Length == 0 ? null : Convert.ToBase64String(image.ToArray());
    }

    private static bool IsCrisImageHost(string host)
    {
        host = host.TrimEnd('.').ToLowerInvariant();
        return host == SiteHost ||
               host.EndsWith($".{SiteHost}", StringComparison.Ordinal) ||
               host == "firebasestorage.googleapis.com" ||
               host == "storage.googleapis.com";
    }

    private async Task<string> GetTextAsync(Uri uri, long maxBytes, CancellationToken cancellationToken)
    {
        using var response = await client.GetAsync(uri, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
        if (!response.IsSuccessStatusCode)
        {
            if (response.StatusCode == System.Net.HttpStatusCode.NotFound)
                throw new InvalidOperationException("Não encontrei essa ficha. Confira se o link está correto e público.");
            if (response.StatusCode == System.Net.HttpStatusCode.Forbidden || response.StatusCode == System.Net.HttpStatusCode.Unauthorized)
                throw new InvalidOperationException("O site não liberou a leitura pública dessa ficha.");
            throw new InvalidOperationException("O site da ficha está indisponível. Tente novamente mais tarde.");
        }
        var contentLength = response.Content.Headers.ContentLength;
        if (contentLength.HasValue && contentLength.Value > maxBytes)
            throw new InvalidOperationException("A resposta do site excedeu o tamanho permitido.");

        return await response.Content.ReadAsStringAsync(cancellationToken);
    }

    private static object? DecodeFirestoreValue(JsonElement value)
    {
        if (value.ValueKind != JsonValueKind.Object) return null;
        if (value.TryGetProperty("stringValue", out var text)) return text.GetString();
        if (value.TryGetProperty("integerValue", out var integer) && long.TryParse(integer.GetString(), out var integerValue)) return integerValue;
        if (value.TryGetProperty("doubleValue", out var number)) return number.GetDouble();
        if (value.TryGetProperty("booleanValue", out var boolean)) return boolean.GetBoolean();
        if (value.TryGetProperty("timestampValue", out var timestamp)) return timestamp.GetString();
        if (value.TryGetProperty("referenceValue", out var reference)) return reference.GetString();
        if (value.TryGetProperty("bytesValue", out var bytes)) return bytes.GetString();
        if (value.TryGetProperty("mapValue", out var map) && map.TryGetProperty("fields", out var mapFields))
            return mapFields.EnumerateObject().ToDictionary(property => property.Name, property => DecodeFirestoreValue(property.Value));
        if (value.TryGetProperty("arrayValue", out var array) && array.TryGetProperty("values", out var values))
            return values.EnumerateArray().Select(DecodeFirestoreValue).ToList();
        if (value.TryGetProperty("nullValue", out _)) return null;
        return null;
    }

    private static void Flatten(Dictionary<string, object?> fields, string prefix, Dictionary<string, string> output)
    {
        foreach (var (key, value) in fields)
        {
            var path = $"{prefix}.{key}";
            if (value is Dictionary<string, object?> nested)
                Flatten(nested, path, output);
            else if (value is List<object?> items)
                FlattenArray(items, path, output);
            else if (value is not null)
                output[path] = ToText(value);
            if (output.Count >= MaxSheetFields) return;
        }
    }

    private static void FlattenArray(List<object?> items, string prefix, Dictionary<string, string> output)
    {
        if (items.Count == 0)
        {
            output[prefix] = "[]";
            return;
        }

        for (var index = 0; index < items.Count && output.Count < MaxSheetFields; index++)
        {
            var path = $"{prefix}[{index}]";
            if (items[index] is Dictionary<string, object?> nested)
                Flatten(nested, path, output);
            else if (items[index] is List<object?> nestedItems)
                FlattenArray(nestedItems, path, output);
            else if (items[index] is not null)
                output[path] = ToText(items[index]);
        }
    }

    private static string ReadString(Dictionary<string, object?> fields, string key) =>
        fields.TryGetValue(key, out var value) ? ToText(value) : string.Empty;

    private static int ReadNumber(Dictionary<string, object?> fields, string key, int fallback) =>
        fields.TryGetValue(key, out var value) ? ParseNumber(value, fallback) : fallback;

    private static int ReadNumber(Dictionary<string, object?> fields, string firstKey, string secondKey, int fallback)
    {
        var first = ReadNumber(fields, firstKey, 0);
        return first != 0 ? first : ReadNumber(fields, secondKey, fallback);
    }

    private static int ParseNumber(object? value, int fallback)
    {
        var match = NumberPattern.Match(ToText(value));
        return match.Success && int.TryParse(match.Value, NumberStyles.Integer, CultureInfo.InvariantCulture, out var parsed)
            ? parsed
            : fallback;
    }

    private static string FirstNonEmpty(params string[] values) =>
        values.FirstOrDefault(value => !string.IsNullOrWhiteSpace(value)) ?? string.Empty;

    private static string ToText(object? value) => value switch
    {
        null => string.Empty,
        string text => text,
        IFormattable formattable => formattable.ToString(null, CultureInfo.InvariantCulture),
        Dictionary<string, object?> or List<object?> => JsonSerializer.Serialize(value),
        _ => value.ToString() ?? string.Empty,
    };
}
