using Microsoft.AspNetCore.Mvc.RazorPages;
using OilGasOperations.Web.Models;
using OilGasOperations.Web.Services;

namespace OilGasOperations.Web.Pages.MaintenanceWorkOrders;

/// <summary>
/// Presents the fictional maintenance queue.
/// </summary>
public sealed class IndexModel(SampleDataService dataService) : PageModel
{
    /// <summary>Gets the work orders shown on the page.</summary>
    public IReadOnlyList<MaintenanceWorkOrder> WorkOrders { get; private set; } = [];

    /// <summary>Loads the maintenance queue.</summary>
    public async Task OnGetAsync(CancellationToken cancellationToken) =>
        WorkOrders = await dataService.GetMaintenanceWorkOrdersAsync(cancellationToken);
}