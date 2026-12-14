using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class HomeDiceAccountStore
{
    private const int PasswordIterations = 310_000;
    private const int MaxAvatarBytes = 5 * 1024 * 1024;
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private readonly object _gate = new();
    private readonly string _storagePath;
    private readonly List<AccountRecord> _accounts;

    public HomeDiceAccountStore(IWebHostEnvironment environment, IConfiguration configuration)
    {
        var configuredDirectory = configuration["Accounts:StorageDirectory"];
        var directory = string.IsNullOrWhiteSpace(configuredDirectory)
            ? Path.Combine(environment.ContentRootPath, "App_Data", "accounts")
            : Path.GetFullPath(configuredDirectory);
        Directory.CreateDirectory(directory);
        _storagePath = Path.Combine(directory, "accounts.json");
        _accounts = ReadAccounts();
    }

    public (bool Success, string? Error, HomeDiceAccountSessionDto? Session) Register(
        CreateHomeDiceAccountRequest request)
    {
        var email = NormalizeEmail(request.Email);
        var displayName = Clean(request.DisplayName, 60);
        if (!IsValidEmail(email)) return (false, "Digite um e-mail válido.", null);
        if (displayName.Length < 2) return (false, "Seu nome precisa ter pelo menos 2 caracteres.", null);
        if (request.Password is null || request.Password.Length is < 8 or > 128)
            return (false, "A senha precisa ter entre 8 e 128 caracteres.", null);

        lock (_gate)
        {
            if (_accounts.Any(account => string.Equals(account.Email, email, StringComparison.OrdinalIgnoreCase)))
                return (false, "Já existe uma conta HomeDice com esse e-mail.", null);

            var salt = RandomNumberGenerator.GetBytes(16);
            var account = new AccountRecord
            {
                Id = Guid.NewGuid().ToString("N"),
                Email = email,
                DisplayName = displayName,
                PasswordSalt = Convert.ToBase64String(salt),
                PasswordHash = HashPassword(request.Password, salt),
                CreatedAt = DateTimeOffset.UtcNow,
            };
            var token = IssueToken(account);
            _accounts.Add(account);
            Persist();
            return (true, null, ToSession(account, token));
        }
    }

    public (bool Success, string? Error, HomeDiceAccountSessionDto? Session) Login(
        HomeDiceAccountLoginRequest request)
    {
        var email = NormalizeEmail(request.Email);
        lock (_gate)
        {
            var account = _accounts.FirstOrDefault(item =>
                string.Equals(item.Email, email, StringComparison.OrdinalIgnoreCase));
            if (account is null || !VerifyPassword(request.Password, account.PasswordSalt, account.PasswordHash))
                return (false, "E-mail ou senha inválidos.", null);

            var token = IssueToken(account);
            Persist();
            return (true, null, ToSession(account, token));
        }
    }

    public HomeDiceAccountDto? Resolve(string? token)
    {
        if (string.IsNullOrWhiteSpace(token) || token.Length > 256) return null;
        var hash = HashToken(token);
        lock (_gate)
        {
            var now = DateTimeOffset.UtcNow;
            foreach (var account in _accounts)
            {
                var match = account.Tokens.FirstOrDefault(item => item.ExpiresAt > now &&
                    CryptographicOperations.FixedTimeEquals(
                        Convert.FromHexString(item.TokenHash), Convert.FromHexString(hash)));
                if (match is not null)
                    return ToAccountDto(account);
            }
            return null;
        }
    }

    public (bool Success, string? Error, HomeDiceAccountDto? Account) UpdateAvatar(
        string accountId,
        string base64,
        string contentType)
    {
        if (!TryDecodeAvatar(base64, contentType, out var bytes))
            return (false, "Escolha uma imagem PNG, JPG, WebP ou GIF válida de até 5 MB.", null);
        if (bytes.Length > MaxAvatarBytes)
            return (false, "A imagem do perfil pode ter no máximo 5 MB.", null);

        lock (_gate)
        {
            var account = _accounts.FirstOrDefault(item => item.Id == accountId);
            if (account is null) return (false, "Conta HomeDice não encontrada.", null);
            account.AvatarBase64 = base64;
            account.AvatarContentType = contentType;
            Persist();
            return (true, null, ToAccountDto(account));
        }
    }

    public HomeDiceAccountDto? RemoveAvatar(string accountId)
    {
        lock (_gate)
        {
            var account = _accounts.FirstOrDefault(item => item.Id == accountId);
            if (account is null) return null;
            account.AvatarBase64 = null;
            account.AvatarContentType = null;
            Persist();
            return ToAccountDto(account);
        }
    }

    public bool Revoke(string? token)
    {
        if (string.IsNullOrWhiteSpace(token) || token.Length > 256) return false;
        var hash = HashToken(token);
        lock (_gate)
        {
            foreach (var account in _accounts)
            {
                if (account.Tokens.RemoveAll(item => string.Equals(item.TokenHash, hash, StringComparison.Ordinal)) is 0)
                    continue;
                Persist();
                return true;
            }
            return false;
        }
    }

    private List<AccountRecord> ReadAccounts()
    {
        if (!File.Exists(_storagePath)) return [];
        try
        {
            return JsonSerializer.Deserialize<List<AccountRecord>>(File.ReadAllText(_storagePath), JsonOptions) ?? [];
        }
        catch (JsonException)
        {
            return [];
        }
    }

    private void Persist()
    {
        var temporary = _storagePath + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(_accounts, JsonOptions));
        File.Move(temporary, _storagePath, overwrite: true);
    }

    private static string IssueToken(AccountRecord account)
    {
        var token = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32))
            .TrimEnd('=').Replace('+', '-').Replace('/', '_');
        account.Tokens.RemoveAll(item => item.ExpiresAt <= DateTimeOffset.UtcNow);
        account.Tokens.Add(new AccountTokenRecord
        {
            TokenHash = HashToken(token),
            ExpiresAt = DateTimeOffset.UtcNow.AddDays(30),
        });
        return token;
    }

    private static HomeDiceAccountSessionDto ToSession(AccountRecord account, string token) =>
        new(token, account.Id, account.Email, account.DisplayName,
            account.AvatarBase64, account.AvatarContentType);

    private static HomeDiceAccountDto ToAccountDto(AccountRecord account) =>
        new(account.Id, account.Email, account.DisplayName,
            account.AvatarBase64, account.AvatarContentType);

    private static bool TryDecodeAvatar(string base64, string contentType, out byte[] bytes)
    {
        bytes = [];
        if (string.IsNullOrWhiteSpace(base64) || base64.Length > ((MaxAvatarBytes + 2) / 3 * 4))
            return false;
        try
        {
            bytes = Convert.FromBase64String(base64);
        }
        catch (FormatException)
        {
            return false;
        }
        if (bytes.Length == 0 || bytes.Length > MaxAvatarBytes) return false;
        return contentType switch
        {
            "image/png" => bytes.Length >= 8 &&
                bytes.AsSpan(0, 8).SequenceEqual(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 }),
            "image/jpeg" => bytes.Length >= 3 &&
                bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF,
            "image/gif" => bytes.Length >= 6 &&
                (Encoding.ASCII.GetString(bytes, 0, 6) is "GIF87a" or "GIF89a"),
            "image/webp" => bytes.Length >= 12 &&
                Encoding.ASCII.GetString(bytes, 0, 4) == "RIFF" &&
                Encoding.ASCII.GetString(bytes, 8, 4) == "WEBP",
            _ => false,
        };
    }

    private static string NormalizeEmail(string? email) => Clean(email, 254).ToLowerInvariant();

    private static bool IsValidEmail(string email)
    {
        var at = email.IndexOf('@');
        return at > 0 && at < email.Length - 3 &&
            email.LastIndexOf('.') > at + 1 &&
            !email.Any(char.IsWhiteSpace);
    }

    private static string Clean(string? value, int maxLength) =>
        string.IsNullOrWhiteSpace(value) ? string.Empty : value.Trim()[..Math.Min(value.Trim().Length, maxLength)];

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
        catch (FormatException)
        {
            return false;
        }
    }

    private static string HashToken(string token) =>
        Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));

    private sealed class AccountRecord
    {
        public string Id { get; init; } = string.Empty;
        public string Email { get; init; } = string.Empty;
        public string DisplayName { get; init; } = string.Empty;
        public string? AvatarBase64 { get; set; }
        public string? AvatarContentType { get; set; }
        public string PasswordSalt { get; init; } = string.Empty;
        public string PasswordHash { get; init; } = string.Empty;
        public DateTimeOffset CreatedAt { get; init; }
        public List<AccountTokenRecord> Tokens { get; init; } = [];
    }

    private sealed class AccountTokenRecord
    {
        public string TokenHash { get; init; } = string.Empty;
        public DateTimeOffset ExpiresAt { get; init; }
    }
}
