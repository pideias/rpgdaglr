using RpgTable.Api;
using RpgTable.Api.Services;
using Microsoft.Extensions.FileProviders;
using Microsoft.AspNetCore.Http.Features;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers();
builder.Services.AddOpenApi();
builder.Services.AddSingleton<DemoSessionStore>();
builder.Services.AddSingleton<MusicLibraryStore>();
builder.Services.AddSingleton<MapImageStore>();
builder.Services.AddSingleton<MapEditorStore>();
builder.Services.AddSingleton<MapEditorStore>();
builder.Services.AddSingleton<VoiceSignalingHub>();
builder.Services.AddHttpClient<CrisAgentImportService>(client =>
    client.Timeout = TimeSpan.FromSeconds(20))
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
builder.Services.Configure<FormOptions>(options => options.MultipartBodyLengthLimit = 52_428_800);
builder.Services.AddCors(options => options.AddDefaultPolicy(policy =>
    policy.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod()));

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseCors();
app.UseWebSockets(new WebSocketOptions { KeepAliveInterval = TimeSpan.FromSeconds(30) });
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
app.MapControllers();
app.MapGet("/health", () => Results.Ok(new { status = "ok", app = "RPG Table API" }));

app.Run();
