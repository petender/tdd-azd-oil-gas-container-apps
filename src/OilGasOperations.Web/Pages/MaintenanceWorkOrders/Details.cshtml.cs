using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using OilGasOperations.Web.Models;
using OilGasOperations.Web.Services;

namespace OilGasOperations.Web.Pages.MaintenanceWorkOrders;

/// <summary>
/// Presents one fictional maintenance work order.
/// </summary>
public sealed class DetailsModel(SampleDataService dataService) : PageModel
{
    /// <summary>Gets the selected work order.</summary>
    public MaintenanceWorkOrder WorkOrder { get; private set; } = null!;

    /// <summary>Loads the selected work order.</summary>
    public async Task<IActionResult> OnGetAsync(int id, CancellationToken cancellationToken)
    {
        var workOrder = await dataService.GetMaintenanceWorkOrderAsync(id, cancellationToken);
        if (workOrder is null)
        {
            return NotFound();
        }

        WorkOrder = workOrder;
        return Page();
    }
}