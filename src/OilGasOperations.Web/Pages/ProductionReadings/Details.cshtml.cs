using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using OilGasOperations.Web.Models;
using OilGasOperations.Web.Services;

namespace OilGasOperations.Web.Pages.ProductionReadings;

/// <summary>
/// Presents one fictional production reading.
/// </summary>
public sealed class DetailsModel(SampleDataService dataService) : PageModel
{
    /// <summary>Gets the selected reading.</summary>
    public ProductionReading Reading { get; private set; } = null!;

    /// <summary>Loads the selected reading.</summary>
    public async Task<IActionResult> OnGetAsync(int id, CancellationToken cancellationToken)
    {
        var reading = await dataService.GetProductionReadingAsync(id, cancellationToken);
        if (reading is null)
        {
            return NotFound();
        }

        Reading = reading;
        return Page();
    }
}