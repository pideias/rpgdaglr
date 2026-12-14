using RpgTable.Api;
using RpgTable.Api.Services;
using Microsoft.Extensions.FileProviders;
using Microsoft.AspNetCore.Http.Features;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers();
builder.Services.AddOpenApi();
builder.Services.AddSingleton<DemoSessionStore>();
builder.Services.AddSingleton<CampaignAccessStore>();
builder.Services.AddSingleton<HomeDiceAccountStore>();
builder.Services.AddSingleton<HomeDiceCharacterStore>();
builder.Services.AddSingleton<CampaignDocumentsStore>();
builder.Services.AddSingleton<CampaignNotebookStore>();
builder.Services.AddSingleton<CampaignDocumentsRealtimeHub>();
builder.Services.AddSingleton<AddamImagesStore>();
builder.Services.AddSingleton<CampaignMusicStore>();
builder.Services.AddSingleton<MusicLibraryStore>();
builder.Services.AddSingleton<MapImageStore>();
builder.Services.AddSingleton<MapEditorStore>();
builder.Services.AddSingleton<VoiceSignalingHub>();
builder.Services.AddHttpClient<CrisAgentImportService>(client =>
    client.Timeout = TimeSpan.FromSeconds(20))
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
builder.Services.AddHttpClient("Addam", client => client.Timeout = TimeSpan.FromSeconds(70));
builder.Services.AddHttpClient("AddamImage", client =>
{
    client.Timeout = TimeSpan.FromSeconds(120);
    client.DefaultRequestHeaders.UserAgent.ParseAdd("RpgTableApp/1.0");
    client.DefaultRequestHeaders.Accept.ParseAdd("image/*");
});
builder.Services.Configure<FormOptions>(options => options.MultipartBodyLengthLimit = 52_428_800);
var defaultCorsOrigins = new[]
{
    "http://localhost:5080",
    "http://127.0.0.1:5080",
    "http://localhost:8080",
    "http://127.0.0.1:8080",
};
var allowedCorsOrigins = builder.Configuration.GetSection("Cors:AllowedOrigins").Get<string[]>() ?? defaultCorsOrigins;
builder.Services.AddCors(options => options.AddDefaultPolicy(policy =>
    policy.WithOrigins(allowedCorsOrigins).AllowAnyHeader().AllowAnyMethod()));

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseCors();
app.UseWebSockets(new WebSocketOptions { KeepAliveInterval = TimeSpan.FromSeconds(30) });
var pdfEditorPath = Path.GetFullPath(Path.Combine(app.Environment.ContentRootPath, "wwwroot", "pdf-editor"));
if (Directory.Exists(pdfEditorPath))
{
    var pdfEditorFiles = new PhysicalFileProvider(pdfEditorPath);
    app.Map("/pdf-editor", pdfEditor =>
    {
        pdfEditor.UseDefaultFiles(new DefaultFilesOptions { FileProvider = pdfEditorFiles });
        pdfEditor.UseStaticFiles(new StaticFileOptions { FileProvider = pdfEditorFiles });
        pdfEditor.Run(async context =>
        {
            context.Response.ContentType = "text/html; charset=utf-8";
            await context.Response.SendFileAsync(Path.Combine(pdfEditorPath, "index.html"));
        });
    });
}
var flutterBuildPath = Path.GetFullPath(Path.Combine(app.Environment.ContentRootPath, "..", "rpg_table_app", "build", "web"));
if (Directory.Exists(flutterBuildPath))
{
    var webFiles = new PhysicalFileProvider(flutterBuildPath);
    app.UseDefaultFiles(new DefaultFilesOptions { FileProvider = webFiles });
    app.UseStaticFiles(new StaticFileOptions { FileProvider = webFiles });
    app.MapFallback(async context =>
    {
        context.Response.ContentType = "text/html";
        await context.Response.SendFileAsync(Path.Combine(flutterBuildPath, "index.html"));
    });
}
app.MapGet("/sindicato", (IWebHostEnvironment environment) =>
    Results.File(Path.Combine(environment.ContentRootPath, "wwwroot", "sindicato.html"), "text/html; charset=utf-8"));
app.Map("/ws/voice", async context =>
    await context.RequestServices.GetRequiredService<VoiceSignalingHub>().HandleAsync(context));
app.Map("/ws/documents", async context =>
    await context.RequestServices.GetRequiredService<CampaignDocumentsRealtimeHub>().HandleAsync(context));
app.MapControllers();
app.MapGet("/health", () => Results.Ok(new { status = "ok", app = "RPG Table API" }));

app.Run();
