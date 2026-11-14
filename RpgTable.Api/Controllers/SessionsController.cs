using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/session")]
public sealed class SessionsController(DemoSessionStore store, CrisAgentImportService crisImport) : ControllerBase
{
    [HttpGet("demo")]
    public SessionDto GetDemo() => store.GetSession();

    [HttpPost("demo/characters/{id}/move")]
    public IActionResult Move(string id, MoveCharacterRequest request)
    {
        var result = store.Move(id, request);
        return result.Success ? Ok(result.Character) : BadRequest(new { error = result.Error });
    }

    [HttpPost("demo/map/grid")]
    public IActionResult SetGridActive(SetGridActiveRequest request)
    {
        var result = store.SetGridActive(request);
        return result.Success
            ? Ok(new { gridActive = result.GridActive })
            : StatusCode(StatusCodes.Status403Forbidden, new { error = result.Error });
    }

    [HttpPost("demo/map/pings")]
    public IActionResult CreatePing(CreateMapPingRequest request)
    {
        var result = store.CreatePing(request);
        return result.Success ? Ok(result.Result) : BadRequest(new { error = result.Error });
    }

    [HttpDelete("demo/map/pings/{id}")]
    public IActionResult RemovePing(string id, RemoveMapPingRequest request)
    {
        var result = store.RemovePing(id, request);
        if (result.Success) return NoContent();
        if (result.Error == "Você só pode remover seus próprios pings.")
            return StatusCode(StatusCodes.Status403Forbidden, new { error = result.Error });
        return NotFound(new { error = result.Error });
    }

    [HttpPost("demo/characters/import")]
    public IActionResult ImportCharacter(CharacterImportRequest request)
    {
        var result = store.ImportCharacter(request);
        return result.Success ? Ok(result.Character) : BadRequest(new { error = result.Error });
    }

    [HttpGet("demo/characters/import/cris-preview")]
    public async Task<IActionResult> PreviewCrisCharacter([FromQuery] string url, CancellationToken cancellationToken)
    {
        try
        {
            return Ok(await crisImport.PreviewAsync(url, cancellationToken));
        }
        catch (ArgumentException error)
        {
            return BadRequest(new { error = error.Message });
        }
        catch (InvalidOperationException error)
        {
            return BadRequest(new { error = error.Message });
        }
        catch (HttpRequestException)
        {
            return StatusCode(StatusCodes.Status502BadGateway, new { error = "Não consegui acessar o site da ficha." });
        }
        catch (TaskCanceledException)
        {
            return StatusCode(StatusCodes.Status504GatewayTimeout, new { error = "O site demorou demais para responder." });
        }
    }

    [HttpPost("demo/roll")]
    public IActionResult Roll(RollRequest request)
    {
        var result = store.Roll(request);
        return result.Success ? Ok(result.Result) : BadRequest(new { error = result.Error });
    }
}
