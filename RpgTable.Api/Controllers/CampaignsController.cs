using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/campaigns")]
public sealed class CampaignsController(
    CampaignAccessStore store,
    HomeDiceAccountStore accounts,
    HomeDiceCharacterStore accountCharacters,
    CampaignDocumentsRealtimeHub realtimeHub,
    MapEditorStore mapEditorStore) : ControllerBase
{
    [HttpPost]
    public IActionResult Create(CreateCampaignRequest request)
    {
        var accountId = CurrentAccountId();
        if (accountId is null) return Unauthorized(new { error = "Entre na sua conta HomeDice para criar uma campanha." });
        var result = store.Create(request, accountId);
        return result.Success ? Created($"/api/campaigns/{result.Access!.CampaignId}", result.Access)
            : BadRequest(new { error = result.Error });
    }

    [HttpPost("join")]
    public IActionResult Join(JoinCampaignRequest request)
    {
        var accountId = CurrentAccountId();
        if (accountId is null) return Unauthorized(new { error = "Entre na sua conta HomeDice para acessar uma campanha." });
        var result = store.Join(request, accountId);
        return result.Success ? Ok(result.Access) : BadRequest(new { error = result.Error });
    }

    [HttpPost("master-login")]
    public IActionResult MasterLogin(MasterCampaignLoginRequest request)
    {
        var accountId = CurrentAccountId();
        if (accountId is null) return Unauthorized(new { error = "Entre na sua conta HomeDice para acessar uma campanha." });
        var result = store.LoginMaster(request, accountId);
        return result.Success ? Ok(result.Access) : Unauthorized(new { error = result.Error });
    }

    [HttpGet("{id}")]
    public IActionResult Get(string id)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para continuar." });
        var summary = store.GetSummary(id, identity);
        return summary is null ? NotFound(new { error = "Campanha não encontrada para este participante." }) : Ok(summary);
    }

    [HttpGet("{id}/session")]
    public IActionResult GetSession(string id)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para continuar." });
        var session = store.GetSession(id, identity);
        if (session is null) return NotFound(new { error = "Campanha não encontrada para este participante." });
        if (identity.Role != "Mestre")
        {
            var visibleScenes = mapEditorStore.GetVisibleSceneIds(id, identity.ParticipantId);
            session = session with
            {
                Characters = session.Characters.Select(character => character with
                {
                    BoardPlacements = character.BoardPlacements?
                        .Where(placement => visibleScenes.Contains(placement.Key))
                        .ToDictionary(placement => placement.Key, placement => placement.Value),
                }).ToArray(),
                FogReveals = session.FogReveals?
                    .Where(reveal => visibleScenes.Contains(reveal.SceneId))
                    .ToArray(),
            };
        }
        return Ok(session);
    }

    [HttpPost("{id}/playtime/{eventName}")]
    public IActionResult TrackPlaytime(string id, string eventName)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para continuar." });
        var result = store.TrackPlaytime(id, identity, eventName);
        return result.Success
            ? Ok(new { playedSeconds = result.PlayedSeconds })
            : BadRequest(new { error = result.Error });
    }

    [HttpGet("{id}/participants")]
    public IActionResult GetParticipants(string id)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para continuar." });
        var members = store.GetMembers(id, identity);
        return members is null ? NotFound(new { error = "Campanha não encontrada." }) : Ok(members);
    }

    [HttpPost("{id}/voice-ticket")]
    public IActionResult CreateVoiceTicket(string id)
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
            return Unauthorized(new { error = "Entre na campanha para entrar na chamada." });
        var ticket = store.CreateVoiceTicket(id, authorization[7..].Trim());
        return ticket is null ? Unauthorized(new { error = "Acesso à campanha inválido." }) : Ok(ticket);
    }

    [HttpPost("{id}/logout")]
    public IActionResult Logout(string id)
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
            return Unauthorized(new { error = "Token de acesso não encontrado." });
        return store.Revoke(authorization[7..].Trim(), id) ? Ok(new { ok = true }) : Unauthorized(new { error = "Sessão inválida." });
    }

    [HttpPost("{id}/characters")]
    public IActionResult CreateCharacter(string id, CharacterImportRequest request)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para continuar." });
        var result = store.ImportCharacter(id, identity, request);
        return result.Success ? Ok(result.Character) : BadRequest(new { error = result.Error });
    }

    [HttpGet("{id}/account-characters")]
    public IActionResult GetAccountCharacters(string id)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para continuar." });
        if (identity.AccountId is null)
            return BadRequest(new { error = "Vincule esta campanha à sua conta HomeDice para importar personagens." });
        return Ok(accountCharacters.GetForAccount(identity.AccountId));
    }

    [HttpPost("{id}/characters/from-account/{accountCharacterId}")]
    public IActionResult ImportAccountCharacter(string id, string accountCharacterId)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para continuar." });
        var result = store.ImportAccountCharacter(id, identity, accountCharacterId);
        return result.Success ? Ok(result.Character) : BadRequest(new { error = result.Error });
    }

    [HttpPut("{id}/characters/{characterId}")]
    public IActionResult UpdateCharacter(string id, string characterId, CharacterImportRequest request)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para editar fichas." });
        var result = store.UpdateCharacter(id, characterId, identity, request);
        return result.Success ? Ok(result.Character) : BadRequest(new { error = result.Error });
    }

    [HttpDelete("{id}/characters/{characterId}")]
    public IActionResult DeleteCharacter(string id, string characterId)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para excluir fichas." });
        var result = store.DeleteCharacter(id, characterId, identity);
        return result.Success ? Ok(new { ok = true }) : BadRequest(new { error = result.Error });
    }

    [HttpPost("{id}/characters/{characterId}/move")]
    public async Task<IActionResult> MoveCharacter(
        string id,
        string characterId,
        MoveCharacterRequest request,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para continuar." });
        if (identity.Role != "Mestre" &&
            request.SceneId is { Length: > 0 } requestedSceneId &&
            !mapEditorStore.CanViewScene(id, identity.ParticipantId, requestedSceneId))
            return Forbid();
        var result = store.MoveCharacter(id, characterId, identity, request);
        if (!result.Success || result.Character is null)
            return BadRequest(new { error = result.Error });

        var members = store.GetMembers(id, identity) ?? [];
        var sceneId = string.IsNullOrWhiteSpace(request.SceneId)
            ? null
            : request.SceneId.Trim();
        var scenePlacement = sceneId is null
            ? null
            : result.Character.BoardPlacements?.GetValueOrDefault(sceneId);
        var recipients = members
            .Where(member =>
                sceneId is null ||
                member.Role == "Mestre" ||
                mapEditorStore.CanViewScene(id, member.Id, sceneId))
            .Select(member => member.Id);
        await realtimeHub.NotifyAsync(
            id,
            recipients,
            new
            {
                type = "character-moved",
                characterId = result.Character.Id,
                sceneId,
                isVisible = request.IsVisible,
                x = scenePlacement?.X ?? result.Character.X,
                y = scenePlacement?.Y ?? result.Character.Y,
                movedBy = identity.ParticipantId,
            },
            cancellationToken);
        if (identity.Role == "Mestre") return Ok(result.Character);
        var visibleScenes = mapEditorStore.GetVisibleSceneIds(id, identity.ParticipantId);
        return Ok(result.Character with
        {
            BoardPlacements = result.Character.BoardPlacements?
                .Where(placement => visibleScenes.Contains(placement.Key))
                .ToDictionary(placement => placement.Key, placement => placement.Value),
        });
    }

    [HttpPut("{id}/characters/{characterId}/hp")]
    public async Task<IActionResult> SetCharacterHp(
        string id,
        string characterId,
        SetCharacterHpRequest request,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para ajustar os PV." });
        var result = store.SetCharacterHp(id, characterId, identity, request);
        if (!result.Success || result.Character is null)
        {
            if (identity.Role != "Mestre") return Forbid();
            return BadRequest(new { error = result.Error });
        }

        var members = store.GetMembers(id, identity) ?? [];
        await realtimeHub.NotifyAsync(
            id,
            members.Select(member => member.Id),
            new
            {
                type = "character-hp-updated",
                characterId = result.Character.Id,
                hp = result.Character.Hp,
            },
            cancellationToken);
        return Ok(result.Character);
    }

    [HttpPost("{id}/realtime-ticket")]
    public IActionResult CreateRealtimeTicket(string id)
    {
        var identity = CurrentIdentity();
        if (identity is null || identity.CampaignId != id)
            return Unauthorized(new { error = "Entre na campanha para ativar a sincronização." });
        var ticket = realtimeHub.CreateTicket(identity);
        return Ok(new { ticket = ticket.Ticket, expiresAt = ticket.ExpiresAt });
    }

    [HttpPut("{id}/characters/{characterId}/appearance")]
    public async Task<IActionResult> UpdateCharacterAppearance(
        string id,
        string characterId,
        CharacterAppearanceRequest request,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para atualizar o token." });
        var result = store.UpdateCharacterAppearance(id, characterId, identity, request);
        if (!result.Success || result.Character is null)
            return BadRequest(new { error = result.Error });

        var members = store.GetMembers(id, identity) ?? [];
        await realtimeHub.NotifyAsync(
            id,
            members.Select(member => member.Id),
            new
            {
                type = "character-appearance-updated",
                characterId = result.Character.Id,
                tokenScale = result.Character.TokenScale,
                tokenRotation = result.Character.TokenRotation,
            },
            cancellationToken);
        return Ok(result.Character);
    }

    [HttpPost("{id}/board-texts")]
    public IActionResult CreateBoardText(string id, CreateCampaignBoardTextRequest request)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para adicionar textos." });
        var result = store.CreateBoardText(id, identity, request);
        return result.Success ? Ok(result.Text) : BadRequest(new { error = result.Error });
    }

    [HttpPut("{id}/board-texts/{textId}")]
    public IActionResult UpdateBoardText(string id, string textId, UpdateCampaignBoardTextRequest request)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para editar textos." });
        var result = store.UpdateBoardText(id, textId, identity, request);
        if (result.Success) return Ok(result.Text);
        if (result.Error == "Você só pode alterar seus próprios textos.") return Forbid();
        return BadRequest(new { error = result.Error });
    }

    [HttpDelete("{id}/board-texts/{textId}")]
    public IActionResult DeleteBoardText(string id, string textId)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para excluir textos." });
        var result = store.DeleteBoardText(id, textId, identity);
        if (result.Success) return NoContent();
        if (result.Error == "Você só pode excluir textos criados por você.") return Forbid();
        return NotFound(new { error = result.Error });
    }

    [HttpPost("{id}/roll")]
    public IActionResult Roll(string id, RollRequest request)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para continuar." });
        var result = store.Roll(id, identity, request);
        return result.Success ? Ok(result.Result) : BadRequest(new { error = result.Error });
    }

    [HttpPost("{id}/combat/start")]
    public async Task<IActionResult> StartCombat(
        string id,
        StartCombatRequest request,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para iniciar o combate." });
        if (identity.Role != "Mestre") return Forbid();
        var result = store.StartCombat(id, identity, request);
        if (!result.Success) return BadRequest(new { error = result.Error });
        await NotifySessionStateChanged(id, identity, "combat", cancellationToken);
        return Ok(result.Encounter);
    }

    [HttpPost("{id}/combat/next")]
    public async Task<IActionResult> AdvanceCombat(string id, CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para avançar o combate." });
        if (identity.Role != "Mestre") return Forbid();
        var result = store.AdvanceCombat(id, identity);
        if (!result.Success) return BadRequest(new { error = result.Error });
        await NotifySessionStateChanged(id, identity, "combat", cancellationToken);
        return Ok(result.Encounter);
    }

    [HttpPut("{id}/combat/initiative")]
    public async Task<IActionResult> SetCombatInitiative(
        string id,
        SetCombatInitiativeRequest request,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para alterar a iniciativa." });
        if (identity.Role != "Mestre") return Forbid();
        var result = store.SetCombatInitiative(id, identity, request);
        if (!result.Success) return BadRequest(new { error = result.Error });
        await NotifySessionStateChanged(id, identity, "combat", cancellationToken);
        return Ok(result.Encounter);
    }

    [HttpDelete("{id}/combat")]
    public async Task<IActionResult> EndCombat(string id, CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para encerrar o combate." });
        if (identity.Role != "Mestre") return Forbid();
        var result = store.EndCombat(id, identity);
        if (!result.Success) return BadRequest(new { error = result.Error });
        await NotifySessionStateChanged(id, identity, "combat", cancellationToken);
        return NoContent();
    }

    [HttpPost("{id}/fog/reveals")]
    public async Task<IActionResult> SetFogReveal(
        string id,
        FogRevealMutationRequest request,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para editar a fog." });
        if (identity.Role != "Mestre") return Forbid();
        var result = store.SetFogReveal(id, identity, request);
        if (!result.Success) return BadRequest(new { error = result.Error });
        await NotifySessionStateChanged(id, identity, "fog", cancellationToken);
        return Ok(result.Reveals);
    }

    [HttpPost("{id}/fog/settings")]
    public async Task<IActionResult> SetFogSettings(
        string id,
        FogSettingsMutationRequest request,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para editar a fog." });
        var result = store.SetFogSettings(id, identity, request);
        if (!result.Success) return BadRequest(new { error = result.Error });
        await NotifySessionStateChanged(id, identity, "fog", cancellationToken);
        return Ok(new { fogEnabled = request.Enabled });
    }

    [HttpPost("{id}/map/grid")]
    public IActionResult SetGrid(string id, SetGridActiveRequest request)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para mudar a grade." });
        var result = store.SetGrid(id, identity, request);
        return result.Success
            ? Ok(new { gridActive = result.GridActive, gridCellSize = result.GridCellSize })
            : StatusCode(StatusCodes.Status403Forbidden, new { error = result.Error });
    }

    [HttpPost("{id}/map/pings")]
    public IActionResult CreatePing(string id, CreateMapPingRequest request)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para criar um ping." });
        var result = store.CreatePing(id, identity, request);
        return result.Success ? Ok(result.Result) : BadRequest(new { error = result.Error });
    }

    [HttpDelete("{id}/map/pings/{pingId}")]
    public IActionResult RemovePing(string id, string pingId)
    {
        var identity = CurrentIdentity();
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para remover pings." });
        var result = store.RemovePing(id, pingId, identity);
        if (result.Success) return NoContent();
        if (result.Error == "Você só pode remover seus próprios pings.") return Forbid();
        return NotFound(new { error = result.Error });
    }

    private CampaignIdentity? CurrentIdentity()
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        return store.Resolve(authorization[7..].Trim());
    }

    private async Task NotifySessionStateChanged(
        string campaignId,
        CampaignIdentity identity,
        string area,
        CancellationToken cancellationToken)
    {
        var members = store.GetMembers(campaignId, identity) ?? [];
        await realtimeHub.NotifyAsync(
            campaignId,
            members.Select(member => member.Id),
            new { type = "session-state-changed", area },
            cancellationToken);
    }

    private string? CurrentAccountId()
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        return accounts.Resolve(authorization[7..].Trim())?.AccountId;
    }
}
