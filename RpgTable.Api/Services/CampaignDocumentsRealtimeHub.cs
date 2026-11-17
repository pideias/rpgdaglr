using System.Collections.Concurrent;
using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

/// <summary>One-use ticket based WebSocket fanout for handout notifications.</summary>
public sealed class CampaignDocumentsRealtimeHub
{
    private static readonly TimeSpan TicketLifetime = TimeSpan.FromMinutes(2);
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private readonly ConcurrentDictionary<string, TicketEntry> _tickets = new();
    private readonly ConcurrentDictionary<string, ConcurrentDictionary<string, ClientConnection>> _clients = new();

    public (string Ticket, DateTimeOffset ExpiresAt) CreateTicket(CampaignIdentity identity)
    {
        var ticket = Convert.ToHexString(System.Security.Cryptography.RandomNumberGenerator.GetBytes(32));
        var expires = DateTimeOffset.UtcNow.Add(TicketLifetime);
        _tickets[ticket] = new TicketEntry(identity, expires);
        return (ticket, expires);
    }

    public async Task HandleAsync(HttpContext context)
    {
        if (!context.WebSockets.IsWebSocketRequest)
        {
            context.Response.StatusCode = StatusCodes.Status400BadRequest;
            return;
        }

        var ticketText = context.Request.Query["ticket"].ToString();
        if (string.IsNullOrWhiteSpace(ticketText) || !_tickets.TryRemove(ticketText, out var ticket) ||
            ticket.ExpiresAt <= DateTimeOffset.UtcNow)
        {
            context.Response.StatusCode = StatusCodes.Status401Unauthorized;
            return;
        }

        using var socket = await context.WebSockets.AcceptWebSocketAsync();
        var key = ClientKey(ticket.Identity.CampaignId, ticket.Identity.ParticipantId);
        var clientId = Guid.NewGuid().ToString("N");
        var connection = new ClientConnection(socket);
        var group = _clients.GetOrAdd(key, _ => new ConcurrentDictionary<string, ClientConnection>());
        group[clientId] = connection;
        var buffer = new byte[1024];

        try
        {
            while (socket.State == WebSocketState.Open && !context.RequestAborted.IsCancellationRequested)
            {
                var result = await socket.ReceiveAsync(buffer, context.RequestAborted);
                if (result.MessageType == WebSocketMessageType.Close)
                {
                    await socket.CloseAsync(WebSocketCloseStatus.NormalClosure, "", CancellationToken.None);
                    break;
                }
            }
        }
        catch (OperationCanceledException) { }
        catch (WebSocketException) { }
        finally
        {
            group.TryRemove(clientId, out _);
            if (group.IsEmpty) _clients.TryRemove(key, out _);
        }
    }

    public async Task NotifyAsync(
        string campaignId,
        IEnumerable<string> participantIds,
        object notification,
        CancellationToken cancellationToken = default)
    {
        var bytes = JsonSerializer.SerializeToUtf8Bytes(notification, JsonOptions);
        foreach (var participantId in participantIds.Distinct(StringComparer.Ordinal))
        {
            if (!_clients.TryGetValue(ClientKey(campaignId, participantId), out var group)) continue;
            foreach (var client in group.Values)
            {
                if (client.Socket.State != WebSocketState.Open) continue;
                await client.Gate.WaitAsync(cancellationToken);
                try
                {
                    if (client.Socket.State == WebSocketState.Open)
                        await client.Socket.SendAsync(bytes, WebSocketMessageType.Text, true, cancellationToken);
                }
                catch (WebSocketException) { }
                finally { client.Gate.Release(); }
            }
        }
    }

    private static string ClientKey(string campaignId, string participantId) => $"{campaignId}:{participantId}";

    private sealed record TicketEntry(CampaignIdentity Identity, DateTimeOffset ExpiresAt);

    private sealed class ClientConnection(WebSocket socket)
    {
        public WebSocket Socket { get; } = socket;
        public SemaphoreSlim Gate { get; } = new(1, 1);
    }
}
