using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/accounts")]
public sealed class HomeDiceAccountsController(
    HomeDiceAccountStore accounts,
    CampaignAccessStore campaigns) : ControllerBase
{
    [HttpPost("register")]
    public IActionResult Register(CreateHomeDiceAccountRequest request)
    {
        var result = accounts.Register(request);
        return result.Success
            ? Ok(result.Session)
            : BadRequest(new { error = result.Error });
    }

    [HttpPost("login")]
    public IActionResult Login(HomeDiceAccountLoginRequest request)
    {
        var result = accounts.Login(request);
        return result.Success
            ? Ok(result.Session)
            : Unauthorized(new { error = result.Error });
    }

    [HttpGet("me")]
    public IActionResult Me()
    {
        var account = accounts.Resolve(BearerToken());
        return account is null
            ? Unauthorized(new { error = "Entre na sua conta HomeDice." })
            : Ok(account);
    }

    [HttpGet("campaigns")]
    public IActionResult ListCampaigns()
    {
        var account = accounts.Resolve(BearerToken());
        if (account is null) return Unauthorized(new { error = "Entre na sua conta HomeDice." });
        return Ok(campaigns.GetAccountCampaigns(account.AccountId));
    }

    [HttpPost("logout")]
    public IActionResult Logout()
    {
        var token = BearerToken();
        return accounts.Revoke(token)
            ? Ok(new { ok = true })
            : Unauthorized(new { error = "Sessão da conta inválida." });
    }

    private string? BearerToken()
    {
        var authorization = Request.Headers.Authorization.ToString();
        return authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)
            ? authorization[7..].Trim()
            : null;
    }
}
