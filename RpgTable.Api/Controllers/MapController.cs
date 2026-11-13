using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/session/demo/map")]
public sealed class MapController(MapImageStore store) : ControllerBase
{
    private const long MaxImageBytes = 20 * 1024 * 1024;
    private static readonly HashSet<string> AllowedExtensions = [".png", ".jpg", ".jpeg", ".webp"];

    [HttpGet]
    public MapImageDto? GetCurrent() => store.GetCurrent();

    [HttpPost("upload")]
    [RequestSizeLimit(MaxImageBytes + 1024 * 1024)]
    public async Task<IActionResult> Upload([FromForm] IFormFile? file, [FromForm] string role, CancellationToken cancellationToken)
    {
        if (!string.Equals(role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return StatusCode(StatusCodes.Status403Forbidden, new { error = "Somente o mestre pode alterar o mapa." });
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
}
