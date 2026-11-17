using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/campaigns/{campaignId}/documents/notes")]
public sealed class CampaignNotebookController(
    CampaignAccessStore accessStore,
    CampaignNotebookStore notebookStore,
    CampaignDocumentsRealtimeHub realtimeHub) : ControllerBase
{
    [HttpGet]
    public IActionResult List(string campaignId, [FromQuery] string folder = "mine")
    {
        var identity = CurrentIdentity(campaignId);
        return identity is null
            ? Unauthorized(new { error = "Entre na campanha para acessar o caderno." })
            : Ok(notebookStore.List(campaignId, identity, folder));
    }

    [HttpPost]
    [RequestSizeLimit(2 * 1024 * 1024)]
    public IActionResult Create(string campaignId, CreateCampaignNotebookDocumentRequest request)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para criar um documento." });
        var result = notebookStore.Create(campaignId, identity, request);
        return result.Success ? Created($"/api/campaigns/{campaignId}/documents/notes/{result.Document!.Id}", result.Document)
            : BadRequest(new { error = result.Error });
    }

    [HttpGet("{documentId}")]
    public IActionResult Get(string campaignId, string documentId)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para abrir este documento." });
        var document = notebookStore.Get(campaignId, documentId, identity);
        return document is null ? NotFound(new { error = "Documento não encontrado." }) : Ok(document);
    }

    [HttpPut("{documentId}")]
    [RequestSizeLimit(2 * 1024 * 1024)]
    public IActionResult Update(string campaignId, string documentId, UpdateCampaignNotebookDocumentRequest request)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para salvar este documento." });
        var result = notebookStore.Update(campaignId, documentId, identity, request);
        if (result.Success) return Ok(result.Document);
        if (result.Error == "Este documento está em modo somente leitura.") return StatusCode(StatusCodes.Status403Forbidden, new { error = result.Error });
        return BadRequest(new { error = result.Error });
    }

    [HttpPost("{documentId}/deliver")]
    public async Task<IActionResult> Deliver(
        string campaignId,
        string documentId,
        DeliverCampaignNotebookDocumentRequest request,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para entregar documentos." });
        if (identity.Role != "Mestre") return Forbid();

        var members = accessStore.GetMembers(campaignId, identity);
        if (members is null) return NotFound(new { error = "Campanha não encontrada." });
        var result = notebookStore.Deliver(campaignId, documentId, identity, request.Recipients, request.IsReadOnly, members);
        if (!result.Success) return BadRequest(new { error = result.Error });

        var recipients = request.Recipients.Contains("all", StringComparer.Ordinal)
            ? members.Where(member => member.Role == "Jogador").Select(member => member.Id)
            : request.Recipients;
        await realtimeHub.NotifyAsync(campaignId, recipients, new CampaignNotebookNotificationDto(
            "handout-delivered", result.Document!.Id, result.Document.Title,
            result.Document.ThemeTemplate, identity.DisplayName, result.Document.IsReadOnly), cancellationToken);
        return Ok(result.Document);
    }

    [HttpPost("{documentId}/comments")]
    public IActionResult AddComment(string campaignId, string documentId, AddCampaignNotebookCommentRequest request)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para comentar." });
        var result = notebookStore.AddComment(campaignId, documentId, identity, request);
        return result.Success ? Ok(result.Comment) : BadRequest(new { error = result.Error });
    }

    [HttpDelete("{documentId}")]
    public IActionResult Delete(string campaignId, string documentId)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para remover documentos." });
        return notebookStore.Delete(campaignId, documentId, identity) ? NoContent() : NotFound();
    }

    private CampaignIdentity? CurrentIdentity(string campaignId)
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        var identity = accessStore.Resolve(authorization[7..].Trim());
        return identity?.CampaignId == campaignId ? identity : null;
    }
}

[ApiController]
[Route("api/campaigns/{campaignId}/documents/notifications-ticket")]
public sealed class CampaignDocumentsRealtimeController(
    CampaignAccessStore accessStore,
    CampaignDocumentsRealtimeHub realtimeHub) : ControllerBase
{
    [HttpPost]
    public IActionResult CreateTicket(string campaignId)
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
            return Unauthorized(new { error = "Entre na campanha para ativar notificações." });
        var identity = accessStore.Resolve(authorization[7..].Trim());
        if (identity?.CampaignId != campaignId) return Unauthorized();
        var ticket = realtimeHub.CreateTicket(identity);
        return Ok(new { ticket = ticket.Ticket, expiresAt = ticket.ExpiresAt });
    }
}
