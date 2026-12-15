using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Text.Json;
using System.Globalization;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class CampaignAccessStore
{
    private const int PasswordIterations = 210_000;
    private const int MaxSheetFieldsPerCharacter = 1_000;
    private static readonly TimeSpan MaxPlaytimeHeartbeatGap = TimeSpan.FromSeconds(60);
    private static readonly TimeSpan TemporaryPingLifetime = TimeSpan.FromSeconds(5);
    private static readonly char[] InviteAlphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".ToCharArray();
    private static readonly HashSet<string> BoardTextFonts = new(StringComparer.Ordinal)
    {
        "Arial", "Georgia", "Courier New", "Trebuchet MS", "Verdana",
    };
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private readonly object _gate = new();
    private readonly string _storagePath;
    private readonly HomeDiceCharacterStore _accountCharacters;
    private readonly List<CampaignRecord> _campaigns;
    private readonly Dictionary<string, VoiceTicketRecord> _voiceTickets = new();

    public CampaignAccessStore(
        IWebHostEnvironment environment,
        IConfiguration configuration,
        HomeDiceCharacterStore accountCharacters)
    {
        _accountCharacters = accountCharacters;
        var configuredDirectory = configuration["Campaigns:StorageDirectory"];
        var directory = string.IsNullOrWhiteSpace(configuredDirectory)
            ? Path.Combine(environment.ContentRootPath, "App_Data", "campaigns")
            : Path.GetFullPath(configuredDirectory);
        Directory.CreateDirectory(directory);
        _storagePath = Path.Combine(directory, "campaigns.json");
        _campaigns = ReadCampaigns();
    }

    public (bool Success, string? Error, CampaignAccessDto? Access) Create(
        CreateCampaignRequest request, string? accountId = null)
    {
        var name = Clean(request.Name, 100);
        var masterName = Clean(request.MasterName, 60);
        if (name.Length < 2) return (false, "O nome da campanha precisa ter pelo menos 2 caracteres.", null);
        if (masterName.Length < 2) return (false, "O nome do mestre precisa ter pelo menos 2 caracteres.", null);
        if (request.Password is null || request.Password.Length is < 8 or > 128)
            return (false, "A senha do mestre deve ter entre 8 e 128 caracteres.", null);
        string? systemDefinition = null;
        if (!string.IsNullOrWhiteSpace(request.SystemDefinition))
        {
            if (request.SystemDefinition.Length > 200_000)
                return (false, "A definição do Sindicato é grande demais.", null);
            try
            {
                using var definition = JsonDocument.Parse(request.SystemDefinition);
                if (definition.RootElement.ValueKind != JsonValueKind.Object ||
                    !definition.RootElement.TryGetProperty("attributes", out var attributes) ||
                    attributes.ValueKind != JsonValueKind.Array)
                    return (false, "A definição do sistema do Sindicato não contém atributos válidos.", null);
                systemDefinition = JsonSerializer.Serialize(definition.RootElement, JsonOptions);
            }
            catch (JsonException)
            {
                return (false, "A definição do Sindicato não é JSON válido.", null);
            }
        }

        lock (_gate)
        {
            var salt = RandomNumberGenerator.GetBytes(16);
            var campaign = new CampaignRecord
            {
                Id = Guid.NewGuid().ToString("N"),
                Name = name,
                GameSystem = Clean(request.GameSystem, 80) is { Length: > 0 } system ? system : "D&D 5e",
                SystemDefinition = systemDefinition,
                InviteCode = CreateInviteCode(),
                PasswordSalt = Convert.ToBase64String(salt),
                PasswordHash = HashPassword(request.Password, salt),
                CreatedAt = DateTimeOffset.UtcNow,
                Members =
                [
                    new MemberRecord
                    {
                        Id = Guid.NewGuid().ToString("N"),
                        DisplayName = masterName,
                        Role = "Mestre",
                        AccountId = accountId,
                        JoinedAt = DateTimeOffset.UtcNow,
                    },
                ],
                Activity =
                [
                    new ActivityDto(Guid.NewGuid().ToString("N"), "A campanha foi criada", "agora", "spark"),
                ],
            };

            var token = IssueToken(campaign, campaign.Members[0]);
            _campaigns.Add(campaign);
            Persist();
            return (true, null, ToAccess(campaign, campaign.Members[0], token));
        }
    }

    public (bool Success, string? Error, CampaignAccessDto? Access) Join(
        JoinCampaignRequest request, string? accountId = null)
    {
        var inviteCode = Clean(request.InviteCode, 12).ToUpperInvariant();
        var playerName = Clean(request.PlayerName, 60);
        if (inviteCode.Length < 6) return (false, "Digite o código de convite da campanha.", null);
        if (playerName.Length < 2) return (false, "O nome do jogador precisa ter pelo menos 2 caracteres.", null);

        lock (_gate)
        {
            var campaign = _campaigns.FirstOrDefault(item =>
                string.Equals(item.InviteCode, inviteCode, StringComparison.OrdinalIgnoreCase));
            if (campaign is null) return (false, "Não encontrei uma campanha com esse código.", null);
            if (!string.IsNullOrWhiteSpace(accountId))
            {
                var existingMember = campaign.Members.FirstOrDefault(member => member.AccountId == accountId);
                if (existingMember is not null)
                {
                    var existingToken = IssueToken(campaign, existingMember);
                    Persist();
                    return (true, null, ToAccess(campaign, existingMember, existingToken));
                }
            }
            if (campaign.Members.Any(member => string.Equals(member.DisplayName, playerName, StringComparison.OrdinalIgnoreCase)))
                return (false, "Esse nome já está sendo usado nesta campanha. Escolha outro.", null);
            if (campaign.Members.Count >= 32) return (false, "A campanha já atingiu o limite de 32 participantes.", null);

            var member = new MemberRecord
            {
                Id = Guid.NewGuid().ToString("N"),
                DisplayName = playerName,
                Role = "Jogador",
                AccountId = accountId,
                JoinedAt = DateTimeOffset.UtcNow,
            };
            var token = IssueToken(campaign, member);
            campaign.Members.Add(member);
            AddActivity(campaign, $"{playerName} entrou na campanha", "person");
            Persist();
            return (true, null, ToAccess(campaign, member, token));
        }
    }

    public (bool Success, string? Error, CampaignAccessDto? Access) LoginMaster(
        MasterCampaignLoginRequest request, string? accountId = null)
    {
        var inviteCode = Clean(request.InviteCode, 12).ToUpperInvariant();
        lock (_gate)
        {
            var campaign = _campaigns.FirstOrDefault(item =>
                string.Equals(item.InviteCode, inviteCode, StringComparison.OrdinalIgnoreCase));
            if (campaign is null) return (false, "Código ou senha inválidos.", null);

            var master = campaign.Members.FirstOrDefault(member => member.Role == "Mestre");
            if (master is null || !VerifyPassword(request.Password, campaign.PasswordSalt, campaign.PasswordHash))
                return (false, "Código ou senha inválidos.", null);

            if (!string.IsNullOrWhiteSpace(accountId)) master.AccountId = accountId;
            var token = IssueToken(campaign, master);
            Persist();
            return (true, null, ToAccess(campaign, master, token));
        }
    }

    public IReadOnlyList<CampaignAccessDto> GetAccountCampaigns(string accountId)
    {
        lock (_gate)
        {
            var result = new List<CampaignAccessDto>();
            var now = DateTimeOffset.UtcNow;
            var changed = false;
            foreach (var campaign in _campaigns.OrderByDescending(item => item.CreatedAt))
            {
                var member = campaign.Members.FirstOrDefault(item => item.AccountId == accountId);
                if (member is null) continue;
                changed |= FinalizeStalePlaytime(member, now);
                var token = IssueToken(campaign, member);
                result.Add(ToAccess(campaign, member, token));
            }
            if (result.Count > 0 || changed) Persist();
            return result;
        }
    }

    public IReadOnlyList<CampaignPlaytimeDto> GetAccountPlaytimes(string accountId)
    {
        lock (_gate)
        {
            var now = DateTimeOffset.UtcNow;
            var changed = false;
            var playtimes = new List<CampaignPlaytimeDto>();
            foreach (var campaign in _campaigns)
            {
                var member = campaign.Members.FirstOrDefault(item => item.AccountId == accountId);
                if (member is null) continue;
                changed |= FinalizeStalePlaytime(member, now);
                playtimes.Add(new CampaignPlaytimeDto(
                    campaign.Id,
                    member.PlayedSeconds + CurrentPlaytimeSeconds(member, now)));
            }
            if (changed) Persist();
            return playtimes;
        }
    }

    public (bool Success, string? Error, long PlayedSeconds) TrackPlaytime(
        string campaignId,
        CampaignIdentity identity,
        string eventName)
    {
        var normalizedEvent = Clean(eventName, 16).ToLowerInvariant();
        if (normalizedEvent is not ("start" or "heartbeat" or "stop"))
            return (false, "Evento de tempo de jogo inválido.", 0);

        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null)
                return (false, "Campanha não encontrada para este participante.", 0);
            var member = campaign.Members.FirstOrDefault(item => item.Id == identity.ParticipantId);
            if (member is null)
                return (false, "Participante não encontrado na campanha.", 0);
            var now = DateTimeOffset.UtcNow;
            var changed = false;

            if (member.PlaytimeLastHeartbeatAt is { } lastHeartbeat)
            {
                var elapsed = now - lastHeartbeat;
                var bounded = elapsed < TimeSpan.Zero
                    ? TimeSpan.Zero
                    : elapsed > MaxPlaytimeHeartbeatGap
                        ? MaxPlaytimeHeartbeatGap
                        : elapsed;
                member.PlayedSeconds += (long)bounded.TotalSeconds;
                member.PlaytimeLastHeartbeatAt = null;
                changed = true;
            }

            if (normalizedEvent != "stop")
            {
                member.PlaytimeLastHeartbeatAt = now;
                changed = true;
            }

            if (changed) Persist();
            return (true, null, member.PlayedSeconds);
        }
    }

    private static bool FinalizeStalePlaytime(MemberRecord member, DateTimeOffset now)
    {
        if (member.PlaytimeLastHeartbeatAt is not { } lastHeartbeat ||
            now - lastHeartbeat <= MaxPlaytimeHeartbeatGap)
            return false;

        member.PlayedSeconds += (long)MaxPlaytimeHeartbeatGap.TotalSeconds;
        member.PlaytimeLastHeartbeatAt = null;
        return true;
    }

    private static long CurrentPlaytimeSeconds(MemberRecord member, DateTimeOffset now)
    {
        if (member.PlaytimeLastHeartbeatAt is not { } lastHeartbeat) return 0;
        var elapsed = now - lastHeartbeat;
        if (elapsed < TimeSpan.Zero) return 0;
        return (long)Math.Min(elapsed.TotalSeconds, MaxPlaytimeHeartbeatGap.TotalSeconds);
    }

    public CampaignIdentity? Resolve(string? token)
    {
        if (string.IsNullOrWhiteSpace(token) || token.Length > 256) return null;
        var tokenHash = HashToken(token);
        lock (_gate)
        {
            foreach (var campaign in _campaigns)
            {
                var access = campaign.Tokens.FirstOrDefault(item =>
                    item.ExpiresAt > DateTimeOffset.UtcNow &&
                    CryptographicOperations.FixedTimeEquals(
                        Convert.FromHexString(item.TokenHash),
                        Convert.FromHexString(tokenHash)));
                if (access is null) continue;
                var member = campaign.Members.FirstOrDefault(item => item.Id == access.MemberId);
                if (member is null) return null;
                return new CampaignIdentity(campaign.Id, campaign.Name, campaign.InviteCode,
                    member.Id, member.DisplayName, member.Role, member.AccountId);
            }
            return null;
        }
    }

    public bool Revoke(string? token, string campaignId)
    {
        if (string.IsNullOrWhiteSpace(token) || token.Length > 256) return false;
        var tokenHash = HashToken(token);
        lock (_gate)
        {
            var campaign = _campaigns.FirstOrDefault(item => item.Id == campaignId);
            if (campaign is null) return false;
            var removed = campaign.Tokens.RemoveAll(item => string.Equals(item.TokenHash, tokenHash, StringComparison.Ordinal)) > 0;
            if (removed) Persist();
            return removed;
        }
    }

    public CampaignSummaryDto? GetSummary(string campaignId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var campaign = _campaigns.FirstOrDefault(item => item.Id == campaignId && item.Id == identity.CampaignId);
            if (campaign is null) return null;
            var member = campaign.Members.FirstOrDefault(item => item.Id == identity.ParticipantId);
            if (member is null) return null;
            if (RemoveExpiredPings(campaign)) Persist();
            return new CampaignSummaryDto(campaign.Id, campaign.Name, campaign.InviteCode,
                member.Id, member.DisplayName, member.Role, campaign.Members.Count);
        }
    }

    public IReadOnlyList<CampaignMemberDto>? GetMembers(string campaignId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            return campaign?.Members.Select(member =>
                new CampaignMemberDto(member.Id, member.DisplayName, member.Role)).ToArray();
        }
    }

    public bool IsPlayer(string campaignId, string participantId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            return campaign?.Members.Any(member => member.Id == participantId && member.Role == "Jogador") == true;
        }
    }

    public VoiceTicketDto? CreateVoiceTicket(string campaignId, string bearerToken)
    {
        var identity = Resolve(bearerToken);
        if (identity is null || identity.CampaignId != campaignId) return null;
        var ticket = Convert.ToBase64String(RandomNumberGenerator.GetBytes(24))
            .TrimEnd('=').Replace('+', '-').Replace('/', '_');
        lock (_gate)
        {
            _voiceTickets[ticket] = new VoiceTicketRecord(identity, DateTimeOffset.UtcNow.AddMinutes(1));
        }
        return new VoiceTicketDto(ticket, identity.CampaignId, identity.DisplayName, identity.Role);
    }

    public CampaignIdentity? ConsumeVoiceTicket(string ticket)
    {
        if (string.IsNullOrWhiteSpace(ticket) || ticket.Length > 128) return null;
        lock (_gate)
        {
            foreach (var expired in _voiceTickets.Where(item => item.Value.ExpiresAt <= DateTimeOffset.UtcNow).Select(item => item.Key).ToArray())
                _voiceTickets.Remove(expired);
            if (!_voiceTickets.Remove(ticket, out var record) || record.ExpiresAt <= DateTimeOffset.UtcNow) return null;
            return record.Identity;
        }
    }

    public SessionDto? GetSession(string campaignId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return null;
            var member = campaign.Members.FirstOrDefault(item => item.Id == identity.ParticipantId);
            if (member is null) return null;
            if (RemoveExpiredPings(campaign)) Persist();

            var isMaster = member.Role == "Mestre";
            var visibleCharacters = campaign.Characters.Select(character =>
            {
                var canView = isMaster || character.VisibleToPlayers ||
                    string.Equals(character.Player, member.DisplayName, StringComparison.OrdinalIgnoreCase);
                return character with
                {
                    SheetFields = canView ? character.SheetFields : null,
                    CanViewSheet = canView,
                };
            }).ToArray();
            var visibleBoardTexts = campaign.BoardTexts
                .Where(text => !text.IsHidden || isMaster || text.AuthorId == member.Id)
                .ToArray();

            return new SessionDto(campaign.Id, campaign.Name, campaign.InviteCode, campaign.GameSystem,
                campaign.Members.Count, visibleCharacters, campaign.Activity.ToArray(),
                campaign.Pings.ToArray(), campaign.GridActive, campaign.GridCellSize,
                isMaster ? campaign.FogReveals.ToArray() : campaign.FogReveals
                    .Where(reveal => string.IsNullOrEmpty(reveal.ParticipantId) ||
                        reveal.ParticipantId == member.Id).ToArray(),
                campaign.SystemDefinition, DateTime.UtcNow, visibleBoardTexts, campaign.CombatEncounter,
                campaign.FogEnabled, campaign.FogOpacity, campaign.VisionRadius,
                campaign.FogStartsCovered);
        }
    }

    public (bool Success, string? Error, IReadOnlyList<FogRevealDto>? Reveals) SetFogReveal(
        string campaignId,
        CampaignIdentity identity,
        FogRevealMutationRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            if (identity.Role != "Mestre") return (false, "Somente o mestre pode editar a fog.", null);

            var sceneId = Clean(request.SceneId, 120);
            if (!IsValidSceneId(sceneId))
                return (false, "Cena inválida.", null);
            IReadOnlyList<FogRevealPointDto> points =
                request.Points is { Count: > 0 } providedPoints
                    ? providedPoints
                    : [new FogRevealPointDto(request.X, request.Y)];
            if (points.Count > 300)
                return (false, "O traço da fog contém pontos demais.", null);
            if (points.Any(point => !double.IsFinite(point.X) || !double.IsFinite(point.Y)))
                return (false, "A posição da fog é inválida.", null);
            var brushShape = Clean(request.BrushShape, 16).ToLowerInvariant();
            if (brushShape.Length == 0) brushShape = "circle";
            if (brushShape is not ("circle" or "square"))
                return (false, "Formato do pincel de fog inválido.", null);
            if (request.BrushSize is double requestedBrushSize &&
                !double.IsFinite(requestedBrushSize))
                return (false, "Tamanho do pincel de fog inválido.", null);
            var brushSize = request.BrushSize is double size
                ? Math.Clamp(size, .04, .5)
                : (double?)null;

            var participantIds = string.IsNullOrWhiteSpace(request.ParticipantId)
                ? new[] { string.Empty }
                : campaign.Members
                    .Where(member => member.Role == "Jogador" && member.Id == request.ParticipantId)
                    .Select(member => member.Id)
                    .ToArray();
            if (participantIds.Length == 0)
                return (false, "Jogador não encontrado.", null);

            foreach (var participantId in participantIds)
            {
                foreach (var point in points)
                {
                    campaign.FogReveals.Add(new FogRevealDto(
                        participantId,
                        Math.Clamp(point.X, 0, 100),
                        Math.Clamp(point.Y, 0, 100),
                        sceneId,
                        request.IsRevealed,
                        brushShape,
                        brushSize));
                }
            }
            if (campaign.FogEnabled != true)
                campaign.FogStartsCovered = request.StartsCovered ?? request.IsRevealed;
            campaign.FogEnabled = true;
            if (campaign.FogReveals.Count > 10_000)
                campaign.FogReveals.RemoveRange(0, campaign.FogReveals.Count - 10_000);

            AddActivity(campaign,
                request.IsRevealed ? "Mestre revelou uma área do mapa" : "Mestre ocultou uma área do mapa",
                "map");
            Persist();
            return (true, null, campaign.FogReveals
                .Where(reveal => string.IsNullOrEmpty(reveal.ParticipantId) ||
                    reveal.ParticipantId == identity.ParticipantId)
                .ToArray());
        }
    }

    public (bool Success, string? Error) SetFogSettings(
        string campaignId,
        CampaignIdentity identity,
        FogSettingsMutationRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.");
            if (identity.Role != "Mestre")
                return (false, "Somente o mestre pode alterar a fog.");
            if (request.Opacity is double opacity && !double.IsFinite(opacity))
                return (false, "A opacidade da fog é inválida.");
            if (request.VisionRadius is double radius && !double.IsFinite(radius))
                return (false, "O raio de visão da fog é inválido.");

            campaign.FogEnabled = request.Enabled;
            if (request.Enabled && campaign.FogStartsCovered is null)
                campaign.FogStartsCovered = true;
            if (request.Opacity is double validOpacity)
                campaign.FogOpacity = Math.Clamp(validOpacity, .2, .95);
            if (request.VisionRadius is double validRadius)
                campaign.VisionRadius = Math.Clamp(validRadius, .05, .5);
            Persist();
            return (true, null);
        }
    }

    public (bool Success, string? Error, CombatEncounterDto? Encounter) StartCombat(
        string campaignId,
        CampaignIdentity identity,
        StartCombatRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            if (identity.Role != "Mestre") return (false, "Somente o mestre pode iniciar o combate.", null);
            if (campaign.CombatEncounter is not null)
                return (false, "Já existe um combate ativo. Encerre-o antes de iniciar outro.", null);

            var sceneId = Clean(request.SceneId, 120);
            if (!IsValidSceneId(sceneId))
                return (false, "Cena inválida.", null);
            if (request.Combatants is null || request.Combatants.Count is < 1 or > 100)
                return (false, "Selecione de 1 a 100 combatentes.", null);
            if (request.Combatants.Any(item => string.IsNullOrWhiteSpace(item.CharacterId) ||
                                               item.Initiative is < -1000 or > 1000))
                return (false, "Revise os combatentes e os valores de iniciativa.", null);
            if (request.Combatants.Select(item => item.CharacterId).Distinct(StringComparer.Ordinal).Count() !=
                request.Combatants.Count)
                return (false, "Um combatente foi selecionado mais de uma vez.", null);
            if (request.Combatants.Any(item => campaign.Characters.All(character => character.Id != item.CharacterId)))
                return (false, "Um dos combatentes não pertence a esta campanha.", null);

            var combatants = request.Combatants
                .Select((item, index) => (Combatant: item, Index: index))
                .OrderByDescending(item => item.Combatant.Initiative)
                .ThenBy(item => item.Index)
                .Select(item => item.Combatant)
                .ToArray();
            campaign.CombatEncounter = new CombatEncounterDto(
                Guid.NewGuid().ToString("N"),
                sceneId,
                1,
                0,
                combatants,
                DateTimeOffset.UtcNow);
            AddActivity(campaign, "O combate começou", "combat");
            Persist();
            return (true, null, campaign.CombatEncounter);
        }
    }

    public (bool Success, string? Error, CombatEncounterDto? Encounter) AdvanceCombat(
        string campaignId,
        CampaignIdentity identity)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            if (identity.Role != "Mestre") return (false, "Somente o mestre pode avançar o combate.", null);
            var encounter = campaign.CombatEncounter;
            if (encounter is null) return (false, "Não há um combate ativo.", null);

            var nextIndex = encounter.ActiveIndex + 1;
            var round = encounter.Round;
            if (nextIndex >= encounter.Combatants.Count)
            {
                nextIndex = 0;
                round++;
            }
            campaign.CombatEncounter = encounter with
            {
                ActiveIndex = nextIndex,
                Round = round,
                UpdatedAtUtc = DateTimeOffset.UtcNow,
            };
            Persist();
            return (true, null, campaign.CombatEncounter);
        }
    }

    public (bool Success, string? Error, CombatEncounterDto? Encounter) SetCombatInitiative(
        string campaignId,
        CampaignIdentity identity,
        SetCombatInitiativeRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            if (identity.Role != "Mestre") return (false, "Somente o mestre pode alterar a iniciativa.", null);
            var encounter = campaign.CombatEncounter;
            if (encounter is null) return (false, "Não há um combate ativo.", null);
            if (request.Initiative is < -1000 or > 1000)
                return (false, "A iniciativa deve estar entre -1000 e 1000.", null);
            if (!encounter.Combatants.Any(item => item.CharacterId == request.CharacterId))
                return (false, "Esse combatente não está no combate.", null);

            var activeCharacterId = encounter.ActiveCharacterId;
            var combatants = encounter.Combatants
                .Select((item, index) => (
                    Combatant: item.CharacterId == request.CharacterId
                        ? item with { Initiative = request.Initiative }
                        : item,
                    Index: index))
                .OrderByDescending(item => item.Combatant.Initiative)
                .ThenBy(item => item.Index)
                .Select(item => item.Combatant)
                .ToArray();
            var activeIndex = Array.FindIndex(combatants, item => item.CharacterId == activeCharacterId);
            campaign.CombatEncounter = encounter with
            {
                Combatants = combatants,
                ActiveIndex = Math.Max(0, activeIndex),
                UpdatedAtUtc = DateTimeOffset.UtcNow,
            };
            Persist();
            return (true, null, campaign.CombatEncounter);
        }
    }

    public (bool Success, string? Error) EndCombat(string campaignId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.");
            if (identity.Role != "Mestre") return (false, "Somente o mestre pode encerrar o combate.");
            if (campaign.CombatEncounter is null) return (false, "Não há um combate ativo.");

            campaign.CombatEncounter = null;
            AddActivity(campaign, "O combate terminou", "combat");
            Persist();
            return (true, null);
        }
    }

    public (bool Success, string? Error, CampaignBoardTextDto? Text) CreateBoardText(
        string campaignId, CampaignIdentity identity, CreateCampaignBoardTextRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            var text = new CampaignBoardTextDto(
                Guid.NewGuid().ToString("N"), identity.ParticipantId, identity.DisplayName,
                identity.Role, "Novo Texto", ClampPercent(request.X), ClampPercent(request.Y),
                "#FFFFFF", 130, false, 16, "Arial", "transparent");
            campaign.BoardTexts.Add(text);
            AddActivity(campaign, $"{identity.DisplayName} adicionou um texto ao tabuleiro", "person");
            Persist();
            return (true, null, text);
        }
    }

    public (bool Success, string? Error, CampaignBoardTextDto? Text) UpdateBoardText(
        string campaignId, string textId, CampaignIdentity identity, UpdateCampaignBoardTextRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            var index = campaign.BoardTexts.FindIndex(text => text.Id == textId);
            if (index < 0) return (false, "Texto não encontrado.", null);
            var current = campaign.BoardTexts[index];
            if (identity.Role != "Mestre" && identity.ParticipantId != current.AuthorId)
                return (false, "Você só pode alterar seus próprios textos.", null);
            if (request.Content is { } content && string.IsNullOrWhiteSpace(Clean(content, 4_000)))
                return (false, "O texto não pode ficar vazio.", null);
            if (request.Color is { } color && !Regex.IsMatch(color, "^#[0-9a-fA-F]{6}$"))
                return (false, "Escolha uma cor válida.", null);
            if (request.FontFamily is { } fontFamily && !BoardTextFonts.Contains(fontFamily))
                return (false, "Escolha uma fonte disponível.", null);
            if (request.BackgroundColor is { } backgroundColor &&
                backgroundColor != "transparent" &&
                !Regex.IsMatch(backgroundColor, "^#[0-9a-fA-F]{8}$"))
                return (false, "Escolha um fundo válido.", null);

            var updated = current with
            {
                Content = request.Content is { } textContent ? Clean(textContent, 4_000) : current.Content,
                X = request.X is { } x && double.IsFinite(x) ? ClampPercent(x) : current.X,
                Y = request.Y is { } y && double.IsFinite(y) ? ClampPercent(y) : current.Y,
                Color = request.Color ?? current.Color,
                Width = request.Width is { } width && double.IsFinite(width)
                    ? Math.Clamp(width, 50, 600)
                    : current.Width,
                IsHidden = request.IsHidden ?? current.IsHidden,
                FontSize = request.FontSize is { } fontSize && double.IsFinite(fontSize)
                    ? Math.Clamp(fontSize, 8, 72)
                    : current.FontSize,
                FontFamily = request.FontFamily ?? current.FontFamily,
                BackgroundColor = request.BackgroundColor ?? current.BackgroundColor,
            };
            campaign.BoardTexts[index] = updated;
            Persist();
            return (true, null, updated);
        }
    }

    public (bool Success, string? Error) DeleteBoardText(
        string campaignId, string textId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.");
            var index = campaign.BoardTexts.FindIndex(text => text.Id == textId);
            if (index < 0) return (false, "Texto não encontrado.");
            var text = campaign.BoardTexts[index];
            if (identity.Role != "Mestre" && identity.ParticipantId != text.AuthorId)
                return (false, "Você só pode excluir textos criados por você.");

            campaign.BoardTexts.RemoveAt(index);
            AddActivity(campaign, $"{identity.DisplayName} removeu um texto do tabuleiro", "person");
            Persist();
            return (true, null);
        }
    }

    public (bool Success, string? Error, CharacterDto? Character) ImportAccountCharacter(
        string campaignId,
        CampaignIdentity identity,
        string accountCharacterId)
    {
        if (string.IsNullOrWhiteSpace(identity.AccountId))
            return (false, "Vincule esta campanha à sua conta HomeDice para importar personagens.", null);
        var source = _accountCharacters.Get(identity.AccountId, accountCharacterId);
        if (source is null)
            return (false, "Esse personagem não está salvo na sua conta HomeDice.", null);

        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            if (campaign.Characters.Any(character =>
                    string.Equals(character.Name, source.Name, StringComparison.OrdinalIgnoreCase)))
                return (false, "Já existe uma ficha com esse nome nesta campanha.", null);
        }

        var prepared = _accountCharacters.PrepareForCampaign(
            identity.AccountId,
            source.Id,
            campaignId,
            identity.CampaignName);
        if (prepared.Character is null)
            return (false, prepared.Error ?? "Não foi possível preparar a ficha.", null);
        source = prepared.Character;

        return ImportCharacter(
            campaignId,
            identity,
            new CharacterImportRequest(
                source.Name,
                source.Player,
                source.ClassName,
                source.Level,
                source.Hp,
                source.MaxHp,
                source.SheetFields,
                source.System,
                "character",
                false,
                source.TokenImage),
            source.Id);
    }

    public (bool Success, string? Error, CharacterDto? Character) ImportCharacter(
        string campaignId,
        CampaignIdentity identity,
        CharacterImportRequest request,
        string? accountCharacterId = null)
    {
        var name = Clean(request.Name, 100);
        if (name.Length < 1) return (false, "A ficha precisa ter um nome.", null);
        var kind = NormalizeKind(request.Kind);
        if (kind is null) return (false, "Escolha personagem, NPC ou criatura.", null);
        if (identity.Role != "Mestre" && kind != "character")
            return (false, "Somente o mestre pode criar fichas de NPCs e criaturas.", null);
        if (!IsValidTokenImage(request.TokenImage))
            return (false, "A imagem do token deve ser PNG e ter no máximo 2 MB.", null);

        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            if (campaign.Characters.Any(character => string.Equals(character.Name, name, StringComparison.OrdinalIgnoreCase)))
                return (false, "Já existe uma ficha com esse nome nesta campanha.", null);

            var fields = (request.SheetFields ?? new Dictionary<string, string>())
                .Where(field => !string.IsNullOrWhiteSpace(field.Key))
                .Take(MaxSheetFieldsPerCharacter)
                .ToDictionary(field => Clean(field.Key, 80), field => Clean(field.Value, 16_000));
            var sourceId = fields.FirstOrDefault(field =>
                string.Equals(field.Key, "cris.agentId", StringComparison.OrdinalIgnoreCase)).Value;
            if (!string.IsNullOrWhiteSpace(sourceId) && campaign.Characters.Any(character =>
                    character.SheetFields?.Any(field =>
                        string.Equals(field.Key, "cris.agentId", StringComparison.OrdinalIgnoreCase) &&
                        string.Equals(field.Value, sourceId, StringComparison.OrdinalIgnoreCase)) == true))
                return (false, "Esta ficha do C.R.I.S. já foi importada para a campanha.", null);
            var palette = new[] { "#D6A66A", "#8BA7C7", "#A991D4", "#8FC4A0", "#D78484", "#D6C36A" };
            var player = identity.Role == "Mestre"
                ? (Clean(request.Player, 60) is { Length: > 0 } owner ? owner : "Mestre")
                : identity.DisplayName;
            var className = Clean(request.ClassName, 80) is { Length: > 0 } selectedClass
                ? selectedClass
                : kind switch
                {
                    "npc" => "NPC",
                    "creature" => "Criatura",
                    _ => "Aventureiro",
                };
            var level = Math.Clamp(request.Level, 1, 100);
            var hp = Math.Clamp(request.Hp, 0, 100_000);
            var maxHp = Math.Clamp(request.MaxHp, 1, 100_000);
            var system = Clean(request.System, 80) is { Length: > 0 } selectedSystem
                ? selectedSystem
                : campaign.GameSystem;
            var accountIdForCharacter = identity.Role == "Mestre"
                ? campaign.Members.FirstOrDefault(member =>
                    member.Role == "Jogador" &&
                    string.Equals(member.DisplayName, player, StringComparison.OrdinalIgnoreCase))
                    ?.AccountId
                : identity.AccountId;
            if (accountCharacterId is null &&
                kind == "character" &&
                !string.IsNullOrWhiteSpace(accountIdForCharacter))
            {
                var savedCharacter = _accountCharacters.Save(
                    accountIdForCharacter,
                    new SaveHomeDiceCharacterRequest(
                        $"campaign:{campaign.Id}:{Guid.NewGuid():N}",
                        name,
                        player,
                        className,
                        level,
                        hp,
                        maxHp,
                        fields,
                        system,
                        request.TokenImage));
                if (!savedCharacter.Success || savedCharacter.Character is null)
                    return (false, savedCharacter.Error ?? "Não foi possível vincular a ficha à conta.", null);
                var prepared = _accountCharacters.PrepareForCampaign(
                    accountIdForCharacter,
                    savedCharacter.Character.Id,
                    campaign.Id,
                    campaign.Name);
                if (prepared.Character is null)
                    return (false, prepared.Error ?? "Não foi possível vincular a ficha à campanha.", null);
                accountCharacterId = prepared.Character.Id;
            }
            var characterId = Guid.NewGuid().ToString("N");
            var character = new CharacterDto(
                characterId, name, player, className,
                level, hp, maxHp,
                Math.Clamp(request.X ?? (15 + (campaign.Characters.Count * 17 % 70)), 5, 95),
                Math.Clamp(request.Y ?? (20 + (campaign.Characters.Count * 23 % 60)), 8, 92),
                palette[campaign.Characters.Count % palette.Length], fields,
                system,
                kind, identity.Role == "Mestre" && request.VisibleToPlayers,
                true, request.TokenImage, 1, 0, request.VisibleOnBoard,
                AccountCharacterId: accountCharacterId);
            campaign.Characters.Add(character);
            AddRevealForOwner(campaign, character, character.X, character.Y, "default");
            AddActivity(campaign, $"{name} foi adicionado à campanha", "person");
            Persist();
            return (true, null, character);
        }
    }

    public (bool Success, string? Error, CharacterDto? Character) UpdateCharacter(
        string campaignId, string characterId, CampaignIdentity identity, CharacterImportRequest request)
    {
        var name = Clean(request.Name, 100);
        if (name.Length == 0) return (false, "A ficha precisa ter um nome.", null);
        var kind = NormalizeKind(request.Kind);
        if (kind is null) return (false, "Escolha personagem, NPC ou criatura.", null);
        if (identity.Role != "Mestre" && kind != "character")
            return (false, "Jogadores só podem editar fichas de personagens.", null);
        if (!IsValidTokenImage(request.TokenImage))
            return (false, "A imagem do token deve ser PNG e ter no máximo 2 MB.", null);

        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            var index = campaign.Characters.FindIndex(character => character.Id == characterId);
            if (index < 0) return (false, "Ficha não encontrada.", null);
            var current = campaign.Characters[index];
            if (identity.Role != "Mestre" &&
                !string.Equals(current.Player, identity.DisplayName, StringComparison.OrdinalIgnoreCase))
                return (false, "Jogadores só podem editar a ficha do próprio personagem.", null);
            if (campaign.Characters.Any(character => character.Id != characterId &&
                string.Equals(character.Name, name, StringComparison.OrdinalIgnoreCase)))
                return (false, "Já existe uma ficha com esse nome nesta campanha.", null);

            var fields = (request.SheetFields ?? new Dictionary<string, string>())
                .Where(field => !string.IsNullOrWhiteSpace(field.Key))
                .Take(MaxSheetFieldsPerCharacter)
                .ToDictionary(field => Clean(field.Key, 80), field => Clean(field.Value, 16_000));
            var updated = current with
            {
                Name = name,
                Player = identity.Role == "Mestre"
                    ? (Clean(request.Player, 60) is { Length: > 0 } owner ? owner : current.Player)
                    : identity.DisplayName,
                ClassName = Clean(request.ClassName, 80),
                Level = Math.Clamp(request.Level, 1, 100),
                Hp = Math.Clamp(request.Hp, 0, 100_000),
                MaxHp = Math.Clamp(request.MaxHp, 1, 100_000),
                SheetFields = fields,
                System = Clean(request.System, 80) is { Length: > 0 } system ? system : campaign.GameSystem,
                Kind = kind,
                VisibleToPlayers = identity.Role == "Mestre" ? request.VisibleToPlayers : current.VisibleToPlayers,
                TokenImage = request.TokenImage ?? current.TokenImage,
                VisibleOnBoard = identity.Role == "Mestre"
                    ? request.VisibleOnBoard
                    : current.VisibleOnBoard,
            };
            campaign.Characters[index] = updated;
            AddActivity(campaign, $"A ficha de {name} foi atualizada", "person");
            Persist();
            _accountCharacters.SyncFromCampaign(updated.AccountCharacterId, updated);
            return (true, null, updated);
        }
    }

    public (bool Success, string? Error) DeleteCharacter(
        string campaignId, string characterId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.");
            if (identity.Role != "Mestre") return (false, "Somente o mestre pode excluir fichas.");
            var index = campaign.Characters.FindIndex(character => character.Id == characterId);
            if (index < 0) return (false, "Ficha não encontrada.");

            var character = campaign.Characters[index];
            campaign.Characters.RemoveAt(index);
            AddActivity(campaign, $"A ficha de {character.Name} foi excluída", "person");
            Persist();
            return (true, null);
        }
    }

    public (bool Success, string? Error, CharacterDto? Character) MoveCharacter(
        string campaignId, string characterId, CampaignIdentity identity, MoveCharacterRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            var index = campaign.Characters.FindIndex(item => item.Id == characterId);
            if (index < 0) return (false, "Personagem não encontrado.", null);
            var character = campaign.Characters[index];
            if (identity.Role != "Mestre" &&
                !string.Equals(character.Player, identity.DisplayName, StringComparison.OrdinalIgnoreCase))
                return (false, "Jogadores só podem mover o próprio token.", null);

            if (request.IsVisible is not null && identity.Role != "Mestre")
                return (false, "Somente o mestre pode escolher os tokens deste cenário.", null);

            if (string.IsNullOrWhiteSpace(request.SceneId))
            {
                var movedOnCampaign = character with
                {
                    X = Math.Clamp(request.X, 5, 95),
                    Y = Math.Clamp(request.Y, 8, 92),
                };
                campaign.Characters[index] = movedOnCampaign;
                AddRevealForOwner(campaign, movedOnCampaign, movedOnCampaign.X, movedOnCampaign.Y, "default");
                AddActivity(campaign, $"{character.Name} se moveu no mapa", "move");
                Persist();
                return (true, null, movedOnCampaign);
            }

            var sceneId = request.SceneId.Trim();
            if (sceneId.Length > 120 ||
                !Regex.IsMatch(sceneId, "^(default|scenario:[A-Za-z0-9_-]+|project:[A-Za-z0-9_-]+)$"))
                return (false, "Cenário inválido.", null);
            var placements = character.BoardPlacements is null
                ? new Dictionary<string, CharacterBoardPlacementDto>(StringComparer.Ordinal)
                : character.BoardPlacements.ToDictionary(
                    item => item.Key,
                    item => item.Value,
                    StringComparer.Ordinal);
            var currentPlacement = placements.GetValueOrDefault(sceneId);
            if (currentPlacement is null && placements.Count >= 100)
                return (false, "A ficha atingiu o limite de cenários com posições salvas.", null);
            placements[sceneId] = new CharacterBoardPlacementDto(
                Math.Clamp(request.X, 5, 95),
                Math.Clamp(request.Y, 8, 92),
                request.IsVisible ?? currentPlacement?.IsVisible ?? character.VisibleOnBoard);
            var moved = character with { BoardPlacements = placements };
            campaign.Characters[index] = moved;
            AddRevealForOwner(
                campaign,
                moved,
                placements[sceneId].X,
                placements[sceneId].Y,
                sceneId);
            AddActivity(
                campaign,
                request.IsVisible is null
                    ? $"{character.Name} foi movido neste cenário"
                    : request.IsVisible.Value
                        ? $"{character.Name} foi incluído neste cenário"
                        : $"{character.Name} foi ocultado neste cenário",
                request.IsVisible is null ? "move" : "person");
            Persist();
            return (true, null, moved);
        }
    }

    public (bool Success, string? Error, CharacterDto? Character) SetCharacterHp(
        string campaignId, string characterId, CampaignIdentity identity, SetCharacterHpRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            if (identity.Role != "Mestre")
                return (false, "Somente o mestre pode ajustar os pontos de vida.", null);
            var index = campaign.Characters.FindIndex(item => item.Id == characterId);
            if (index < 0) return (false, "Personagem não encontrado.", null);

            var current = campaign.Characters[index];
            var updated = current with { Hp = Math.Clamp(request.Hp, 0, 100_000) };
            campaign.Characters[index] = updated;
            AddActivity(campaign, $"Mestre ajustou os PV de {current.Name}: {updated.Hp}/{updated.MaxHp}", "person");
            Persist();
            _accountCharacters.SyncFromCampaign(updated.AccountCharacterId, updated);
            return (true, null, updated);
        }
    }

    public (bool Success, string? Error, CharacterDto? Character) UpdateCharacterAppearance(
        string campaignId, string characterId, CampaignIdentity identity, CharacterAppearanceRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            var index = campaign.Characters.FindIndex(item => item.Id == characterId);
            if (index < 0) return (false, "Personagem não encontrado.", null);
            var character = campaign.Characters[index];
            if (identity.Role != "Mestre" &&
                !string.Equals(character.Player, identity.DisplayName, StringComparison.OrdinalIgnoreCase))
                return (false, "Jogadores só podem ajustar o próprio token.", null);

            var updated = character with
            {
                TokenScale = double.IsFinite(request.TokenScale)
                    ? Math.Clamp(request.TokenScale, .5, 2.5)
                    : character.TokenScale,
                TokenRotation = double.IsFinite(request.TokenRotation)
                    ? Math.Clamp(request.TokenRotation, -1_000_000, 1_000_000)
                    : character.TokenRotation,
            };
            campaign.Characters[index] = updated;
            Persist();
            return (true, null, updated);
        }
    }

    public (bool Success, string? Error, RollResult? Result) Roll(
        string campaignId, CampaignIdentity identity, RollRequest request)
    {
        if (string.IsNullOrWhiteSpace(request.Notation))
            return (false, "Digite uma rolagem como d20 ou 2d6.", null);
        var match = Regex.Match(request.Notation.Trim(),
            @"^(?<count>\d{0,2})d(?<sides>\d{1,3})(?<mod>[+-]\d+)?$", RegexOptions.IgnoreCase);
        if (!match.Success) return (false, "Use uma rolagem como d20, 2d6 ou d20+3.", null);
        var count = string.IsNullOrEmpty(match.Groups["count"].Value) ? 1 : int.Parse(match.Groups["count"].Value, CultureInfo.InvariantCulture);
        var sides = int.Parse(match.Groups["sides"].Value, CultureInfo.InvariantCulture);
        var modifier = string.IsNullOrEmpty(match.Groups["mod"].Value) ? 0 : int.Parse(match.Groups["mod"].Value, CultureInfo.InvariantCulture);
        if (count is < 1 or > 20 || sides is < 2 or > 1000 || Math.Abs(modifier) > 1000)
            return (false, "A rolagem deve ter até 20 dados, com lados entre 2 e 1000.", null);

        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            var dice = Enumerable.Range(0, count).Select(_ => Random.Shared.Next(1, sides + 1)).ToArray();
            var result = new RollResult(request.Notation.Trim(), dice, modifier, dice.Sum() + modifier,
                identity.DisplayName, DateTime.Now.ToString("HH:mm", CultureInfo.InvariantCulture));
            AddActivity(campaign, $"{identity.DisplayName} rolou {result.Notation}: {result.Total}", "dice");
            Persist();
            return (true, null, result);
        }
    }

    public (bool Success, string? Error, bool GridActive, int GridCellSize) SetGrid(
        string campaignId, CampaignIdentity identity, SetGridActiveRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", false, 34);
            if (identity.Role != "Mestre") return (false, "Somente o mestre pode alterar a grade.", campaign.GridActive, campaign.GridCellSize);
            campaign.GridActive = request.Active;
            campaign.GridCellSize = Math.Clamp(request.GridCellSize, 12, 128);
            Persist();
            return (true, null, campaign.GridActive, campaign.GridCellSize);
        }
    }

    public (bool Success, string? Error, int GridCellSize) SetGridCellSize(
        string campaignId, CampaignIdentity identity, int gridCellSize)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", 34);
            if (identity.Role != "Mestre") return (false, "Somente o mestre pode alterar a resolução da grade.", campaign.GridCellSize);
            campaign.GridCellSize = Math.Clamp(gridCellSize, 12, 128);
            Persist();
            return (true, null, campaign.GridCellSize);
        }
    }

    public (bool Success, string? Error, MapPingMutationDto? Result) CreatePing(
        string campaignId, CampaignIdentity identity, CreateMapPingRequest request)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            RemoveExpiredPings(campaign);
            var ping = new MapPingDto(Guid.NewGuid().ToString("N"), identity.DisplayName,
                Math.Clamp(request.X, 0, 100), Math.Clamp(request.Y, 0, 100),
                request.Permanent, DateTime.UtcNow,
                request.Permanent ? null : DateTime.UtcNow.Add(TemporaryPingLifetime));
            campaign.Pings.Add(ping);
            AddActivity(campaign, $"{identity.DisplayName} marcou um ponto no mapa", "ping");
            Persist();
            return (true, null, new MapPingMutationDto(ping, false));
        }
    }

    public (bool Success, string? Error, MapPingMutationDto? Result) RemovePing(
        string campaignId, string pingId, CampaignIdentity identity)
    {
        lock (_gate)
        {
            var campaign = FindCampaign(campaignId, identity);
            if (campaign is null) return (false, "Campanha não encontrada.", null);
            var removedExpired = RemoveExpiredPings(campaign);
            var ping = campaign.Pings.FirstOrDefault(item => item.Id == pingId);
            if (ping is null)
            {
                if (removedExpired) Persist();
                return (false, "Ping não encontrado.", null);
            }
            if (identity.Role != "Mestre" && !string.Equals(ping.CharacterName, identity.DisplayName, StringComparison.OrdinalIgnoreCase))
                return (false, "Você só pode remover seus próprios pings.", null);
            campaign.Pings.Remove(ping);
            AddActivity(campaign, $"{identity.DisplayName} removeu um ping", "ping");
            Persist();
            return (true, null, new MapPingMutationDto(ping, true));
        }
    }

    private static bool RemoveExpiredPings(CampaignRecord campaign)
    {
        var now = DateTime.UtcNow;
        var changed = campaign.Pings.RemoveAll(ping => !ping.IsPermanent &&
            ping.CreatedAtUtc.Add(TemporaryPingLifetime) <= now) > 0;
        for (var index = 0; index < campaign.Pings.Count; index++)
        {
            var ping = campaign.Pings[index];
            if (ping.IsPermanent) continue;
            var expiration = ping.CreatedAtUtc.Add(TemporaryPingLifetime);
            if (ping.ExpiresAtUtc == expiration) continue;
            campaign.Pings[index] = ping with { ExpiresAtUtc = expiration };
            changed = true;
        }
        return changed;
    }

    private CampaignRecord? FindCampaign(string campaignId, CampaignIdentity identity) =>
        _campaigns.FirstOrDefault(item => item.Id == campaignId && item.Id == identity.CampaignId);

    private static string? NormalizeKind(string? kind) => Clean(kind, 32).Trim().ToLowerInvariant() switch
    {
        "character" or "personagem" or "player" => "character",
        "npc" => "npc",
        "creature" or "monstro" or "monster" => "creature",
        _ => null,
    };

    private static bool IsValidTokenImage(string? image)
    {
        if (string.IsNullOrWhiteSpace(image)) return true;
        if (image.Length > 2_800_000) return false;
        try
        {
            var bytes = Convert.FromBase64String(image);
            return bytes.Length <= 2 * 1024 * 1024 && bytes.AsSpan().StartsWith(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 });
        }
        catch (FormatException) { return false; }
    }

    private static void AddActivity(CampaignRecord campaign, string text, string type)
    {
        campaign.Activity.Insert(0, new ActivityDto(Guid.NewGuid().ToString("N"), text, "agora", type));
        if (campaign.Activity.Count > 20) campaign.Activity.RemoveAt(campaign.Activity.Count - 1);
    }

    private static void AddRevealForOwner(
        CampaignRecord campaign,
        CharacterDto character,
        double x,
        double y,
        string sceneId)
    {
        var owner = campaign.Members.FirstOrDefault(member => member.Role == "Jogador" &&
            string.Equals(member.DisplayName, character.Player, StringComparison.OrdinalIgnoreCase));
        if (owner is null) return;
        campaign.FogReveals.Add(new FogRevealDto(owner.Id, x, y, sceneId));
        if (campaign.FogReveals.Count > 10_000)
            campaign.FogReveals.RemoveRange(0, campaign.FogReveals.Count - 10_000);
    }

    private List<CampaignRecord> ReadCampaigns()
    {
        if (!File.Exists(_storagePath)) return [];
        try
        {
            var campaigns = JsonSerializer.Deserialize<List<CampaignRecord>>(File.ReadAllText(_storagePath), JsonOptions) ?? [];
            foreach (var campaign in campaigns)
            {
                for (var index = 0; index < campaign.Characters.Count; index++)
                {
                    var character = campaign.Characters[index];
                    if (!double.IsFinite(character.TokenScale) || character.TokenScale <= 0 ||
                        !double.IsFinite(character.TokenRotation))
                        campaign.Characters[index] = character with
                        {
                            TokenScale = double.IsFinite(character.TokenScale) && character.TokenScale > 0 ? character.TokenScale : 1,
                            TokenRotation = double.IsFinite(character.TokenRotation) ? character.TokenRotation : 0,
                        };
                }
            }
            return campaigns;
        }
        catch (JsonException) { return []; }
    }

    private void Persist()
    {
        var temporary = _storagePath + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(_campaigns, JsonOptions));
        File.Move(temporary, _storagePath, overwrite: true);
    }

    private static string IssueToken(CampaignRecord campaign, MemberRecord member)
    {
        var token = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32))
            .TrimEnd('=').Replace('+', '-').Replace('/', '_');
        campaign.Tokens.RemoveAll(item => item.MemberId == member.Id && item.ExpiresAt <= DateTimeOffset.UtcNow);
        campaign.Tokens.Add(new TokenRecord
        {
            TokenHash = HashToken(token),
            MemberId = member.Id,
            ExpiresAt = DateTimeOffset.UtcNow.AddDays(30),
        });
        return token;
    }

    private static string CreateInviteCode()
    {
        Span<char> code = stackalloc char[8];
        for (var i = 0; i < code.Length; i++)
            code[i] = InviteAlphabet[RandomNumberGenerator.GetInt32(InviteAlphabet.Length)];
        return new string(code);
    }

    private static string HashToken(string token) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));

    private static string HashPassword(string password, byte[] salt) =>
        Convert.ToBase64String(Rfc2898DeriveBytes.Pbkdf2(password, salt, PasswordIterations,
            HashAlgorithmName.SHA256, 32));

    private static bool VerifyPassword(string password, string salt, string expectedHash)
    {
        try
        {
            var actual = Convert.FromBase64String(HashPassword(password, Convert.FromBase64String(salt)));
            return CryptographicOperations.FixedTimeEquals(actual, Convert.FromBase64String(expectedHash));
        }
        catch (FormatException) { return false; }
    }

    private static CampaignAccessDto ToAccess(CampaignRecord campaign, MemberRecord member, string token) =>
        new(token, campaign.Id, campaign.Name, campaign.InviteCode, member.Id,
            member.DisplayName, member.Role, campaign.Members.Count,
            member.PlayedSeconds + CurrentPlaytimeSeconds(member, DateTimeOffset.UtcNow));

    private static string Clean(string? value, int maxLength) =>
        string.IsNullOrWhiteSpace(value) ? string.Empty : value.Trim()[..Math.Min(value.Trim().Length, maxLength)];

    private static double ClampPercent(double value) =>
        double.IsFinite(value) ? Math.Clamp(value, 0, 100) : 50;

    private static bool IsValidSceneId(string sceneId) =>
        sceneId.Length <= 120 &&
        Regex.IsMatch(sceneId, "^(default|scenario:[A-Za-z0-9_-]+|project:[A-Za-z0-9_-]+)$");

    private sealed class CampaignRecord
    {
        public string Id { get; init; } = string.Empty;
        public string Name { get; init; } = string.Empty;
        public string GameSystem { get; init; } = "D&D 5e";
        public string? SystemDefinition { get; init; }
        public string InviteCode { get; init; } = string.Empty;
        public string PasswordSalt { get; init; } = string.Empty;
        public string PasswordHash { get; init; } = string.Empty;
        public DateTimeOffset CreatedAt { get; init; }
        public List<MemberRecord> Members { get; init; } = [];
        public List<TokenRecord> Tokens { get; init; } = [];
        public List<CharacterDto> Characters { get; init; } = [];
        public List<ActivityDto> Activity { get; init; } = [];
        public List<FogRevealDto> FogReveals { get; init; } = [];
        public List<MapPingDto> Pings { get; init; } = [];
        public List<CampaignBoardTextDto> BoardTexts { get; init; } = [];
        public CombatEncounterDto? CombatEncounter { get; set; }
        public bool? FogEnabled { get; set; }
        public double? FogOpacity { get; set; }
        public double? VisionRadius { get; set; }
        public bool? FogStartsCovered { get; set; }
        public bool GridActive { get; set; } = true;
        public int GridCellSize { get; set; } = 34;
    }

    private sealed class MemberRecord
    {
        public string Id { get; init; } = string.Empty;
        public string DisplayName { get; init; } = string.Empty;
        public string Role { get; init; } = string.Empty;
        public string? AccountId { get; set; }
        public DateTimeOffset JoinedAt { get; init; }
        public long PlayedSeconds { get; set; }
        public DateTimeOffset? PlaytimeLastHeartbeatAt { get; set; }
    }

    private sealed class TokenRecord
    {
        public string TokenHash { get; init; } = string.Empty;
        public string MemberId { get; init; } = string.Empty;
        public DateTimeOffset ExpiresAt { get; init; }
    }

    private sealed record VoiceTicketRecord(CampaignIdentity Identity, DateTimeOffset ExpiresAt);
}
