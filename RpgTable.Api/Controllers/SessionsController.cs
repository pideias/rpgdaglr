using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/session")]
public sealed class SessionsController(DemoSessionStore store) : ControllerBase
{
    [HttpGet("demo")]
    public SessionDto GetDemo() => store.GetSession();

    [HttpPost("demo/characters/{id}/move")]
    public IActionResult Move(string id, MoveCharacterRequest request)
    {
        var result = store.Move(id, request);
        return result.Success ? Ok(result.Character) : BadRequest(new { error = result.Error });
    }

    [HttpPost("demo/roll")]
    public IActionResult Roll(RollRequest request)
    {
        var result = store.Roll(request);
        return result.Success ? Ok(result.Result) : BadRequest(new { error = result.Error });
    }
}
