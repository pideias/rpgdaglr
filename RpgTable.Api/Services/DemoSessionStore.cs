using System.Text.RegularExpressions;
using RpgTable.Api.Models;

namespace RpgTable.Api;

public sealed class DemoSessionStore
{
    private readonly object _gate = new();
    private readonly List<CharacterDto> _characters =
    [
        new("aria", "Aria", "Você", "Ladina", 4, 24, 30, 24, 36, "#D6A66A"),
        new("bram", "Bram", "Caio", "Guerreiro", 4, 38, 42, 49, 54, "#8BA7C7"),
        new("lyra", "Lyra", "Nina", "Clériga", 4, 27, 32, 72, 31, "#A991D4"),
    ];
    private readonly List<ActivityDto> _activity =
    [
        new("a3", "Lyra entrou na sessão", "há 8 min", "person"),
        new("a2", "Bram se moveu para uma nova posição", "há 5 min", "move"),
        new("a1", "A sessão começou. Boa aventura!", "há 2 min", "spark"),
    ];

    public SessionDto GetSession()
    {
        lock (_gate)
            return new SessionDto("demo", "A Cripta das Cinzas", "CINZAS", "D&D 5e · sessão de demonstração",
                4, _characters.ToArray(), _activity.ToArray());
    }

    public (bool Success, string? Error, CharacterDto? Character) ImportCharacter(CharacterImportRequest request)
    {
        var name = request.Name.Trim();
        if (string.IsNullOrWhiteSpace(name)) return (false, "A ficha precisa ter um nome.", null);

        lock (_gate)
        {
            var fields = (request.SheetFields ?? new Dictionary<string, string>())
                .Where(field => !string.IsNullOrWhiteSpace(field.Key))
                .Take(100)
                .ToDictionary(field => field.Key.Trim(), field => field.Value ?? string.Empty);
            var palette = new[] { "#D6A66A", "#8BA7C7", "#A991D4", "#8FC4A0", "#D78484", "#D6C36A" };
            var character = new CharacterDto(
                Guid.NewGuid().ToString("N"), name,
                string.IsNullOrWhiteSpace(request.Player) ? "Importado" : request.Player.Trim(),
                string.IsNullOrWhiteSpace(request.ClassName) ? "Aventureiro" : request.ClassName.Trim(),
                Math.Clamp(request.Level, 1, 100), Math.Clamp(request.Hp, 0, 100000),
                Math.Clamp(request.MaxHp, 1, 100000),
                18 + (_characters.Count * 19 % 65), 20 + (_characters.Count * 23 % 60),
                palette[_characters.Count % palette.Length], fields);
            _characters.Add(character);
            _activity.Insert(0, new ActivityDto(Guid.NewGuid().ToString("N"),
                $"{name} foi importado para a sessão", "agora", "person"));
            if (_activity.Count > 8) _activity.RemoveAt(_activity.Count - 1);
            return (true, null, character);
        }
    }

    public (bool Success, string? Error, CharacterDto? Character) Move(string id, MoveCharacterRequest request)
    {
        lock (_gate)
        {
            var index = _characters.FindIndex(character => character.Id == id);
            if (index < 0) return (false, "Personagem não encontrado.", null);
            var current = _characters[index];
            if (!string.Equals(request.Role, "Mestre", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(current.Player, request.PlayerName, StringComparison.OrdinalIgnoreCase))
                return (false, "Jogadores só podem mover o próprio personagem.", null);

            var moved = current with { X = Math.Clamp(request.X, 5, 95), Y = Math.Clamp(request.Y, 8, 92) };
            _characters[index] = moved;
            _activity.Insert(0, new ActivityDto(Guid.NewGuid().ToString("N"),
                $"{current.Name} se moveu no mapa", "agora", "move"));
            if (_activity.Count > 8) _activity.RemoveAt(_activity.Count - 1);
            return (true, null, moved);
        }
    }

    public (bool Success, string? Error, RollResult? Result) Roll(RollRequest request)
    {
        var match = Regex.Match(request.Notation.Trim(), @"^(?<count>\d{0,2})d(?<sides>\d{1,3})(?<mod>[+-]\d+)?$", RegexOptions.IgnoreCase);
        if (!match.Success) return (false, "Use uma rolagem como d20, 2d6 ou d20+3.", null);
        var count = string.IsNullOrEmpty(match.Groups["count"].Value) ? 1 : int.Parse(match.Groups["count"].Value);
        var sides = int.Parse(match.Groups["sides"].Value);
        var modifier = string.IsNullOrEmpty(match.Groups["mod"].Value) ? 0 : int.Parse(match.Groups["mod"].Value);
        if (count is < 1 or > 20 || sides is < 2 or > 1000 || Math.Abs(modifier) > 1000)
            return (false, "A rolagem deve ter até 20 dados, com lados entre 2 e 1000.", null);

        var dice = Enumerable.Range(0, count).Select(_ => Random.Shared.Next(1, sides + 1)).ToArray();
        var result = new RollResult(request.Notation.Trim(), dice, modifier, dice.Sum() + modifier,
            string.IsNullOrWhiteSpace(request.PlayerName) ? "Aventureiro" : request.PlayerName.Trim(), DateTime.Now.ToString("HH:mm"));
        lock (_gate)
        {
            _activity.Insert(0, new ActivityDto(Guid.NewGuid().ToString("N"),
                $"{result.PlayerName} rolou {result.Notation}: {result.Total}", "agora", "dice"));
            if (_activity.Count > 8) _activity.RemoveAt(_activity.Count - 1);
        }
        return (true, null, result);
    }
}
