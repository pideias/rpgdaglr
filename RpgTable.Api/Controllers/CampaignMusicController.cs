using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/campaigns/{campaignId}/music")]
public sealed class CampaignMusicController(
    CampaignMusicStore music,
    CampaignAccessStore accessStore) : ControllerBase
{
    private const long MaxFileBytes = 50 * 1024 * 1024;

    [HttpGet]
    public IActionResult GetLibrary(string campaignId)
    {
        if (CurrentIdentity(campaignId) is null) return Unauthorized();
        return Ok(music.GetTracks(campaignId));
    }

    [HttpPost("upload")]
    [RequestSizeLimit(MaxFileBytes + 1024 * 1024)]
    public async Task<IActionResult> Upload(string campaignId, [FromForm] IFormFile? file, CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        if (file is null || file.Length == 0) return BadRequest(new { error = "Selecione um arquivo MP3." });
        if (file.Length > MaxFileBytes) return BadRequest(new { error = "O arquivo deve ter no máximo 50 MB." });
        if (!string.Equals(Path.GetExtension(file.FileName), ".mp3", StringComparison.OrdinalIgnoreCase))
            return BadRequest(new { error = "Por enquanto, a biblioteca aceita arquivos .mp3." });
        var name = Path.GetFileNameWithoutExtension(file.FileName).Trim();
        if (string.IsNullOrWhiteSpace(name)) name = "Faixa sem título";
        await using var stream = file.OpenReadStream();
        var track = await music.AddTrackAsync(campaignId, name, file.Length, stream, cancellationToken);
        return Created($"/api/campaigns/{campaignId}/music/{track.Id}/file", track);
    }

    [HttpGet("state")]
    public IActionResult GetState(string campaignId)
    {
        if (CurrentIdentity(campaignId) is null) return Unauthorized();
        return Ok(music.GetPlayback(campaignId));
    }

    [HttpPost("state")]
    public IActionResult Command(string campaignId, MusicCommandRequest request)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        var result = music.Execute(campaignId, request with { Role = identity.Role });
        return result.Success ? Ok(result.State) : BadRequest(new { error = result.Error });
    }

    [HttpGet("{id}/file")]
    public IActionResult GetFile(string campaignId, string id)
    {
        var path = music.GetFilePath(campaignId, id);
        return path is null ? NotFound() : PhysicalFile(path, "audio/mpeg", enableRangeProcessing: true);
    }

    private CampaignIdentity? CurrentIdentity(string campaignId)
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        var identity = accessStore.Resolve(authorization[7..].Trim());
        return identity?.CampaignId == campaignId ? identity : null;
    }
}
