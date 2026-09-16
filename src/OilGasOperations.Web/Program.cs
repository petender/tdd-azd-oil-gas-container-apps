using Azure.Core;
using Azure.Identity;
using Azure.Monitor.OpenTelemetry.AspNetCore;
using Azure.Security.KeyVault.Secrets;
using Microsoft.AspNetCore.Diagnostics.HealthChecks;
using Microsoft.Extensions.Logging;
using OilGasOperations.Web.Services;

var builder = WebApplication.CreateBuilder(args);

builder.Logging.Configure(options =>
{
    options.ActivityTrackingOptions = ActivityTrackingOptions.TraceId |
        ActivityTrackingOptions.SpanId |
        ActivityTrackingOptions.ParentId;
});
builder.Services.AddRazorPages();
builder.Services.AddHealthChecks()
    .AddCheck<SeedDataHealthCheck>("seed-data", tags: ["ready"])
    .AddCheck<KeyVaultHealthCheck>("key-vault", tags: ["ready"]);
builder.Services.AddSingleton<SampleDataService>();
builder.Services.AddSingleton<OperationsBannerService>();

var credentialOptions = new DefaultAzureCredentialOptions
{
    ManagedIdentityClientId = builder.Configuration["AZURE_CLIENT_ID"]
};
var azureCredential = new DefaultAzureCredential(credentialOptions);

var applicationInsightsConnectionString = builder.Configuration["APPLICATIONINSIGHTS_CONNECTION_STRING"];
if (!string.IsNullOrWhiteSpace(applicationInsightsConnectionString))
{
    builder.Services.AddOpenTelemetry().UseAzureMonitor(options =>
    {
        options.ConnectionString = applicationInsightsConnectionString;
        options.Credential = azureCredential;
    });
}

var keyVaultUri = builder.Configuration["KEY_VAULT_URI"];
if (Uri.TryCreate(keyVaultUri, UriKind.Absolute, out var vaultUri) && vaultUri.Scheme == Uri.UriSchemeHttps)
{
    var clientOptions = new SecretClientOptions
    {
        Retry =
        {
            Delay = TimeSpan.FromSeconds(2),
            MaxDelay = TimeSpan.FromSeconds(16),
            MaxRetries = 5,
            Mode = RetryMode.Exponential
        }
    };
    builder.Services.AddSingleton(new SecretClient(
        vaultUri,
        azureCredential,
        clientOptions));
}

var app = builder.Build();

if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Error");
    app.UseHsts();
}

app.UseRouting();
app.Use(async (context, next) =>
{
    var correlationId = System.Diagnostics.Activity.Current?.TraceId.ToString() ?? context.TraceIdentifier;
    context.Response.Headers["X-Correlation-ID"] = correlationId;
    using (app.Logger.BeginScope(new Dictionary<string, object> { ["CorrelationId"] = correlationId }))
    {
        await next(context);
    }
});
app.MapStaticAssets();
app.MapRazorPages()
   .WithStaticAssets();
app.MapHealthChecks("/health/live", new HealthCheckOptions
{
    Predicate = _ => false
});
app.MapHealthChecks("/health/ready", new HealthCheckOptions
{
    Predicate = check => check.Tags.Contains("ready")
});

app.Run();
