using Microsoft.AspNetCore.Mvc.RazorPages;
using OilGasOperations.Web.Models;
using OilGasOperations.Web.Services;

namespace OilGasOperations.Web.Pages;

/// <summary>
/// Presents the current fictional production and maintenance snapshot.
/// </summary>
public class IndexModel(SampleDataService dataService, OperationsBannerService bannerService) : PageModel
{
    /// <summary>
    /// Gets the wells shown in the operating status table.
    /// </summary>
    public IReadOnlyList<Well> Wells { get; private set; } = [];

    /// <summary>
    /// Gets the latest production measurements.
    /// </summary>
    public IReadOnlyList<ProductionReading> ProductionReadings { get; private set; } = [];

    /// <summary>
    /// Gets the active maintenance work orders.
    /// </summary>
    public IReadOnlyList<MaintenanceWorkOrder> WorkOrders { get; private set; } = [];

    /// <summary>
    /// Gets the environment banner from Key Vault or its local fallback.
    /// </summary>
    public string OperationsBanner { get; private set; } = string.Empty;

    /// <summary>
    /// Loads the operations snapshot for the dashboard.
    /// </summary>
    public async Task OnGetAsync(CancellationToken cancellationToken)
    {
        Wells = await dataService.GetWellsAsync(cancellationToken);
        ProductionReadings = await dataService.GetProductionReadingsAsync(cancellationToken);
        WorkOrders = await dataService.GetMaintenanceWorkOrdersAsync(cancellationToken);
        OperationsBanner = await bannerService.GetAsync(cancellationToken);
    }
}
