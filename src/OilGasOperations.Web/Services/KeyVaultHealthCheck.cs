using Microsoft.Extensions.Diagnostics.HealthChecks;

namespace OilGasOperations.Web.Services;

/// <summary>
/// Reports whether the application can reach Key Vault with its configured identity.
/// </summary>
public sealed class KeyVaultHealthCheck(OperationsBannerService bannerService) : IHealthCheck
{
    /// <inheritdoc />
    public async Task<HealthCheckResult> CheckHealthAsync(
        HealthCheckContext context,
        CancellationToken cancellationToken = default)
    {
        var result = await bannerService.CheckHealthAsync(cancellationToken);
        return result.IsHealthy
            ? HealthCheckResult.Healthy(result.Description)
            : HealthCheckResult.Unhealthy(result.Description);
    }
}