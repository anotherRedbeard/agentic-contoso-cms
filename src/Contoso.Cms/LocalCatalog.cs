using System.Security.Cryptography;
using System.Text;
using Microsoft.Data.Sqlite;
using Umbraco.Cms.Core.Security;
using Umbraco.Cms.Core.Services;

namespace Contoso.Cms;

internal static class LocalCatalog
{
    public static bool Configure(WebApplicationBuilder builder)
    {
        if (!builder.Environment.IsDevelopment()
            || !builder.Configuration.GetValue("Catalog:UseSharedSnapshot", true)
            || !string.IsNullOrWhiteSpace(builder.Configuration.GetConnectionString("umbracoDbDSN")))
        {
            return false;
        }

        var dataDirectory = Path.Combine(builder.Environment.ContentRootPath, "umbraco", "Data");
        var database = Path.Combine(dataDirectory, "Umbraco.sqlite.db");
        if (!File.Exists(database))
        {
            var snapshot = Path.Combine(AppContext.BaseDirectory, "catalog", "Umbraco.sqlite.db");
            if (!File.Exists(snapshot))
            {
                throw new InvalidOperationException("The shared catalog snapshot is missing. Restore data\\Umbraco.sqlite.db and rebuild the CMS.");
            }

            Directory.CreateDirectory(dataDirectory);
            File.Copy(snapshot, database, overwrite: false);
        }

        var defaults = new Dictionary<string, string?>
        {
            ["ConnectionStrings:umbracoDbDSN"] = new SqliteConnectionStringBuilder
            {
                DataSource = database,
                ForeignKeys = true,
                Mode = SqliteOpenMode.ReadWrite
            }.ToString(),
            ["ConnectionStrings:umbracoDbDSN_ProviderName"] = "Microsoft.Data.Sqlite"
        };

        if (string.IsNullOrWhiteSpace(builder.Configuration["Umbraco:CMS:Imaging:HMACSecretKey"]))
        {
            var keyPath = Path.Combine(dataDirectory, "imaging-hmac.key");
            if (!File.Exists(keyPath))
            {
                File.WriteAllText(keyPath, Convert.ToBase64String(RandomNumberGenerator.GetBytes(64)));
            }

            defaults["Umbraco:CMS:Imaging:HMACSecretKey"] = File.ReadAllText(keyPath);
        }

        builder.Configuration.AddInMemoryCollection(defaults);
        return true;
    }

    public static async Task ConfigureSharedLoginAsync(WebApplication app)
    {
        using var scope = app.Services.CreateScope();
        var manager = scope.ServiceProvider.GetRequiredService<IBackOfficeUserManager>();
        // The built-in administrator keeps ID -1 even when an export replaces its GUID.
        const string userId = "-1";
        var identity = await manager.FindByIdAsync(userId)
            ?? throw new InvalidOperationException("The shared catalog administrator is missing.");
        if (!string.IsNullOrEmpty(identity.PasswordHash))
        {
            return;
        }

        var userService = scope.ServiceProvider.GetRequiredService<IUserService>();
        var user = userService.GetUserById(-1)
            ?? throw new InvalidOperationException("The shared catalog administrator is missing.");
        var name = app.Configuration["Catalog:SharedLogin:Name"];
        var email = app.Configuration["Catalog:SharedLogin:Email"];
        var password = app.Configuration["Catalog:SharedLogin:Password"];
        if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(email) || string.IsNullOrEmpty(password))
        {
            if (Console.IsInputRedirected)
            {
                throw new InvalidOperationException("For the first local start, run in an interactive terminal and enter the shared CMS login, or set Catalog__SharedLogin__Name, Catalog__SharedLogin__Email and Catalog__SharedLogin__Password outside Git.");
            }

            Console.WriteLine("The shared catalog is ready. Enter the team's existing CMS login once for this local copy.");
            Console.Write("Shared CMS name: ");
            name = Console.ReadLine()?.Trim();
            Console.Write("Shared CMS email: ");
            email = Console.ReadLine()?.Trim();
            Console.Write("Shared CMS password (hidden): ");
            password = ReadPassword();
        }

        if (string.IsNullOrWhiteSpace(name) || string.IsNullOrWhiteSpace(email) || string.IsNullOrEmpty(password))
        {
            throw new InvalidOperationException("The shared CMS name, email and password are required for the first local start.");
        }

        user.Name = name;
        user.Email = email;
        user.Username = email;
        userService.Save(user);

        // Use Umbraco's own reset flow to validate and hash the shared password.
        identity = await manager.FindByIdAsync(userId)
            ?? throw new InvalidOperationException("The shared catalog administrator is missing.");
        var token = await manager.GeneratePasswordResetTokenAsync(identity);
        var result = await manager.ChangePasswordWithResetAsync(identity.Id, token, password);
        if (!result.Succeeded)
        {
            throw new InvalidOperationException("Could not initialize the shared CMS login: "
                + string.Join("; ", result.Errors.Select(error => error.Description)));
        }
    }

    private static string ReadPassword()
    {
        var password = new StringBuilder();
        while (true)
        {
            var key = Console.ReadKey(intercept: true);
            if (key.Key == ConsoleKey.Enter)
            {
                Console.WriteLine();
                return password.ToString();
            }

            if (key.Key == ConsoleKey.Backspace && password.Length > 0)
            {
                password.Length--;
            }
            else if (!char.IsControl(key.KeyChar))
            {
                password.Append(key.KeyChar);
            }
        }
    }
}
