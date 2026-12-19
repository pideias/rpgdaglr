using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/campaigns/{campaignId}/map-editor")]
public sealed class CampaignMapEditorController(
    MapEditorStore store,
    CampaignAccessStore accessStore) : ControllerBase
{
    private const long MaxAssetBytes = 20 * 1024 * 1024;
    private static readonly HashSet<string> AllowedExtensions = [".png", ".jpg", ".jpeg", ".webp", ".gif"];

    [HttpGet("projects")]
    public IActionResult GetProjects(string campaignId)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        return Ok(store.GetProjects(campaignId));
    }

    [HttpGet("projects/{id}")]
    public IActionResult GetProject(string campaignId, string id)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        var project = store.GetProject(id, campaignId);
        return project is null ? NotFound() : Ok(project);
    }

    [HttpPost("projects")]
    public IActionResult SaveProject(string campaignId, SaveMapEditorProjectRequest request)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        try { return Ok(store.SaveProject(request, campaignId)); }
        catch (ArgumentException exception) { return BadRequest(new { error = exception.Message }); }
    }

    [HttpPost("assets")]
    [RequestSizeLimit(MaxAssetBytes + 1024 * 1024)]
    public async Task<IActionResult> UploadAsset(
        string campaignId, [FromForm] IFormFile? file, CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        if (file is null || file.Length == 0) return BadRequest(new { error = "Selecione uma imagem ou GIF." });
        if (file.Length > MaxAssetBytes) return BadRequest(new { error = "Cada asset pode ter até 20 MB." });
        var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
        if (!AllowedExtensions.Contains(extension)) return BadRequest(new { error = "Use PNG, JPG, WebP ou GIF." });
        var name = Path.GetFileNameWithoutExtension(file.FileName).Trim();
        if (string.IsNullOrWhiteSpace(name)) name = "Asset do mapa";
        await using var stream = file.OpenReadStream();
        var asset = await store.AddAssetAsync(name, extension, file.Length, stream, cancellationToken, campaignId);
        return Created($"/api/map-editor/assets/{asset.Id}", asset);
    }

    [HttpGet("assets")]
    public IActionResult GetAssets(string campaignId)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        return Ok(store.GetAssets(campaignId));
    }

    [HttpGet("assets/{id}")]
    public IActionResult GetAsset(string campaignId, string id)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre" &&
            !store.CanViewAsset(campaignId, identity.ParticipantId, id))
            return NotFound();
        var path = store.GetAssetPath(id, campaignId);
        if (path is null) return NotFound();
        var contentType = Path.GetExtension(path).ToLowerInvariant() switch
        {
            ".png" => "image/png",
            ".jpg" or ".jpeg" => "image/jpeg",
            ".webp" => "image/webp",
            ".gif" => "image/gif",
            _ => "application/octet-stream",
        };
        return PhysicalFile(path, contentType, enableRangeProcessing: true);
    }

    [HttpPost("projects/{id}/publish")]
    public IActionResult Publish(string campaignId, string id)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        var result = store.Publish(id, campaignId);
        return result.Success ? Ok(result.Project) : NotFound(new { error = result.Error });
    }

    [HttpGet("published")]
    public IActionResult GetPublished(string campaignId)
    {
        if (CurrentIdentity(campaignId) is null) return Unauthorized();
        var project = store.GetPublishedProject(campaignId);
        return project is null ? NoContent() : Ok(project);
    }

    [HttpPost("published/elements/{elementId}/interact")]
    public IActionResult Interact(string campaignId, string elementId, MapElementInteractionRequest request)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        var result = store.Interact(elementId, request with { Role = identity.Role }, campaignId);
        return result.Success ? Ok(result.Project) : BadRequest(new { error = result.Error });
    }

    [HttpGet("scenarios")]
    public IActionResult GetScenarios(string campaignId, [FromQuery] string? viewAs = null)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role == "Mestre")
        {
            if (viewAs is not null && !accessStore.IsPlayer(campaignId, viewAs, identity))
                return BadRequest(new { error = "Jogador inválido para visualizar o mapa." });
            return Ok(store.GetScenarioLibrary(campaignId, viewAs, includeAll: true));
        }
        return Ok(store.GetScenarioLibrary(campaignId, identity.ParticipantId));
    }

    [HttpPost("scenarios")]
    [RequestSizeLimit(MaxAssetBytes + 1024 * 1024)]
    public async Task<IActionResult> ImportScenario(
        string campaignId,
        [FromForm] IFormFile? file,
        [FromForm] string name,
        [FromForm] int gridCellSize,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        if (file is null || file.Length == 0) return BadRequest(new { error = "Selecione uma imagem para o cenário." });
        if (file.Length > MaxAssetBytes) return BadRequest(new { error = "O cenário deve ter até 20 MB." });

        var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
        if (!AllowedExtensions.Contains(extension)) return BadRequest(new { error = "Use PNG, JPG, WebP ou GIF." });
        if (string.IsNullOrWhiteSpace(name)) return BadRequest(new { error = "Dê um nome ao cenário." });

        var assetName = Path.GetFileNameWithoutExtension(file.FileName).Trim();
        if (string.IsNullOrWhiteSpace(assetName)) assetName = "Cenário";
        await using var stream = file.OpenReadStream();
        var asset = await store.AddAssetAsync(assetName, extension, file.Length, stream, cancellationToken, campaignId);
        try
        {
            return Ok(store.AddScenario(name, asset.Id, gridCellSize, campaignId));
        }
        catch (ArgumentException error)
        {
            return BadRequest(new { error = error.Message });
        }
    }

    [HttpPost("scenarios/{id}/use")]
    public IActionResult UseScenario(string campaignId, string id)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();

        var result = store.UseScenario(id, identity.Role, campaignId);
        if (!result.Success) return NotFound(new { error = result.Error });
        var grid = accessStore.SetGridCellSize(campaignId, identity, result.Scenario!.GridCellSize);
        return Ok(new { scenario = result.Scenario, gridCellSize = grid.GridCellSize });
    }

    [HttpPost("scenarios/{id}/assign")]
    public IActionResult AssignScenario(
        string campaignId,
        string id,
        AssignScenarioRequest request)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();
        var members = accessStore.GetMembers(campaignId, identity) ?? [];
        var playerIds = members
            .Where(member => member.Role == "Jogador")
            .Select(member => member.Id)
            .ToHashSet(StringComparer.Ordinal);
        var requestedParticipantIds = request.ParticipantIds ?? [];
        var participantIds = requestedParticipantIds
            .Where(participantId => playerIds.Contains(participantId))
            .Distinct(StringComparer.Ordinal)
            .ToArray();
        if (participantIds.Length == 0 ||
            participantIds.Length != requestedParticipantIds.Distinct(StringComparer.Ordinal).Count())
            return BadRequest(new { error = "Escolha um ou mais jogadores válidos da campanha." });

        if (participantIds.Length == playerIds.Count)
        {
            var everyone = store.UseScenario(id, identity.Role, campaignId);
            if (!everyone.Success) return NotFound(new { error = everyone.Error });
            var grid = accessStore.SetGridCellSize(
                campaignId,
                identity,
                everyone.Scenario!.GridCellSize);
            return Ok(new
            {
                scenario = everyone.Scenario,
                participantIds,
                gridCellSize = grid.GridCellSize,
            });
        }

        var result = store.AssignScenario(id, participantIds, identity.Role, campaignId);
        return result.Success
            ? Ok(new { scenario = result.Scenario, participantIds })
            : NotFound(new { error = result.Error });
    }

    [HttpDelete("scenarios/{id}")]
    public IActionResult DeleteScenario(string campaignId, string id)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized();
        if (identity.Role != "Mestre") return Forbid();

        var result = store.DeleteScenario(id, identity.Role, campaignId);
        return result.Success ? NoContent() : NotFound(new { error = result.Error });
    }

    private CampaignIdentity? CurrentIdentity(string campaignId)
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        var identity = accessStore.Resolve(authorization[7..].Trim());
        return identity?.CampaignId == campaignId ? identity : null;
    }
}
