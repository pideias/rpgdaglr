using Microsoft.AspNetCore.Mvc;
using RpgTable.Api;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/map-editor")]
public sealed class MapEditorController(
    MapEditorStore store,
    DemoSessionStore session,
    CampaignAccessStore accessStore) : ControllerBase
{
    private const long MaxAssetBytes = 20 * 1024 * 1024;
    private static readonly HashSet<string> AllowedExtensions = [".png", ".jpg", ".jpeg", ".webp", ".gif"];

    [HttpGet("projects")]
    public IActionResult GetProjects()
    {
        if (!RequireMaster(out var error)) return error!;
        return Ok(store.GetProjects());
    }

    [HttpGet("projects/{id}")]
    public IActionResult GetProject(string id)
    {
        if (!RequireMaster(out var error)) return error!;
        var project = store.GetProject(id);
        return project is null ? NotFound() : Ok(project);
    }

    [HttpPost("projects")]
    public IActionResult SaveProject(SaveMapEditorProjectRequest request)
    {
        if (!RequireMaster(out var error)) return error!;
        try { return Ok(store.SaveProject(request)); }
        catch (ArgumentException exception) { return BadRequest(new { error = exception.Message }); }
    }

    [HttpPost("assets")]
    [RequestSizeLimit(MaxAssetBytes + 1024 * 1024)]
    public async Task<IActionResult> UploadAsset([FromForm] IFormFile? file, CancellationToken cancellationToken)
    {
        if (!RequireMaster(out var error)) return error!;
        if (file is null || file.Length == 0) return BadRequest(new { error = "Selecione uma imagem ou GIF." });
        if (file.Length > MaxAssetBytes) return BadRequest(new { error = "Cada asset pode ter até 20 MB." });
        var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
        if (!AllowedExtensions.Contains(extension)) return BadRequest(new { error = "Use PNG, JPG, WebP ou GIF." });
        var name = Path.GetFileNameWithoutExtension(file.FileName).Trim();
        if (string.IsNullOrWhiteSpace(name)) name = "Asset do mapa";
        await using var stream = file.OpenReadStream();
        var asset = await store.AddAssetAsync(name, extension, file.Length, stream, cancellationToken);
        return Created($"/api/map-editor/assets/{asset.Id}", asset);
    }

    [HttpGet("assets")]
    public IActionResult GetAssets()
    {
        if (!RequireMaster(out var error)) return error!;
        return Ok(store.GetAssets());
    }

    [HttpGet("scenarios")]
    public MapScenarioLibraryDto GetScenarios() =>
        store.GetScenarioLibrary(includeAll: true);

    [HttpPost("scenarios")]
    [RequestSizeLimit(MaxAssetBytes + 1024 * 1024)]
    public async Task<IActionResult> ImportScenario(
        [FromForm] IFormFile? file,
        [FromForm] string name,
        [FromForm] int gridCellSize,
        [FromForm] string role,
        CancellationToken cancellationToken)
    {
        if (!string.Equals(role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return StatusCode(StatusCodes.Status403Forbidden, new { error = "Somente o mestre pode importar cenários." });
        if (file is null || file.Length == 0) return BadRequest(new { error = "Selecione uma imagem para o cenário." });
        if (file.Length > MaxAssetBytes) return BadRequest(new { error = "O cenário deve ter até 20 MB." });

        var extension = Path.GetExtension(file.FileName).ToLowerInvariant();
        if (!AllowedExtensions.Contains(extension)) return BadRequest(new { error = "Use PNG, JPG, WebP ou GIF." });
        if (string.IsNullOrWhiteSpace(name)) return BadRequest(new { error = "Dê um nome ao cenário." });

        var assetName = Path.GetFileNameWithoutExtension(file.FileName).Trim();
        if (string.IsNullOrWhiteSpace(assetName)) assetName = "Cenário";
        await using var stream = file.OpenReadStream();
        var asset = await store.AddAssetAsync(assetName, extension, file.Length, stream, cancellationToken);
        try
        {
            return Ok(store.AddScenario(name, asset.Id, gridCellSize));
        }
        catch (ArgumentException error)
        {
            return BadRequest(new { error = error.Message });
        }
    }

    [HttpPost("scenarios/{id}/use")]
    public IActionResult UseScenario(string id, ScenarioCommandRequest request)
    {
        if (!string.Equals(request.Role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return StatusCode(StatusCodes.Status403Forbidden, new { error = "Somente o mestre pode escolher o cenário." });

        var result = store.UseScenario(id, request.Role);
        if (!result.Success) return NotFound(new { error = result.Error });
        var grid = session.SetGridCellSize(request.Role, result.Scenario!.GridCellSize);
        return Ok(new { scenario = result.Scenario, gridCellSize = grid.GridCellSize });
    }

    [HttpDelete("scenarios/{id}")]
    public IActionResult DeleteScenario(string id, ScenarioCommandRequest request)
    {
        if (!string.Equals(request.Role, "Mestre", StringComparison.OrdinalIgnoreCase))
            return StatusCode(StatusCodes.Status403Forbidden, new { error = "Somente o mestre pode excluir cenários." });

        var result = store.DeleteScenario(id, request.Role);
        return result.Success ? NoContent() : NotFound(new { error = result.Error });
    }

    [HttpGet("assets/{id}")]
    public IActionResult GetAsset(string id)
    {
        var path = store.GetAssetPath(id);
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
    public IActionResult Publish(string id)
    {
        if (!RequireMaster(out var error)) return error!;
        var result = store.Publish(id);
        return result.Success ? Ok(result.Project) : NotFound(new { error = result.Error });
    }

    [HttpGet("published")]
    public MapEditorProjectDto? GetPublished() => store.GetPublishedProject();

    [HttpPost("published/elements/{elementId}/interact")]
    public IActionResult Interact(string elementId, MapElementInteractionRequest request)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para interagir com o mapa." });
        var result = store.Interact(elementId, request with { Role = identity.Role });
        return result.Success ? Ok(result.Project) : BadRequest(new { error = result.Error });
    }

    private CampaignIdentity? CurrentIdentity()
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        return accessStore.Resolve(authorization[7..].Trim());
    }

    private bool RequireMaster(out IActionResult? error)
    {
        var identity = CurrentIdentity();
        if (identity is null)
        {
            error = Unauthorized(new { error = "Somente participantes conectados podem acessar o criador de mapas." });
            return false;
        }
        if (identity.Role != "Mestre")
        {
            error = Forbid();
            return false;
        }
        error = null;
        return true;
    }
}
