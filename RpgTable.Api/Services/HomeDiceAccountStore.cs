using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using RpgTable.Api.Models;

namespace RpgTable.Api.Services;

public sealed class HomeDiceAccountStore
{
    private const int PasswordIterations = 310_000;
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
                    return new HomeDiceAccountDto(account.Id, account.Email, account.DisplayName);
            }
            return null;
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
        new(token, account.Id, account.Email, account.DisplayName);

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
