using Microsoft.Extensions.Diagnostics.HealthChecks;

namespace OilGasOperations.Web.Services;

/// <summary>
/// Confirms that the sample dataset required by the dashboard is available.
/// </summary>
public sealed class SeedDataHealthCheck(SampleDataService dataService) : IHealthCheck
{
    /// <inheritdoc />
    public async Task<HealthCheckResult> CheckHealthAsync(
        HealthCheckContext context,
        CancellationToken cancellationToken = default)
    {
        var wells = await dataService.GetWellsAsync(cancellationToken);
        var readings = await dataService.GetProductionReadingsAsync(cancellationToken);
        var workOrders = await dataService.GetMaintenanceWorkOrdersAsync(cancellationToken);
        return wells.Count > 0 && readings.Count > 0 && workOrders.Count > 0
            ? HealthCheckResult.Healthy("Sample operating data loaded")
            : HealthCheckResult.Unhealthy("One or more sample datasets are unavailable");
    }
}