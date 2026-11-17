using Microsoft.AspNetCore.Mvc;
using RpgTable.Api.Models;
using RpgTable.Api.Services;

namespace RpgTable.Api.Controllers;

[ApiController]
[Route("api/campaigns/{campaignId}/documents")]
public sealed class CampaignDocumentsController(
    CampaignAccessStore accessStore,
    CampaignDocumentsStore documentsStore,
    CampaignDocumentsRealtimeHub realtimeHub) : ControllerBase
{
    [HttpGet]
    public IActionResult List(string campaignId)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para acessar os documentos." });
        return Ok(documentsStore.List(campaignId, identity));
    }

    [HttpPost]
    [RequestSizeLimit(26 * 1024 * 1024)]
    public async Task<IActionResult> Upload(
        string campaignId,
        [FromForm] IFormFile? file,
        [FromForm] string? title,
        [FromForm] string? assignedTo,
        CancellationToken cancellationToken)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para enviar documentos." });
        if (identity.Role != "Mestre") return Forbid();
        if (file is null || file.Length == 0) return BadRequest(new { error = "Selecione um arquivo PDF." });
        if (file.Length > 25 * 1024 * 1024) return BadRequest(new { error = "O PDF pode ter até 25 MB." });
        if (!string.Equals(Path.GetExtension(file.FileName), ".pdf", StringComparison.OrdinalIgnoreCase))
            return BadRequest(new { error = "Envie um arquivo com extensão .pdf." });

        var members = accessStore.GetMembers(campaignId, identity);
        if (members is null) return NotFound(new { error = "Campanha não encontrada." });
        var recipientId = assignedTo?.Trim() ?? string.Empty;
        var recipient = recipientId switch
        {
            "all" => new CampaignMemberDto("all", "Todos os jogadores", "Jogador"),
            "master" => new CampaignMemberDto("master", "Rascunho do mestre", "Mestre"),
            _ => members.FirstOrDefault(member => member.Id == recipientId && member.Role == "Jogador"),
        };
        if (recipient is null) return BadRequest(new { error = "Escolha um jogador desta campanha para receber o PDF." });

        await using var upload = new MemoryStream();
        await file.CopyToAsync(upload, cancellationToken);
        var bytes = upload.ToArray();
        if (bytes.Length < 5 || !bytes.AsSpan(0, 5).SequenceEqual("%PDF-"u8))
            return BadRequest(new { error = "O arquivo selecionado não parece ser um PDF válido." });

        await using var content = new MemoryStream(bytes, writable: false);
        var result = documentsStore.Add(campaignId, identity, recipient,
            title ?? string.Empty, file.FileName, bytes.LongLength, content);
        if (!result.Success) return BadRequest(new { error = result.Error });
        IEnumerable<string> recipients = recipientId switch
        {
            "all" => members.Where(member => member.Role == "Jogador").Select(member => member.Id),
            "master" => Array.Empty<string>(),
            _ => [recipientId],
        };
        await realtimeHub.NotifyAsync(campaignId, recipients, new
        {
            type = "handout-delivered",
            documentId = result.Document!.Id,
            title = result.Document.Title,
            themeTemplate = "archive",
            createdBy = identity.DisplayName,
            isReadOnly = true,
            isPdf = true,
        }, cancellationToken);
        return Created($"/api/campaigns/{campaignId}/documents/{result.Document!.Id}/file", result.Document);
    }

    [HttpGet("{documentId}/file")]
    public IActionResult Download(string campaignId, string documentId)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para baixar documentos." });
        var document = documentsStore.Find(campaignId, documentId);
        if (document is null) return NotFound(new { error = "Documento não encontrado." });
        if (identity.Role != "Mestre" && document.AssignedTo != "all" && document.AssignedTo != identity.ParticipantId)
            return NotFound(new { error = "Documento não encontrado." });
        var path = documentsStore.GetFilePath(campaignId, documentId);
        return path is null ? NotFound(new { error = "Arquivo PDF não encontrado." })
            : PhysicalFile(path, "application/pdf", document.FileName, enableRangeProcessing: true);
    }

    [HttpDelete("{documentId}")]
    public IActionResult Delete(string campaignId, string documentId)
    {
        var identity = CurrentIdentity(campaignId);
        if (identity is null) return Unauthorized(new { error = "Entre na campanha para remover documentos." });
        if (identity.Role != "Mestre") return Forbid();
        return documentsStore.Delete(campaignId, documentId) ? NoContent() : NotFound();
    }

    private CampaignIdentity? CurrentIdentity(string campaignId)
    {
        var authorization = Request.Headers.Authorization.ToString();
        if (!authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return null;
        var identity = accessStore.Resolve(authorization[7..].Trim());
        return identity?.CampaignId == campaignId ? identity : null;
    }
}
