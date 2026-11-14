using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/session/demo/map")]
public sealed class MapController(MapImageStore store, CampaignAccessStore accessStore) : ControllerBase
{
    private const long MaxImageBytes = 20 * 1024 * 1024;
    private static readonly HashSet<string> AllowedExtensions = [".png", ".jpg", ".jpeg", ".webp"];

    [HttpGet]
    public MapImageDto? GetCurrent() => store.GetCurrent();

    [HttpPost("upload")]
    [RequestSizeLimit(MaxImageBytes + 1024 * 1024)]
    public async Task<IActionResult> Upload([FromForm] IFormFile? file, CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para alterar o mapa." });
        if (identity.Role != "Mestre") return Forbid();
        if (file is null || file.Length == 0) return BadRequest(new { error = "Selecione uma imagem para o mapa." });
        if (file.Length > MaxImageBytes) return BadRequest(new { error = "A imagem deve ter no máximo 20 MB." });

        var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
        if (!AllowedExtensions.Contains(extension))
            return BadRequest(new { error = "Use uma imagem PNG, JPG ou WebP." });

        var name = Path.GetFileNameWithoutExtension(file.FileName).Trim();
        if (string.IsNullOrWhiteSpace(name)) name = "Mapa da sessão";
        await using var stream = file.OpenReadStream();
        var map = await store.SaveAsync(name, extension, file.Length, stream, cancellationToken);
        return Ok(map);
    }

    [HttpGet("image")]
    public IActionResult GetImage()
    {
        var (path, contentType) = store.GetCurrentFile();
        return path is null ? NotFound() : PhysicalFile(path, contentType, enableRangeProcessing: true);
    }

    private CampaignIdentity? CurrentIdentity()
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        return accessStore.Resolve(authorization[7..].Trim());
    }
}
