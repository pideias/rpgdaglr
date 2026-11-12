using RpgTable.Api;
using Microsoft.Extensions.FileProviders;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers();
builder.Services.AddOpenApi();
builder.Services.AddSingleton<DemoSessionStore>();
builder.Services.AddCors(options => options.AddDefaultPolicy(policy =>
    policy.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod()));

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseCors();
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
app.MapControllers();
app.MapGet("/health", () => Results.Ok(new { status = "ok", app = "RPG Table API" }));

app.Run();
