using Contoso.Cms;
using Umbraco.Cms.Core.Notifications;

WebApplicationBuilder builder = WebApplication.CreateBuilder(args);
var usesLocalCatalog = LocalCatalog.Configure(builder);

var origins = builder.Configuration.GetSection("Catalog:AllowedOrigins").Get<string[]>() ?? [];
if (origins.Any(origin => !Uri.TryCreate(origin, UriKind.Absolute, out var uri)
    || (uri.Scheme != "http" && uri.Scheme != "https")
    || uri.GetLeftPart(UriPartial.Authority) != origin || origin.Contains('*')))
{
    throw new InvalidOperationException("Catalog:AllowedOrigins must contain explicit HTTP(S) origins without paths or wildcards.");
}

builder.Services.AddCors(options => options.AddPolicy("Catalog", policy =>
{
    if (origins.Length > 0)
    {
        policy.WithOrigins(origins).WithMethods("GET").AllowAnyHeader();
    }
}));

builder.CreateUmbracoBuilder()
    .AddBackOffice()
    .AddWebsite()
    .AddDeliveryApi()
    .AddComposers()
    .AddNotificationAsyncHandler<UmbracoApplicationStartedNotification, CatalogSeedHandler>()
    .Build();

WebApplication app = builder.Build();


await app.BootUmbracoAsync();
if (usesLocalCatalog)
{
    await LocalCatalog.ConfigureSharedLoginAsync(app);
}

app.UseRouting();
app.UseCors("Catalog");

app.UseUmbraco()
    .WithMiddleware(u =>
    {
        u.UseBackOffice();
        u.UseWebsite();
    })
    .WithEndpoints(u =>
    {
        u.UseBackOfficeEndpoints();
        u.UseWebsiteEndpoints();
    });

await app.RunAsync();
