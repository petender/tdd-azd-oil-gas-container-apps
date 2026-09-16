using Azure;
using Azure.Identity;
using Azure.Security.KeyVault.Secrets;

namespace OilGasOperations.Web.Services;

/// <summary>
/// Reads the environment banner from Key Vault while supporting local development.
/// </summary>
public sealed class OperationsBannerService(
    IServiceProvider serviceProvider,
    IConfiguration configuration,
    IWebHostEnvironment environment,
    ILogger<OperationsBannerService> logger)
{
    private const string SecretName = "demo-operations-banner";
    private const string DefaultBanner = "Synthetic Oil and Gas operations data only";
    private static readonly TimeSpan SuccessCacheDuration = TimeSpan.FromMinutes(5);
    private static readonly TimeSpan FailureRetryDelay = TimeSpan.FromSeconds(15);
    private readonly SemaphoreSlim refreshLock = new(1, 1);
    private string banner = configuration["DEMO_OPERATIONS_BANNER"] ?? DefaultBanner;
    private string vaultStatus = "Key Vault has not been checked";
    private DateTimeOffset refreshAfter = DateTimeOffset.MinValue;
    private bool vaultAvailable;

    /// <summary>
    /// Gets the configured banner without failing the dashboard when Key Vault is unavailable.
    /// </summary>
    public async Task<string> GetAsync(CancellationToken cancellationToken = default)
    {
        await RefreshIfRequiredAsync(cancellationToken);
        return banner;
    }

    /// <summary>
    /// Checks whether required production Key Vault access is available.
    /// </summary>
    public async Task<(bool IsHealthy, string Description)> CheckHealthAsync(
        CancellationToken cancellationToken = default)
    {
        await RefreshIfRequiredAsync(cancellationToken);
        return (vaultAvailable, vaultStatus);
    }

    private async Task RefreshIfRequiredAsync(CancellationToken cancellationToken)
    {
        if (DateTimeOffset.UtcNow < refreshAfter)
        {
            return;
        }

        await refreshLock.WaitAsync(cancellationToken);
        try
        {
            if (DateTimeOffset.UtcNow < refreshAfter)
            {
                return;
            }

            await RefreshAsync(cancellationToken);
        }
        finally
        {
            refreshLock.Release();
        }
    }

    private async Task RefreshAsync(CancellationToken cancellationToken)
    {
        var secretClient = serviceProvider.GetService<SecretClient>();
        if (secretClient is null)
        {
            vaultAvailable = environment.IsDevelopment();
            vaultStatus = environment.IsDevelopment()
                ? "Key Vault is optional in local development"
                : "KEY_VAULT_URI is missing or invalid";
            refreshAfter = DateTimeOffset.UtcNow.Add(FailureRetryDelay);
            return;
        }

        try
        {
            var response = await secretClient.GetSecretAsync(SecretName, cancellationToken: cancellationToken);
            banner = response.Value.Value;
            vaultAvailable = true;
            vaultStatus = "Key Vault secret retrieval succeeded";
            refreshAfter = DateTimeOffset.UtcNow.Add(SuccessCacheDuration);
            logger.LogInformation("Key Vault configuration refreshed successfully");
        }
        catch (RequestFailedException exception) when (exception.Status == StatusCodes.Status404NotFound)
        {
            vaultAvailable = true;
            vaultStatus = "Key Vault is reachable; optional banner secret is not configured";
            refreshAfter = DateTimeOffset.UtcNow.Add(SuccessCacheDuration);
            logger.LogInformation("Optional Key Vault banner is not configured; using the local fallback");
        }
        catch (Exception exception) when (exception is RequestFailedException or AuthenticationFailedException)
        {
            vaultAvailable = false;
            vaultStatus = "Key Vault secret retrieval failed";
            refreshAfter = DateTimeOffset.UtcNow.Add(FailureRetryDelay);
            logger.LogWarning(
                exception,
                "Key Vault configuration is unavailable; retrying after {RetryDelaySeconds} seconds",
                FailureRetryDelay.TotalSeconds);
        }
    }
}