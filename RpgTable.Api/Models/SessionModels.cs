namespace RpgTable.Api.Models;

public sealed record CharacterDto(
    string Id, string Name, string Player, string ClassName, int Level,
    int Hp, int MaxHp, int X, int Y, string Color,
    IReadOnlyDictionary<string, string>? SheetFields = null);

public sealed record CharacterImportRequest(
    string Name, string Player, string ClassName, int Level, int Hp, int MaxHp,
    IReadOnlyDictionary<string, string>? SheetFields = null);

public sealed record ActivityDto(string Id, string Text, string Time, string Type);

public sealed record SessionDto(
    string Id, string Name, string Code, string GameSystem,
    int Members, IReadOnlyList<CharacterDto> Characters,
    IReadOnlyList<ActivityDto> Activity);

public sealed record MoveCharacterRequest(
    string Role, string PlayerName, int X, int Y);

public sealed record RollRequest(string Notation, string PlayerName);

public sealed record RollResult(
    string Notation, IReadOnlyList<int> Dice, int Modifier, int Total,
    string PlayerName, string Time);
