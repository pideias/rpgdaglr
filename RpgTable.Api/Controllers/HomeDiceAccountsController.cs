using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/accounts")]
public sealed class HomeDiceAccountsController(
    HomeDiceAccountStore accounts,
    HomeDiceCharacterStore characters,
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

    [HttpPut("avatar")]
    [RequestSizeLimit(7 * 1024 * 1024)]
    public IActionResult UpdateAvatar(UpdateHomeDiceAvatarRequest request)
    {
        var account = accounts.Resolve(BearerToken());
        if (account is null) return Unauthorized(new { error = "Entre na sua conta HomeDice." });
        var result = accounts.UpdateAvatar(account.AccountId, request.Base64, request.ContentType);
        return result.Success
            ? Ok(result.Account)
            : BadRequest(new { error = result.Error });
    }

    [HttpDelete("avatar")]
    public IActionResult RemoveAvatar()
    {
        var account = accounts.Resolve(BearerToken());
        if (account is null) return Unauthorized(new { error = "Entre na sua conta HomeDice." });
        var updated = accounts.RemoveAvatar(account.AccountId);
        return updated is null
            ? NotFound(new { error = "Conta HomeDice não encontrada." })
            : Ok(updated);
    }

    [HttpGet("campaigns")]
    public IActionResult ListCampaigns()
    {
        var account = accounts.Resolve(BearerToken());
        if (account is null) return Unauthorized(new { error = "Entre na sua conta HomeDice." });
        return Ok(campaigns.GetAccountCampaigns(account.AccountId));
    }

    [HttpGet("playtime")]
    public IActionResult ListPlaytime()
    {
        var account = accounts.Resolve(BearerToken());
        return account is null
            ? Unauthorized(new { error = "Entre na sua conta HomeDice." })
            : Ok(campaigns.GetAccountPlaytimes(account.AccountId));
    }

    [HttpGet("characters")]
    public IActionResult ListCharacters()
    {
        var account = accounts.Resolve(BearerToken());
        return account is null
            ? Unauthorized(new { error = "Entre na sua conta HomeDice." })
            : Ok(characters.GetForAccount(account.AccountId));
    }

    [HttpPost("characters")]
    public IActionResult SaveCharacter(SaveHomeDiceCharacterRequest request)
    {
        var account = accounts.Resolve(BearerToken());
        if (account is null) return Unauthorized(new { error = "Entre na sua conta HomeDice." });
        var result = characters.Save(account.AccountId, request);
        return result.Success
            ? Ok(result.Character)
            : BadRequest(new { error = result.Error });
    }

    [HttpDelete("characters/{characterId}")]
    public IActionResult DeleteCharacter(string characterId)
    {
        var account = accounts.Resolve(BearerToken());
        if (account is null) return Unauthorized(new { error = "Entre na sua conta HomeDice." });
        return characters.Delete(account.AccountId, characterId)
            ? Ok(new { ok = true })
            : NotFound(new { error = "Personagem não encontrado na sua conta." });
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
