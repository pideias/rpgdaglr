using System.Text;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/campaigns/{campaignId}/addam")]
public sealed class AddamController(
    IHttpClientFactory clients,
    IConfiguration configuration,
    CampaignAccessStore accessStore,
    AddamImagesStore imagesStore) : ControllerBase
{
    [HttpPost("chat")]
    public async Task<IActionResult> Chat(
        string campaignId, AddamChatRequest request, CancellationToken cancellationToken)
    {
        if (!configuration.GetValue<bool>("Addam:Enabled")) return AddamDisabled();
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para conversar com Addam." });
        if (string.IsNullOrWhiteSpace(request.Message) || request.Message.Trim().Length > 1_500)
            return BadRequest(new { error = "A mensagem precisa ter entre 1 e 1500 caracteres." });
        if (request.History is { Count: > 8 } || request.History?.Any(item =>
                item.Role is not ("user" or "assistant") || string.IsNullOrWhiteSpace(item.Content) || item.Content.Length > 1_500) == true)
            return BadRequest(new { error = "O histórico de conversa é inválido." });

        var configuredUrl = configuration["Addam:ServiceUrl"] ?? "http://127.0.0.1:8091";
        if (!Uri.TryCreate(configuredUrl, UriKind.Absolute, out var serviceUri) ||
            serviceUri.Scheme != Uri.UriSchemeHttp ||
            serviceUri.Host is not ("127.0.0.1" or "localhost" or "::1"))
            return StatusCode(StatusCodes.Status503ServiceUnavailable, new { error = "O serviço local do Addam não está configurado corretamente." });

        var session = accessStore.GetSession(campaignId, identity);
        var context = session is null ? string.Empty :
            $"Campanha: {session.Name}. Sistema de RPG: {session.GameSystem}. Papel de quem conversa: {identity.Role}.";
        var payload = new
        {
            message = request.Message.Trim(),
            history = request.History ?? [],
            context,
        };

        try
        {
            var json = JsonSerializer.Serialize(payload, new JsonSerializerOptions(JsonSerializerDefaults.Web));
            using var content = new StringContent(json, Encoding.UTF8, "application/json");
            using var response = await clients.CreateClient("Addam").PostAsync(
                new Uri(serviceUri, "/chat"), content, cancellationToken);
            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                var status = response.StatusCode == System.Net.HttpStatusCode.BadRequest
                    ? StatusCodes.Status400BadRequest
                    : StatusCodes.Status503ServiceUnavailable;
                return StatusCode(status, new { error = "O Addam local não conseguiu responder. Confira se o Ollama está ativo." });
            }
            return Content(body, "application/json; charset=utf-8", Encoding.UTF8);
        }
        catch (TaskCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            return StatusCode(StatusCodes.Status504GatewayTimeout, new { error = "O Addam demorou demais para responder." });
        }
        catch (HttpRequestException)
        {
            return StatusCode(StatusCodes.Status503ServiceUnavailable, new { error = "O Addam local está desligado ou indisponível." });
        }
    }

    [HttpPost("character-draft")]
    public async Task<IActionResult> DraftCharacter(
        string campaignId, AddamCharacterDraftRequest request, CancellationToken cancellationToken)
    {
        if (!configuration.GetValue<bool>("Addam:Enabled")) return AddamDisabled();
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para criar uma ficha com Addam." });
        if (string.IsNullOrWhiteSpace(request.Description) || request.Description.Trim().Length > 1_500)
            return BadRequest(new { error = "Descreva o personagem em até 1500 caracteres." });

        var configuredUrl = configuration["Addam:ServiceUrl"] ?? "http://127.0.0.1:8091";
        if (!Uri.TryCreate(configuredUrl, UriKind.Absolute, out var serviceUri) ||
            serviceUri.Scheme != Uri.UriSchemeHttp ||
            serviceUri.Host is not ("127.0.0.1" or "localhost" or "::1"))
            return StatusCode(StatusCodes.Status503ServiceUnavailable,
                new { error = "O serviço local do Addam não está configurado corretamente." });

        var session = accessStore.GetSession(campaignId, identity);
        var payload = new
        {
            description = request.Description.Trim(),
            gameSystem = session?.GameSystem ?? "D&D 5e",
            context = session is null ? string.Empty :
                $"Campanha: {session.Name}. Sistema: {session.GameSystem}. Papel: {identity.Role}.",
        };

        try
        {
            var json = JsonSerializer.Serialize(payload, new JsonSerializerOptions(JsonSerializerDefaults.Web));
            using var content = new StringContent(json, Encoding.UTF8, "application/json");
            using var response = await clients.CreateClient("Addam").PostAsync(
                new Uri(serviceUri, "/character-draft"), content, cancellationToken);
            var body = await response.Content.ReadAsStringAsync(cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                var status = response.StatusCode == System.Net.HttpStatusCode.BadRequest
                    ? StatusCodes.Status400BadRequest
                    : StatusCodes.Status503ServiceUnavailable;
                return StatusCode(status, new { error = "O Addam local não conseguiu preparar a ficha. Confira se o Ollama está ativo." });
            }
            return Content(body, "application/json; charset=utf-8", Encoding.UTF8);
        }
        catch (TaskCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            return StatusCode(StatusCodes.Status504GatewayTimeout, new { error = "O Addam demorou demais para preparar a ficha." });
        }
        catch (HttpRequestException)
        {
            return StatusCode(StatusCodes.Status503ServiceUnavailable, new { error = "O Addam local está desligado ou indisponível." });
        }
    }

    [HttpPost("image")]
    public async Task<IActionResult> GenerateImage(
        string campaignId, AddamImageRequest request, CancellationToken cancellationToken)
    {
        if (!configuration.GetValue<bool>("Addam:Enabled")) return AddamDisabled();
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para gerar imagens com Addam." });
        if (!Guid.TryParseExact(campaignId, "N", out _))
            return BadRequest(new { error = "Identificador de campanha inválido." });

        var prompt = request.Prompt?.Trim() ?? string.Empty;
        if (prompt.Length is < 3 or > 800)
            return BadRequest(new { error = "Descreva a imagem com 3 a 800 caracteres." });

        var (width, height) = NormalizeSize(request.Width, request.Height);
        if (!TryBuildImageUri(prompt, width, height, request.Seed, out var imageUri, out var uriError))
            return StatusCode(StatusCodes.Status503ServiceUnavailable, new { error = uriError });

        try
        {
            using var httpRequest = new HttpRequestMessage(HttpMethod.Get, imageUri);
            var apiKey = configuration["Addam:ImageApiKey"];
            if (!string.IsNullOrWhiteSpace(apiKey))
                httpRequest.Headers.Authorization =
                    new System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", apiKey.Trim());

            using var response = await clients.CreateClient("AddamImage").SendAsync(
                httpRequest, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
            if (!response.IsSuccessStatusCode)
            {
                int? retryAfter = null;
                var retry = response.Headers.RetryAfter;
                if (retry?.Delta is { } delta)
                    retryAfter = (int)Math.Ceiling(Math.Max(1, delta.TotalSeconds));
                else if (retry?.Date is { } date)
                    retryAfter = (int)Math.Ceiling(Math.Max(1, (date - DateTimeOffset.UtcNow).TotalSeconds));

                var limited = response.StatusCode is System.Net.HttpStatusCode.TooManyRequests
                    or System.Net.HttpStatusCode.PaymentRequired;
                return StatusCode(StatusCodes.Status503ServiceUnavailable, new
                {
                    error = limited
                        ? "O serviço gratuito de imagens libera 1 imagem a cada 45 segundos." +
                          (retryAfter is null ? " Tente de novo em instantes." : $" Aguarde {retryAfter} s.")
                        : "O serviço de imagens recusou o pedido. Tente outra descrição.",
                    retryAfterSeconds = retryAfter,
                });
            }

            var contentType = response.Content.Headers.ContentType?.MediaType ?? string.Empty;
            if (!contentType.StartsWith("image/", StringComparison.OrdinalIgnoreCase))
                return StatusCode(StatusCodes.Status502BadGateway, new
                {
                    error = "O serviço de imagens devolveu uma resposta inesperada. Tente de novo.",
                });

            var bytes = await ReadLimitedAsync(response.Content, AddamImagesStore.MaxImageBytes, cancellationToken);
            if (bytes is null)
                return StatusCode(StatusCodes.Status502BadGateway, new
                {
                    error = "A imagem gerada ficou grande demais para ser salva.",
                });

            var seed = request.Seed ?? Random.Shared.Next(1, 1_000_000);
            var image = imagesStore.Add(campaignId, identity, prompt, width, height, seed, contentType, bytes);
            return Created($"/api/campaigns/{campaignId}/addam/images/{image.Id}", image);
        }
        catch (TaskCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            return StatusCode(StatusCodes.Status504GatewayTimeout, new
            {
                error = "A imagem demorou demais para sair. Tente uma descrição mais curta.",
            });
        }
        catch (HttpRequestException)
        {
            return StatusCode(StatusCodes.Status503ServiceUnavailable, new
            {
                error = "Não foi possível falar com o serviço de imagens. Verifique a internet.",
            });
        }
    }

    [HttpGet("images")]
    public IActionResult ListImages(string campaignId)
    {
        if (!configuration.GetValue<bool>("Addam:Enabled")) return AddamDisabled();
        var identity = CurrentIdentity(campaignId, allowQueryToken: true);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para ver as imagens." });
        return Ok(imagesStore.List(campaignId));
    }

    [HttpGet("images/{imageId}")]
    public IActionResult GetImage(string campaignId, string imageId, [FromQuery] bool download = false)
    {
        if (!configuration.GetValue<bool>("Addam:Enabled")) return AddamDisabled();
        var identity = CurrentIdentity(campaignId, allowQueryToken: true);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para ver as imagens." });
        var image = imagesStore.Find(campaignId, imageId);
        var path = imagesStore.GetFilePath(campaignId, imageId);
        if (image is null || path is null) return NotFound(new { error = "Imagem não encontrada." });
        var fileName = $"addam-{image.CreatedAt:yyyyMMdd-HHmmss}{Path.GetExtension(path)}";
        return PhysicalFile(path, image.ContentType, download ? fileName : null);
    }

    [HttpDelete("images/{imageId}")]
    public IActionResult DeleteImage(string campaignId, string imageId)
    {
        if (!configuration.GetValue<bool>("Addam:Enabled")) return AddamDisabled();
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para remover imagens." });
        if (!Guid.TryParseExact(imageId, "N", out _)) return NotFound();
        var image = imagesStore.Find(campaignId, imageId);
        if (image is null) return NotFound(new { error = "Imagem não encontrada." });
        if (identity.Role != "Mestre" && image.CreatedBy != identity.ParticipantId) return Forbid();
        return imagesStore.Delete(campaignId, imageId) ? NoContent() : NotFound();
    }

    private IActionResult AddamDisabled() => StatusCode(
        StatusCodes.Status503ServiceUnavailable,
        new { error = "Addam está desativado durante a fase de testes." });

    private bool TryBuildImageUri(
        string prompt, int width, int height, int? seed, out Uri imageUri, out string? error)
    {
        imageUri = null!;
        error = null;
        var baseUrl = configuration["Addam:ImageServiceUrl"] ?? "https://image.pollinations.ai/prompt";
        if (!Uri.TryCreate(baseUrl, UriKind.Absolute, out var serviceUri) ||
            serviceUri.Scheme is not ("http" or "https"))
        {
            error = "O serviço de imagens não está configurado corretamente.";
            return false;
        }

        var style = configuration["Addam:ImageStyle"]
            ?? "fantasy tabletop RPG illustration, painted digital art, dramatic lighting, highly detailed";
        var model = configuration["Addam:ImageModel"] ?? "flux";
        var fullPrompt = $"{prompt}, {style}";
        var chosenSeed = seed ?? Random.Shared.Next(1, 1_000_000);
        var builder = new UriBuilder(serviceUri)
        {
            Path = $"{serviceUri.AbsolutePath.TrimEnd('/')}/{Uri.EscapeDataString(fullPrompt)}",
            Query = $"width={width}&height={height}&seed={chosenSeed}" +
                    $"&model={Uri.EscapeDataString(model)}&nologo=true&private=true",
        };
        if (builder.Uri.AbsoluteUri.Length > 2_000)
        {
            error = "A descrição ficou longa demais para o serviço de imagens. Resuma um pouco.";
            return false;
        }

        imageUri = builder.Uri;
        return true;
    }

    private static (int Width, int Height) NormalizeSize(int? width, int? height)
    {
        static int Normalize(int? value)
        {
            var clamped = Math.Clamp(value ?? 1024, 512, 1280);
            return (int)Math.Round(clamped / 64.0) * 64;
        }

        return (Normalize(width), Normalize(height));
    }

    private static async Task<byte[]?> ReadLimitedAsync(
        HttpContent content, long limit, CancellationToken cancellationToken)
    {
        await using var stream = await content.ReadAsStreamAsync(cancellationToken);
        using var buffer = new MemoryStream();
        var chunk = new byte[81920];
        while (true)
        {
            var read = await stream.ReadAsync(chunk, cancellationToken);
            if (read == 0) break;
            if (buffer.Length + read > limit) return null;
            buffer.Write(chunk, 0, read);
        }
        return buffer.ToArray();
    }

    private CampaignIdentity? CurrentIdentity(string campaignId, bool allowQueryToken = false)
    {
        var authorization = Request.Headers.Authorization.ToString();
        string? token = null;
        if (authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
            token = authorization[7..].Trim();
        else if (allowQueryToken)
            token = Request.Query["token"].ToString();
        if (string.IsNullOrWhiteSpace(token)) return null;
        var identity = accessStore.Resolve(token);
        return identity?.CampaignId == campaignId ? identity : null;
    }
}
