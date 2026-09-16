using Microsoft.AspNetCore.Mvc.RazorPages;
using OilGasOperations.Web.Models;
using OilGasOperations.Web.Services;

namespace OilGasOperations.Web.Pages.ProductionReadings;

/// <summary>
/// Presents the fictional production snapshot.
/// </summary>
public sealed class IndexModel(SampleDataService dataService) : PageModel
{
    /// <summary>Gets the readings shown on the page.</summary>
    public IReadOnlyList<ProductionReading> Readings { get; private set; } = [];

    /// <summary>Loads the production snapshot.</summary>
    public async Task OnGetAsync(CancellationToken cancellationToken) =>
        Readings = await dataService.GetProductionReadingsAsync(cancellationToken);
}