using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/music")]
public sealed class MusicController(MusicLibraryStore library) : ControllerBase
{
    private const long MaxFileBytes = 50 * 1024 * 1024;

    [HttpGet]
    public IReadOnlyList<MusicTrackDto> GetLibrary() => library.GetTracks();

    [HttpPost("upload")]
    [RequestSizeLimit(MaxFileBytes + 1024 * 1024)]
    public async Task<IActionResult> Upload([FromForm] IFormFile? file, [FromForm] string role, CancellationToken cancellationToken)
    {
        if (!string.Equals(role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return StatusCode(StatusCodes.Status403Forbidden, new { error = "Somente o mestre pode adicionar músicas à sessão." });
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
        if (!string.Equals(request.Role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return StatusCode(StatusCodes.Status403Forbidden, new { error = "Somente o mestre controla a música da sessão." });

        var result = library.Execute(request);
        return result.Success ? Ok(result.State) : BadRequest(new { error = result.Error });
    }
}
