using System.Collections.Concurrent;
using System.Net.WebSockets;
using System.Text;
using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class VoiceSignalingHub(ILogger<VoiceSignalingHub> logger, CampaignAccessStore accessStore)
{
    private const int MaxParticipantsPerRoom = 12;
    private const int MaxMessageBytes = 256 * 1024;
    private readonly ConcurrentDictionary<string, ConcurrentDictionary<string, VoicePeer>> _rooms = new();

    public async Task HandleAsync(HttpContext context)
    {
        var ticket = context.Request.Query["ticket"].ToString();
        var identity = accessStore.ConsumeVoiceTicket(ticket);
        if (identity is null)
        {
            context.Response.StatusCode = StatusCodes.Status401Unauthorized;
            return;
        }
        if (!context.WebSockets.IsWebSocketRequest)
        {
            context.Response.StatusCode = StatusCodes.Status400BadRequest;
            return;
        }

        using var socket = await context.WebSockets.AcceptWebSocketAsync();
        VoicePeer? peer = null;
        try
        {
            while (socket.State == WebSocketState.Open && !context.RequestAborted.IsCancellationRequested)
            {
                var payload = await ReceiveAsync(socket, context.RequestAborted);
                if (payload is null) break;

                using var document = JsonDocument.Parse(payload);
                var root = document.RootElement;
                var type = ReadString(root, "type");
                if (peer is null)
                {
                    if (type != "join")
                    {
                        await SendAsync(socket, new { type = "error", message = "Entre na sala de voz primeiro." }, context.RequestAborted);
                        continue;
                    }
                    peer = await JoinAsync(socket, root, identity, context.RequestAborted);
                    continue;
                }

                if (type == "leave") break;
                if (type is "offer" or "answer" or "ice-candidate" or "mute")
                    await RelayAsync(peer, root, type, context.RequestAborted);
            }
        }
        catch (OperationCanceledException) when (context.RequestAborted.IsCancellationRequested)
        {
        }
        catch (WebSocketException)
        {
        }
        catch (JsonException error)
        {
            logger.LogDebug(error, "Voz: mensagem WebSocket inválida.");
        }
        finally
        {
            if (peer is not null) await LeaveAsync(peer, CancellationToken.None);
            if (socket.State == WebSocketState.Open)
            {
                try { await socket.CloseAsync(WebSocketCloseStatus.NormalClosure, "", CancellationToken.None); }
                catch (WebSocketException) { }
            }
        }
    }

    private async Task<VoicePeer?> JoinAsync(WebSocket socket, JsonElement message, CampaignIdentity identity, CancellationToken cancellationToken)
    {
        var roomId = identity.CampaignId;

        var room = _rooms.GetOrAdd(roomId, _ => new ConcurrentDictionary<string, VoicePeer>());
        if (room.Count >= MaxParticipantsPerRoom)
        {
            await SendAsync(socket, new { type = "error", message = "A sala de voz atingiu o limite de participantes." }, cancellationToken);
            return null;
        }

        var id = Guid.NewGuid().ToString("N")[..10];
        var name = identity.DisplayName;

        var peer = new VoicePeer(id, name, roomId, socket, identity.ParticipantId);
        var existing = room.Values.Select(item => new
        {
            id = item.Id,
            name = item.Name,
            participantId = item.ParticipantId,
        }).ToArray();
        if (!room.TryAdd(id, peer))
        {
            await SendAsync(socket, new { type = "error", message = "Não consegui entrar na sala de voz." }, cancellationToken);
            return null;
        }

        await peer.SendAsync(new
        {
            type = "room-joined",
            id,
            roomId,
            participantId = peer.ParticipantId,
            participants = existing,
        }, cancellationToken);
        await BroadcastAsync(room.Values.Where(item => item.Id != id), new
        {
            type = "peer-joined",
            id,
            name,
            participantId = peer.ParticipantId,
        }, cancellationToken);
        logger.LogInformation("Participante {Name} entrou na sala de voz {RoomId}.", name, roomId);
        return peer;
    }

    private async Task RelayAsync(VoicePeer source, JsonElement message, string type, CancellationToken cancellationToken)
    {
        if (!_rooms.TryGetValue(source.RoomId, out var room)) return;
        var targetId = ReadString(message, "target");
        if (string.IsNullOrWhiteSpace(targetId) || !room.TryGetValue(targetId, out var target)) return;

        var forwarded = new Dictionary<string, object?>
        {
            ["type"] = type,
            ["from"] = source.Id,
            ["name"] = source.Name,
            ["participantId"] = source.ParticipantId,
        };
        foreach (var property in message.EnumerateObject())
        {
            if (property.Name is "type" or "target" or "roomId" or "name") continue;
            forwarded[property.Name] = property.Value.Clone();
        }
        await target.SendAsync(forwarded, cancellationToken);
    }

    private async Task LeaveAsync(VoicePeer peer, CancellationToken cancellationToken)
    {
        if (!_rooms.TryGetValue(peer.RoomId, out var room) || !room.TryRemove(peer.Id, out _)) return;
        await BroadcastAsync(room.Values, new { type = "peer-left", id = peer.Id }, cancellationToken);
        if (room.IsEmpty) _rooms.TryRemove(peer.RoomId, out _);
        logger.LogInformation("Participante {Name} saiu da sala de voz {RoomId}.", peer.Name, peer.RoomId);
    }

    private static async Task BroadcastAsync(IEnumerable<VoicePeer> peers, object message, CancellationToken cancellationToken)
    {
        await Task.WhenAll(peers.Select(async peer =>
        {
            try { await peer.SendAsync(message, cancellationToken); }
            catch (WebSocketException) { }
            catch (OperationCanceledException) { }
        }));
    }

    private static async Task<byte[]?> ReceiveAsync(WebSocket socket, CancellationToken cancellationToken)
    {
        var buffer = new byte[16 * 1024];
        using var message = new MemoryStream();
        WebSocketReceiveResult result;
        do
        {
            result = await socket.ReceiveAsync(new ArraySegment<byte>(buffer), cancellationToken);
            if (result.MessageType == WebSocketMessageType.Close) return null;
            if (result.MessageType != WebSocketMessageType.Text) return null;
            if (message.Length + result.Count > MaxMessageBytes)
                throw new WebSocketException("A mensagem da sala excedeu o limite.");
            message.Write(buffer, 0, result.Count);
        } while (!result.EndOfMessage);
        return message.ToArray();
    }

    private static Task SendAsync(WebSocket socket, object message, CancellationToken cancellationToken) =>
        VoicePeer.SendSocketAsync(socket, message, cancellationToken);

    private static string ReadString(JsonElement element, string property) =>
        element.TryGetProperty(property, out var value) && value.ValueKind == JsonValueKind.String
            ? value.GetString() ?? string.Empty
            : string.Empty;

    private sealed class VoicePeer(
        string id,
        string name,
        string roomId,
        WebSocket socket,
        string participantId)
    {
        private readonly SemaphoreSlim _sendLock = new(1, 1);
        public string Id { get; } = id;
        public string Name { get; } = name;
        public string RoomId { get; } = roomId;
        public string ParticipantId { get; } = participantId;

        public async Task SendAsync(object message, CancellationToken cancellationToken)
        {
            await _sendLock.WaitAsync(cancellationToken);
            try { await SendSocketAsync(socket, message, cancellationToken); }
            finally { _sendLock.Release(); }
        }

        public static async Task SendSocketAsync(WebSocket target, object message, CancellationToken cancellationToken)
        {
            if (target.State != WebSocketState.Open) return;
            var bytes = Encoding.UTF8.GetBytes(JsonSerializer.Serialize(message));
            await target.SendAsync(new ArraySegment<byte>(bytes), WebSocketMessageType.Text, true, cancellationToken);
        }
    }
}
