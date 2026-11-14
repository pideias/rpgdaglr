using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/music")]
public sealed class MusicController(MusicLibraryStore library, CampaignAccessStore accessStore) : ControllerBase
{
    private const long MaxFileBytes = 50 * 1024 * 1024;

    [HttpGet]
    public IReadOnlyList<MusicTrackDto> GetLibrary() => library.GetTracks();

    [HttpPost("upload")]
    [RequestSizeLimit(MaxFileBytes + 1024 * 1024)]
    public async Task<IActionResult> Upload([FromForm] IFormFile? file, CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para adicionar músicas." });
        if (identity.Role != "Mestre") return Forbid();
        if (file is null || file.Length == 0) return BadRequest(new { error = "Selecione um arquivo MP3." });
        if (file.Length > MaxFileBytes) return BadRequest(new { error = "O arquivo deve ter no máximo 50 MB." });
        if (!string.Equals(Path.GetExtension(file.FileName), ".mp3", StringComparison.OrdinalIgnoreCase))
            return BadRequest(new { error = "Por enquanto, a biblioteca aceita arquivos .mp3." });

        var name = Path.GetFileNameWithoutExtension(file.FileName).Trim();
        if (string.IsNullOrWhiteSpace(name)) name = "Faixa sem título";
        await using var stream = file.OpenReadStream();
        var track = await library.AddTrackAsync(name, file.Length, stream, cancellationToken);
        return Created($"/api/music/{track.Id}/file", track);
    }

    [HttpGet("{id}/file")]
    public IActionResult GetFile(string id)
    {
        var path = library.GetFilePath(id);
        return path is null ? NotFound() : PhysicalFile(path, "audio/mpeg", enableRangeProcessing: true);
    }

    [HttpGet("state")]
    public MusicPlaybackDto GetState() => library.GetPlayback();

    [HttpPost("state")]
    public IActionResult Command(MusicCommandRequest request)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para controlar a música." });
        if (identity.Role != "Mestre") return Forbid();

        var result = library.Execute(request with { Role = identity.Role });
        return result.Success ? Ok(result.State) : BadRequest(new { error = result.Error });
    }

    private CampaignIdentity? CurrentIdentity()
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        return accessStore.Resolve(authorization[7..].Trim());
    }
}
